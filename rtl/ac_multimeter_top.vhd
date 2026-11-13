library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ac_multimeter_top is
    generic (
        WINDOW_SAMPLES  : positive range 1 to 8000 := 8000;
        DEBOUNCE_CYCLES : positive := 1000000;
        V_ZERO_CODE     : natural range 0 to 255 := 128;
        I_ZERO_CODE     : natural range 0 to 255 := 128;
        V_GAIN          : positive range 1 to 100000 := 63135;
        I_GAIN          : positive range 1 to 100000 := 6313
    );
    port (
        clock_50   : in  std_logic;
        key        : in  std_logic_vector(1 downto 0);
        adc_clk    : out std_logic;
        adc_v_eoc  : in  std_logic;
        adc_v_data : in  std_logic_vector(7 downto 0);
        adc_v_ale  : out std_logic;
        adc_v_start : out std_logic;
        adc_v_oe   : out std_logic;
        adc_i_eoc  : in  std_logic;
        adc_i_data : in  std_logic_vector(7 downto 0);
        adc_i_ale  : out std_logic;
        adc_i_start : out std_logic;
        adc_i_oe   : out std_logic;
        hex0, hex1, hex2, hex3, hex4, hex5 : out std_logic_vector(6 downto 0);
        ledr       : out std_logic_vector(6 downto 0)
    );
end entity;

architecture rtl of ac_multimeter_top is
    signal reset_meta, reset : std_logic := '1';
    signal sample_tick, v_ready, i_ready, pair_valid, missed : std_logic;
    signal v_code, i_code : unsigned(7 downto 0);
    signal sum_v2, sum_i2 : unsigned(28 downto 0);
    signal sum_vi : signed(29 downto 0);
    signal v_clipped, i_clipped, window_valid, calc_reset : std_logic;
    signal voltage, current, active_power, reactive, power_factor : unsigned(12 downto 0);
    signal result_valid, negative_p, v_over, i_over : std_logic;
    signal valid, adc_fault, overrange : std_logic := '0';
    signal mode : natural range 0 to 4;
begin
    process (clock_50, key(0))
    begin
        if key(0) = '0' then
            reset_meta <= '1';
            reset      <= '1';
        elsif rising_edge(clock_50) then
            reset_meta <= '0';
            reset      <= reset_meta;
        end if;
    end process;

    clocks : entity work.clock_gen
        port map (
            clk => clock_50, reset => reset,
            adc_clk => adc_clk, sample_tick => sample_tick
        );

    voltage_adc : entity work.adc0809
        port map (
            clk => clock_50, reset => reset, sample_tick => sample_tick,
            eoc => adc_v_eoc, data_in => adc_v_data, ale => adc_v_ale,
            start => adc_v_start, oe => adc_v_oe, data_out => v_code, ready => v_ready
        );

    current_adc : entity work.adc0809
        port map (
            clk => clock_50, reset => reset, sample_tick => sample_tick,
            eoc => adc_i_eoc, data_in => adc_i_data, ale => adc_i_ale,
            start => adc_i_start, oe => adc_i_oe, data_out => i_code, ready => i_ready
        );

    align_samples : entity work.sample_pair
        port map (
            clk => clock_50, reset => reset, sample_tick => sample_tick,
            v_ready => v_ready, i_ready => i_ready, sample_valid => pair_valid, missed => missed
        );

    integrate : entity work.window_accumulator
        generic map (
            WINDOW_SAMPLES => WINDOW_SAMPLES, V_ZERO_CODE => V_ZERO_CODE, I_ZERO_CODE => I_ZERO_CODE
        )
        port map (
            clk => clock_50, reset => reset, discard => missed,
            sample_valid => pair_valid, v_code => v_code, i_code => i_code,
            sum_v2 => sum_v2, sum_i2 => sum_i2, sum_vi => sum_vi,
            v_clipped => v_clipped, i_clipped => i_clipped, window_valid => window_valid
        );

    calc_reset <= reset or missed;
    calculate : entity work.power_calculator
        generic map (WINDOW_SAMPLES => WINDOW_SAMPLES, V_GAIN => V_GAIN, I_GAIN => I_GAIN)
        port map (
            clk => clock_50, reset => calc_reset, window_valid => window_valid,
            sum_v2 => sum_v2, sum_i2 => sum_i2, sum_vi => sum_vi,
            v_clipped => v_clipped, i_clipped => i_clipped,
            voltage => voltage, current => current, active_power => active_power,
            reactive => reactive, power_factor => power_factor, negative_p => negative_p,
            v_over => v_over, i_over => i_over, result_valid => result_valid
        );

    controls : entity work.mode_control
        generic map (DEBOUNCE_CYCLES => DEBOUNCE_CYCLES)
        port map (clk => clock_50, reset => reset, key_n => key(1), mode => mode);

    display : entity work.meter_display
        port map (
            mode => mode, valid => valid, voltage => voltage, current => current,
            active_power => active_power, reactive => reactive, power_factor => power_factor,
            negative_p => negative_p, v_over => v_over, i_over => i_over, overrange => overrange,
            hex0 => hex0, hex1 => hex1, hex2 => hex2, hex3 => hex3, hex4 => hex4, hex5 => hex5
        );

    process (clock_50)
    begin
        if rising_edge(clock_50) then
            if reset = '1' then
                valid     <= '0';
                adc_fault <= '0';
            elsif missed = '1' then
                valid     <= '0';
                adc_fault <= '1';
            elsif result_valid = '1' then
                valid     <= '1';
                adc_fault <= '0';
            end if;
        end if;
    end process;

    mode_leds : for index in 0 to 4 generate
        ledr(index) <= '1' when mode = index else '0';
    end generate;
    ledr(5) <= overrange;
    ledr(6) <= adc_fault;
end architecture;
