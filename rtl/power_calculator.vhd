library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity power_calculator is
    generic (
        WINDOW_SAMPLES : positive range 1 to 8000 := 8000;
        V_GAIN         : positive range 1 to 100000 := 63135; -- 0.1 mV/code
        I_GAIN         : positive range 1 to 100000 := 6313   -- 0.1 mA/code
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        window_valid : in  std_logic;
        sum_v2       : in  unsigned(28 downto 0);
        sum_i2       : in  unsigned(28 downto 0);
        sum_vi       : in  signed(29 downto 0);
        v_clipped    : in  std_logic;
        i_clipped    : in  std_logic;
        voltage      : out unsigned(12 downto 0); -- 0.1 V
        current      : out unsigned(12 downto 0); -- 0.01 A
        active_power : out unsigned(12 downto 0); -- 0.01 kW, magnitude
        reactive     : out unsigned(12 downto 0); -- 0.01 kvar
        power_factor : out unsigned(12 downto 0); -- 0.001
        negative_p   : out std_logic;
        v_over       : out std_logic;
        i_over       : out std_logic;
        result_valid : out std_logic
    );
end entity;

architecture rtl of power_calculator is
    constant POWER_GAIN : unsigned(33 downto 0) :=
        to_unsigned(V_GAIN, 17) * to_unsigned(I_GAIN, 17);
    constant POWER_SCALE : unsigned(42 downto 0) :=
        to_unsigned(WINDOW_SAMPLES, 13) * to_unsigned(1000000000, 30);

    type stage_t is (idle, issue, multiply, divide_start, divide_wait,
                     sqrt_start, sqrt_wait, publish);
    type operation_t is (voltage_mean, voltage_units, current_mean, current_units,
                         active_units, apparent_root, nonactive_root,
                         reactive_units, factor_units);

    signal stage : stage_t := idle;
    signal operation : operation_t;
    signal v2, i2 : unsigned(28 downto 0);
    signal vi_abs, apparent, nonactive : unsigned(29 downto 0);
    signal sign_p, clip_v, clip_i : std_logic;
    signal apparent_squared : unsigned(57 downto 0);
    signal active_squared   : unsigned(59 downto 0);

    signal div_start, div_done, root_start, root_done : std_logic;
    signal div_num, div_input, div_result : unsigned(63 downto 0);
    signal div_den : unsigned(42 downto 0);
    signal root_in : unsigned(59 downto 0);
    signal root_out : unsigned(29 downto 0);

    signal scale_input  : unsigned(29 downto 0);
    signal scale_gain   : unsigned(33 downto 0);
    signal scale_product : unsigned(63 downto 0);
    signal round_divide : std_logic;
    signal v_reading, i_reading, p_reading, q_reading, pf_reading : unsigned(12 downto 0);

    function display_value(value : unsigned) return unsigned is
        variable result : unsigned(12 downto 0) := (others => '1');
    begin
        if value <= 8191 then
            result := resize(value, result'length);
        end if;
        return result;
    end function;
begin
    div_start  <= '1' when stage = divide_start else '0';
    root_start <= '1' when stage = sqrt_start else '0';

    divider : entity work.unsigned_divider
        generic map (NUM_WIDTH => 64, DEN_WIDTH => 43)
        port map (
            clk => clk, reset => reset, start => div_start, numerator => div_input,
            denominator => div_den, quotient => div_result, done => div_done
        );

    square_root : entity work.integer_sqrt
        generic map (ROOT_WIDTH => 30)
        port map (
            clk => clk, reset => reset, start => root_start, radicand => root_in,
            root => root_out, done => root_done
        );

    process (clk)
    begin
        if rising_edge(clk) then
            -- Register the products before subtraction or rounding.
            apparent_squared <= v2 * i2;
            active_squared   <= vi_abs * vi_abs;
            result_valid     <= '0';

            if reset = '1' then
                stage        <= idle;
                voltage      <= (others => '0');
                current      <= (others => '0');
                active_power <= (others => '0');
                reactive     <= (others => '0');
                power_factor <= (others => '0');
                negative_p   <= '0';
                v_over       <= '0';
                i_over       <= '0';
            else
                case stage is
                    when idle =>
                        if window_valid = '1' then
                            v2        <= sum_v2;
                            i2        <= sum_i2;
                            vi_abs    <= unsigned(abs(sum_vi));
                            sign_p    <= sum_vi(sum_vi'high);
                            clip_v    <= v_clipped;
                            clip_i    <= i_clipped;
                            operation <= voltage_mean;
                            stage     <= issue;
                        end if;

                    when issue =>
                        round_divide <= '1';
                        stage <= multiply;
                        case operation is
                            when voltage_mean | current_mean =>
                                -- Keep 16 fraction bits in the mean and 8 in its root.
                                if operation = voltage_mean then
                                    div_num <= shift_left(resize(v2, div_num'length), 16);
                                else
                                    div_num <= shift_left(resize(i2, div_num'length), 16);
                                end if;
                                div_den <= to_unsigned(WINDOW_SAMPLES, div_den'length);
                                round_divide <= '0';
                                stage <= divide_start;

                            when voltage_units =>
                                scale_input <= root_out;
                                scale_gain  <= to_unsigned(V_GAIN, scale_gain'length);
                                div_den     <= to_unsigned(256 * 1000, div_den'length);

                            when current_units =>
                                scale_input <= root_out;
                                scale_gain  <= to_unsigned(I_GAIN, scale_gain'length);
                                div_den     <= to_unsigned(256 * 100, div_den'length);

                            when active_units =>
                                scale_input <= vi_abs;
                                scale_gain  <= POWER_GAIN;
                                div_den     <= POWER_SCALE;

                            when apparent_root =>
                                root_in <= resize(apparent_squared, root_in'length);
                                stage   <= sqrt_start;

                            when nonactive_root =>
                                -- S^2 - P^2 before any unit conversion or display rounding.
                                if apparent_squared >= active_squared then
                                    root_in <= resize(apparent_squared, root_in'length) -
                                               active_squared;
                                else
                                    root_in <= (others => '0');
                                end if;
                                stage <= sqrt_start;

                            when reactive_units =>
                                scale_input <= nonactive;
                                scale_gain  <= POWER_GAIN;
                                div_den     <= POWER_SCALE;

                            when factor_units =>
                                if apparent = 0 then
                                    pf_reading <= (others => '0');
                                    stage      <= publish;
                                else
                                    scale_input <= vi_abs;
                                    scale_gain  <= to_unsigned(1000, scale_gain'length);
                                    div_den     <= resize(apparent, div_den'length);
                                end if;
                        end case;

                    when multiply =>
                        scale_product <= scale_input * scale_gain;
                        stage <= divide_start;

                    when divide_start =>
                        stage <= divide_wait;

                    when divide_wait =>
                        if div_done = '1' then
                            case operation is
                                when voltage_mean | current_mean =>
                                    root_in <= resize(div_result, root_in'length);
                                    stage   <= sqrt_start;

                                when voltage_units =>
                                    v_reading <= display_value(div_result);
                                    operation <= current_mean;
                                    stage     <= issue;

                                when current_units =>
                                    i_reading <= display_value(div_result);
                                    operation <= active_units;
                                    stage     <= issue;

                                when active_units =>
                                    p_reading <= display_value(div_result);
                                    operation <= apparent_root;
                                    stage     <= issue;

                                when reactive_units =>
                                    q_reading <= display_value(div_result);
                                    operation <= factor_units;
                                    stage     <= issue;

                                when factor_units =>
                                    if div_result > 1000 then
                                        pf_reading <= to_unsigned(1000, pf_reading'length);
                                    else
                                        pf_reading <= resize(div_result, pf_reading'length);
                                    end if;
                                    stage <= publish;

                                when others =>
                                    stage <= idle;
                            end case;
                        end if;

                    when sqrt_start =>
                        stage <= sqrt_wait;

                    when sqrt_wait =>
                        if root_done = '1' then
                            case operation is
                                when voltage_mean =>
                                    operation <= voltage_units;
                                when current_mean =>
                                    operation <= current_units;
                                when apparent_root =>
                                    apparent  <= root_out;
                                    operation <= nonactive_root;
                                when nonactive_root =>
                                    nonactive <= root_out;
                                    operation <= reactive_units;
                                when others =>
                                    null;
                            end case;
                            stage <= issue;
                        end if;

                    when publish =>
                        voltage      <= v_reading;
                        current      <= i_reading;
                        active_power <= p_reading;
                        reactive     <= q_reading;
                        power_factor <= pf_reading;
                        v_over       <= clip_v;
                        i_over       <= clip_i;
                        negative_p   <= sign_p;
                        result_valid <= '1';
                        stage        <= idle;
                end case;
            end if;
        end if;
    end process;

    -- Scaled operations round once, immediately before division.
    div_input <= scale_product + resize(shift_right(div_den, 1), div_num'length)
                 when round_divide = '1' else div_num;
end architecture;
