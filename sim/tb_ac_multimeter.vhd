library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ac_multimeter is
end entity;

architecture bench of tb_ac_multimeter is
    type hex_panel is array (5 downto 0) of std_logic_vector(6 downto 0);
    type decoder_table is array (natural range <>) of std_logic_vector(6 downto 0);
    constant segments : decoder_table(0 to 14) := (
        "1000000", "1111001", "0100100", "0110000", "0011001",
        "0010010", "0000010", "1111000", "0000000", "0010000",
        "0111111", "1110111", "1111111", "1000000", "1000111"
    );

    signal clk : std_logic := '0';
    signal finished : boolean := false;
    signal key : std_logic_vector(1 downto 0) := "10";
    signal adc_clk, v_ale, v_start, v_oe, i_ale, i_start, i_oe : std_logic;
    signal v_eoc, i_eoc : std_logic := '1';
    signal v_data, i_data : std_logic_vector(7 downto 0);
    signal panel : hex_panel;
    signal leds : std_logic_vector(6 downto 0);
    signal voltage_code : natural range 0 to 255 := 192;
    signal current_code : natural range 0 to 255 := 160;
    signal current_missing : boolean := false;
    signal v_latched, i_latched : natural range 0 to 255 := 128;
    signal ale_at, sample_at, clock_rise_at : time := 0 ns;
begin
    clk <= not clk after 10 ns when not finished;

    dut : entity work.ac_multimeter_top
        generic map (WINDOW_SAMPLES => 4, DEBOUNCE_CYCLES => 8)
        port map (
            clock_50 => clk, key => key, adc_clk => adc_clk,
            adc_v_eoc => v_eoc, adc_v_data => v_data, adc_v_ale => v_ale,
            adc_v_start => v_start, adc_v_oe => v_oe,
            adc_i_eoc => i_eoc, adc_i_data => i_data, adc_i_ale => i_ale,
            adc_i_start => i_start, adc_i_oe => i_oe,
            hex0 => panel(0), hex1 => panel(1), hex2 => panel(2), hex3 => panel(3),
            hex4 => panel(4), hex5 => panel(5), ledr => leds
        );

    clock_check : process (adc_clk)
    begin
        if rising_edge(adc_clk) then
            if clock_rise_at /= 0 ns then
                assert now - clock_rise_at = 1 us report "ADC clock period" severity failure;
            end if;
            clock_rise_at <= now;
        elsif falling_edge(adc_clk) and clock_rise_at /= 0 ns then
            assert now - clock_rise_at = 500 ns report "ADC clock high time" severity failure;
        end if;
    end process;

    ale_check : process (v_ale)
    begin
        if rising_edge(v_ale) then
            ale_at <= now;
        elsif falling_edge(v_ale) and ale_at /= 0 ns then
            assert now - ale_at = 300 ns report "ALE pulse width" severity failure;
        end if;
    end process;

    voltage_adc_model : process (v_start)
    begin
        if rising_edge(v_start) then
            assert now - ale_at = 3360 ns report "ALE to START delay" severity failure;
            assert now - clock_rise_at = 340 ns report "START phase to CP" severity failure;
            if sample_at /= 0 ns then
                assert now - sample_at = 125 us report "Sample interval" severity failure;
            end if;
            sample_at <= now;
            v_eoc <= '1', '0' after 2 us, '1' after 90 us;
        elsif falling_edge(v_start) and sample_at /= 0 ns then
            assert now - sample_at = 260 ns report "START pulse width" severity failure;
            v_latched <= voltage_code;
        end if;
    end process;

    current_adc_model : process (i_start)
    begin
        if falling_edge(i_start) and now > 1 us and not current_missing then
            i_latched <= current_code;
            i_eoc <= '1', '0' after 4 us, '1' after 112 us;
        end if;
    end process;

    -- Real ADCs release the bus when OE is low and need time to drive it.
    v_data <= std_logic_vector(to_unsigned(v_latched, 8)) after 250 ns
              when v_oe = '1' else (others => 'Z');
    i_data <= std_logic_vector(to_unsigned(i_latched, 8)) after 250 ns
              when i_oe = '1' else (others => 'Z');

    sync_check : postponed process (v_ale, i_ale, v_start, i_start)
    begin
        assert v_ale = i_ale and v_start = i_start report "ADC trigger skew" severity failure;
    end process;

    process
        procedure expect_panel(
            constant h5, h4, h3, h2, h1, h0 : in natural;
            constant label_text : in string
        ) is
        begin
            assert panel = (segments(h5), segments(h4), segments(h3),
                            segments(h2), segments(h1), segments(h0))
                report "Unexpected display in " & label_text severity failure;
        end procedure;

        procedure next_mode(constant selection : in natural) is
        begin
            key(1) <= '0';
            wait for 40 ns;
            key(1) <= '1';
            wait for 60 ns;
            key(1) <= '0';
            wait for 2 us;
            assert leds(4 downto 0) = std_logic_vector(shift_left(to_unsigned(1, 5), selection))
                report "Wrong mode, or repeated advance while held" severity failure;
            key(1) <= '1';
            wait for 500 ns;
        end procedure;
    begin
        wait for 200 ns;
        key(0) <= '1';
        wait for 100 us;
        expect_panel(12, 12, 10, 10, 10, 10, "first window");

        wait for 530 us;
        expect_panel(12, 4, 0, 4, 11, 1, "404.1 V");
        next_mode(1);
        expect_panel(12, 2, 0, 11, 2, 0, "20.20 A");
        next_mode(2);
        expect_panel(12, 0, 8, 11, 1, 6, "08.16 kW");
        next_mode(3);
        expect_panel(12, 0, 0, 11, 0, 0, "00.00 kvar");
        next_mode(4);
        expect_panel(12, 1, 11, 0, 0, 0, "1.000 PF");
        next_mode(0);

        current_missing <= true;
        wait for 250 us;
        assert leds(6 downto 5) = "10" report "Missing ADC not indicated" severity failure;
        expect_panel(12, 12, 10, 10, 10, 10, "ADC timeout");

        voltage_code <= 255;
        current_code <= 96;
        current_missing <= false;
        wait for 630 us;
        assert leds(6 downto 5) = "01" report "Expected recovered ADC with overrange" severity failure;
        expect_panel(12, 12, 12, 12, 13, 14, "voltage overrange");
        next_mode(1);
        assert leds(5) = '0' report "Voltage clipping leaked into current mode" severity failure;
        expect_panel(12, 2, 0, 11, 2, 0, "current after recovery");
        next_mode(2);
        assert leds(5) = '1' report "Voltage clipping missing in power mode" severity failure;
        expect_panel(12, 12, 12, 12, 13, 14, "power overrange");

        voltage_code <= 192;
        wait for 1010 us;
        assert leds(6 downto 5) = "00" report "Overrange failed to clear" severity failure;
        expect_panel(10, 0, 8, 11, 1, 6, "negative P");

        report "tb_ac_multimeter passed";
        finished <= true;
        wait;
    end process;
end architecture;
