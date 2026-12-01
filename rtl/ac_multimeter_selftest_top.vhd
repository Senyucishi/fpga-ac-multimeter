library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ac_multimeter_selftest_top is
    generic (DEBOUNCE_CYCLES : positive := 1000000);
    port (
        clock_50 : in  std_logic;
        key      : in  std_logic_vector(2 downto 0);
        sw       : in  std_logic_vector(1 downto 0);
        hex0, hex1, hex2, hex3, hex4, hex5 : out std_logic_vector(6 downto 0);
        ledr     : out std_logic_vector(9 downto 0)
    );
end entity;

architecture rtl of ac_multimeter_selftest_top is
    subtype panel_t is std_logic_vector(48 downto 0);
    type panel_table_t is array (0 to 2, 0 to 4) of panel_t;
    type digits_t is array (0 to 9) of natural range 0 to 127;
    constant DIGIT_SEGMENTS : digits_t :=
        (16#40#, 16#79#, 16#24#, 16#30#, 16#19#, 16#12#, 16#02#, 16#78#, 16#00#, 16#10#);

    -- Build reference patterns at elaboration without using the meter's display logic.
    function panel_code(mode : natural; reading : string) return panel_t is
        variable panel : panel_t := (others => '0');
        variable code  : natural range 0 to 127;
    begin
        panel(42 + mode) := '1';
        for i in reading'range loop
            case reading(i) is
                when '0' to '9' => code := DIGIT_SEGMENTS(character'pos(reading(i)) - character'pos('0'));
                when '.'        => code := 16#77#;
                when '-'        => code := 16#3F#;
                when others     => code := 16#7F#;
            end case;
            panel(7 * (reading'length - i) + 6 downto 7 * (reading'length - i)) :=
                std_logic_vector(to_unsigned(code, 7));
        end loop;
        return panel;
    end function;

    -- Values calculated from one period of the quantized ADC input and the meter gains.
    -- The first index is the test set. Columns are U, I, P, Q, and PF.
    constant EXPECTED : panel_table_t := (
        (panel_code(0, " 428.3"), panel_code(1, " 28.56"), panel_code(2, " 06.11"),
         panel_code(3, " 10.60"), panel_code(4, " 0.499")),
        (panel_code(0, " 357.4"), panel_code(1, " 35.74"), panel_code(2, " 12.77"),
         panel_code(3, " 00.00"), panel_code(4, " 1.000")),
        (panel_code(0, " 286.0"), panel_code(1, " 28.60"), panel_code(2, "-08.18"),
         panel_code(3, " 00.00"), panel_code(4, " 1.000"))
    );

    signal reset_meta, reset : std_logic := '1';
    signal lamp_meta, lamp   : std_logic := '0';
    signal sw_meta, sw_sync : std_logic_vector(1 downto 0) := "00";
    signal requested_set, test_set : natural range 0 to 2 := 0;
    signal restart : std_logic := '0';
    signal meter_reset_n : std_logic;
    signal meter_keys : std_logic_vector(1 downto 0);
    signal v_start, v_oe, v_eoc, i_start, i_oe, i_eoc : std_logic;
    signal v_data, i_data : std_logic_vector(7 downto 0);
    signal meter_ledr : std_logic_vector(6 downto 0);
    signal meter_hex  : std_logic_vector(41 downto 0);
    signal meter_panel : panel_t;
    signal pass : std_logic;
begin
    meter_reset_n <= key(0) and not restart;
    meter_keys <= key(1) & meter_reset_n;

    process (clock_50, meter_reset_n)
    begin
        if meter_reset_n = '0' then
            reset_meta <= '1';
            reset      <= '1';
        elsif rising_edge(clock_50) then
            reset_meta <= '0';
            reset      <= reset_meta;
        end if;
    end process;

    with sw_sync select requested_set <=
        1 when "01",
        2 when "10",
        0 when others;

    process (clock_50)
    begin
        if rising_edge(clock_50) then
            lamp_meta <= not key(2);
            lamp      <= lamp_meta;
            sw_meta   <= sw;
            sw_sync   <= sw_meta;

            -- Reset the sample index and meter window together on a set change.
            restart <= '0';
            if requested_set /= test_set then
                test_set <= requested_set;
                restart  <= '1';
            end if;
        end if;
    end process;

    voltage_source : entity work.adc0809_test_source
        port map (
            clk => clock_50, reset => reset, test_set => test_set,
            start => v_start, oe => v_oe, eoc => v_eoc, data => v_data
        );

    current_source : entity work.adc0809_test_source
        generic map (CURRENT_CHANNEL => true, CONVERSION_CYCLES => 5600)
        port map (
            clk => clock_50, reset => reset, test_set => test_set,
            start => i_start, oe => i_oe, eoc => i_eoc, data => i_data
        );

    meter : entity work.ac_multimeter_top
        generic map (WINDOW_SAMPLES => 160, DEBOUNCE_CYCLES => DEBOUNCE_CYCLES)
        port map (
            clock_50 => clock_50, key => meter_keys, adc_clk => open,
            adc_v_eoc => v_eoc, adc_v_data => v_data, adc_v_ale => open,
            adc_v_start => v_start, adc_v_oe => v_oe,
            adc_i_eoc => i_eoc, adc_i_data => i_data, adc_i_ale => open,
            adc_i_start => i_start, adc_i_oe => i_oe,
            hex0 => meter_hex(6 downto 0),   hex1 => meter_hex(13 downto 7),
            hex2 => meter_hex(20 downto 14), hex3 => meter_hex(27 downto 21),
            hex4 => meter_hex(34 downto 28), hex5 => meter_hex(41 downto 35),
            ledr => meter_ledr
        );

    meter_panel <= meter_ledr & meter_hex;
    process (meter_panel, test_set, reset)
    begin
        pass <= '0';
        if reset = '0' then
            for mode in EXPECTED'range(2) loop
                if meter_panel = EXPECTED(test_set, mode) then
                    pass <= '1';
                end if;
            end loop;
        end if;
    end process;

    ledr <= (others => '1') when lamp = '1' else pass & std_logic_vector(to_unsigned(test_set, 2)) & meter_ledr;
    hex0 <= (others => '0') when lamp = '1' else meter_hex(6 downto 0);
    hex1 <= (others => '0') when lamp = '1' else meter_hex(13 downto 7);
    hex2 <= (others => '0') when lamp = '1' else meter_hex(20 downto 14);
    hex3 <= (others => '0') when lamp = '1' else meter_hex(27 downto 21);
    hex4 <= (others => '0') when lamp = '1' else meter_hex(34 downto 28);
    hex5 <= (others => '0') when lamp = '1' else meter_hex(41 downto 35);
end architecture;
