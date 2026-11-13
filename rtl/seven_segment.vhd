library ieee;
use ieee.std_logic_1164.all;

entity seven_segment is
    port (
        symbol   : in  std_logic_vector(3 downto 0);
        segments : out std_logic_vector(6 downto 0)
    );
end entity;

architecture rtl of seven_segment is
begin
    -- DE1-SoC uses active-low segments in g,f,e,d,c,b,a order.
    with symbol select segments <=
        "1000000" when x"0",
        "1111001" when x"1",
        "0100100" when x"2",
        "0110000" when x"3",
        "0011001" when x"4",
        "0010010" when x"5",
        "0000010" when x"6",
        "1111000" when x"7",
        "0000000" when x"8",
        "0010000" when x"9",
        "0111111" when x"A", -- minus
        "1110111" when x"B", -- lower segment marks the decimal point
        "1000000" when x"C", -- O
        "1000111" when x"D", -- L
        "1111111" when others;
end architecture;
