library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity meter_display is
    port (
        mode         : in  natural range 0 to 4;
        valid        : in  std_logic;
        voltage      : in  unsigned(12 downto 0);
        current      : in  unsigned(12 downto 0);
        active_power : in  unsigned(12 downto 0);
        reactive     : in  unsigned(12 downto 0);
        power_factor : in  unsigned(12 downto 0);
        negative_p   : in  std_logic;
        v_over       : in  std_logic;
        i_over       : in  std_logic;
        overrange    : out std_logic;
        hex0, hex1, hex2, hex3, hex4, hex5 : out std_logic_vector(6 downto 0)
    );
end entity;

architecture rtl of meter_display is
    type symbols_t is array (0 to 5) of std_logic_vector(3 downto 0);
    type segments_t is array (0 to 5) of std_logic_vector(6 downto 0);
    signal symbols : symbols_t;
    signal segments : segments_t;
    signal value : unsigned(12 downto 0) := (others => '0');
    signal bcd : std_logic_vector(15 downto 0);
    signal decimals : natural range 1 to 3;
    signal over : std_logic;
begin
    process (valid, mode, voltage, current, active_power, reactive, power_factor, v_over, i_over)
    begin
        value    <= (others => '0');
        decimals <= 2;
        over     <= '0';
        if valid = '1' then
            case mode is
                when 0 =>
                    value    <= voltage;
                    decimals <= 1;
                    if voltage > 4999 or v_over = '1' then
                        over <= '1';
                    end if;

                when 1 =>
                    value <= current;
                    if current > 4999 or i_over = '1' then
                        over <= '1';
                    end if;

                when 2 =>
                    value <= active_power;
                    if active_power > 2500 or v_over = '1' or i_over = '1' then
                        over <= '1';
                    end if;

                when 3 =>
                    value <= reactive;
                    if reactive > 2500 or v_over = '1' or i_over = '1' then
                        over <= '1';
                    end if;

                when 4 =>
                    value    <= power_factor;
                    decimals <= 3;
                    over     <= v_over or i_over;
            end case;
        end if;
    end process;

    bcd_encoder : entity work.binary_to_bcd
        port map (binary => value, bcd => bcd);

    process (valid, over, bcd, decimals, mode, negative_p, value)
        variable displayed : symbols_t;
    begin
        displayed := (others => x"F");
        if valid = '0' then
            displayed(0 to 3) := (others => x"A");
        elsif over = '1' then
            displayed(1) := x"C";
            displayed(0) := x"D";
        else
            displayed(decimals) := x"B";
            for digit in 0 to 3 loop
                if digit < decimals then
                    displayed(digit) := bcd(4 * digit + 3 downto 4 * digit);
                else
                    displayed(digit + 1) := bcd(4 * digit + 3 downto 4 * digit);
                end if;
            end loop;

            if mode = 2 and negative_p = '1' and value /= 0 then
                displayed(5) := x"A";
            end if;
        end if;
        symbols <= displayed;
    end process;

    decode : for digit in 0 to 5 generate
        decoder : entity work.seven_segment
            port map (symbol => symbols(digit), segments => segments(digit));
    end generate;

    overrange <= over and valid;
    hex0 <= segments(0);
    hex1 <= segments(1);
    hex2 <= segments(2);
    hex3 <= segments(3);
    hex4 <= segments(4);
    hex5 <= segments(5);
end architecture;
