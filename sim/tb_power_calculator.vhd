library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity tb_power_calculator is
end entity;

architecture bench of tb_power_calculator is
    constant WINDOW_SAMPLES : positive := 8000;
    constant V_LSB : real := 6.3135;
    constant I_LSB : real := 0.6313;
    signal clk : std_logic := '0';
    signal finished : boolean := false;
    signal reset : std_logic := '1';
    signal discard, sample_valid : std_logic := '0';
    signal v_code, i_code : unsigned(7 downto 0) := to_unsigned(128, 8);
    signal v2, i2 : unsigned(28 downto 0);
    signal vi : signed(29 downto 0);
    signal v_clipped, i_clipped, window_valid : std_logic;
    signal voltage, current, p, q, pf : unsigned(12 downto 0);
    signal negative_p, v_over, i_over, result_valid : std_logic;
begin
    clk <= not clk after 10 ns when not finished;

    accumulate : entity work.window_accumulator
        port map (
            clk => clk, reset => reset, discard => discard, sample_valid => sample_valid,
            v_code => v_code, i_code => i_code, sum_v2 => v2, sum_i2 => i2, sum_vi => vi,
            v_clipped => v_clipped, i_clipped => i_clipped, window_valid => window_valid
        );

    calculate : entity work.power_calculator
        port map (
            clk => clk, reset => reset, window_valid => window_valid,
            sum_v2 => v2, sum_i2 => i2, sum_vi => vi, v_clipped => v_clipped,
            i_clipped => i_clipped, voltage => voltage, current => current, active_power => p,
            reactive => q, power_factor => pf, negative_p => negative_p, v_over => v_over,
            i_over => i_over, result_valid => result_valid
        );

    process
        procedure check_value(
            constant field_name : in string;
            constant actual     : in unsigned;
            constant expected   : in real;
            constant tolerance  : in integer := 0
        ) is
        begin
            assert abs(to_integer(actual) - integer(round(expected))) <= tolerance
                report field_name & " expected" & integer'image(integer(round(expected))) &
                       ", got" & integer'image(to_integer(actual))
                severity failure;
        end procedure;

        procedure check_wave(
            constant label_text : in string;
            constant frequency  : in real;
            constant v_peak     : in real;
            constant i_peak     : in real;
            constant phase      : in real;
            constant harmonic   : in real := 0.0;
            constant v_dc       : in integer := 0;
            constant i_dc       : in integer := 0;
            constant expect_v_clip : in std_logic := '0';
            constant expect_i_clip : in std_logic := '0'
        ) is
            variable theta : real;
            variable v_sample, i_sample : integer;
            variable v_squared, i_squared, vi_product : real := 0.0;
            variable vrms, irms, watts, va, vars, factor : real;
        begin
            for n in 0 to WINDOW_SAMPLES - 1 loop
                wait until falling_edge(clk);
                theta := MATH_2_PI * frequency * real(n) / real(WINDOW_SAMPLES);
                v_sample := v_dc + integer(round(v_peak * sin(theta) + harmonic * sin(3.0 * theta)));
                i_sample := i_dc + integer(round(i_peak * sin(theta - phase)));
                v_code <= to_unsigned(128 + v_sample, 8);
                i_code <= to_unsigned(128 + i_sample, 8);
                v_squared  := v_squared + real(v_sample * v_sample);
                i_squared  := i_squared + real(i_sample * i_sample);
                vi_product := vi_product + real(v_sample * i_sample);
                sample_valid <= '1';
            end loop;
            wait until falling_edge(clk);
            sample_valid <= '0';

            vrms := V_LSB * sqrt(v_squared / real(WINDOW_SAMPLES));
            irms := I_LSB * sqrt(i_squared / real(WINDOW_SAMPLES));
            watts := V_LSB * I_LSB * vi_product / real(WINDOW_SAMPLES);
            va := vrms * irms;
            vars := 0.0;
            factor := 0.0;
            if va > abs(watts) then
                vars := sqrt(va * va - watts * watts);
            end if;
            if va > 0.0 then
                factor := abs(watts) / va;
            end if;

            wait until result_valid = '1' for 20 us;
            assert result_valid = '1' report "Missing result for " & label_text severity failure;
            check_value(label_text & " U", voltage, vrms * 10.0, 1);
            check_value(label_text & " I", current, irms * 100.0, 1);
            check_value(label_text & " P", p, abs(watts) / 10.0);
            check_value(label_text & " Q", q, vars / 10.0);
            check_value(label_text & " PF", pf, factor * 1000.0);
            assert (negative_p = '1') = (watts < 0.0) report label_text & " P sign" severity failure;
            assert v_over = expect_v_clip and i_over = expect_i_clip
                report label_text & " clipping" severity failure;
            report label_text & " U=" & integer'image(to_integer(voltage)) &
                " I=" & integer'image(to_integer(current)) &
                " P=" & integer'image(to_integer(p)) &
                " Q=" & integer'image(to_integer(q)) &
                " PF=" & integer'image(to_integer(pf));
        end procedure;
    begin
        wait for 55 ns;
        reset <= '0';
        check_wave("49 Hz in phase", 49.0, 112.0, 112.0, 0.0);
        check_wave("50 Hz quadrature", 50.0, 96.0, 96.0, MATH_PI_OVER_2);
        check_wave("51 Hz 60 degree lag", 51.0, 96.0, 64.0, MATH_PI / 3.0);
        check_wave("50 Hz reversed current", 50.0, 64.0, 64.0, MATH_PI);
        check_wave("50 Hz distorted voltage", 50.0, 96.0, 64.0, MATH_PI / 3.0, 19.0);
        check_wave("Zero current", 50.0, 96.0, 0.0, 0.0);
        check_wave("Small signal", 50.0, 1.0, 1.0, 0.0);
        check_wave("Positive rail voltage", 50.0, 0.0, 0.0, 0.0, 0.0, 127, 0, '1', '0');
        check_wave("Negative rail current", 50.0, 0.0, 0.0, 0.0, 0.0, 0, -128, '0', '1');
        check_wave("Fractional frequency", 49.7, 96.0, 64.0, MATH_PI / 3.0);

        report "tb_power_calculator passed";
        finished <= true;
        wait;
    end process;
end architecture;
