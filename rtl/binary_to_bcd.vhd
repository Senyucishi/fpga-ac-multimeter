library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity binary_to_bcd is
    port (
        binary : in  unsigned(12 downto 0);
        bcd    : out std_logic_vector(15 downto 0)
    );
end entity;

architecture rtl of binary_to_bcd is
begin
    process (binary)
        variable digits : unsigned(15 downto 0);
    begin
        digits := (others => '0');
        for bit_index in binary'high downto binary'low loop
            for digit in 0 to 3 loop
                if digits(digit * 4 + 3 downto digit * 4) >= 5 then
                    digits(digit * 4 + 3 downto digit * 4) :=
                        digits(digit * 4 + 3 downto digit * 4) + 3;
                end if;
            end loop;
            digits := digits(14 downto 0) & binary(bit_index);
        end loop;
        bcd <= std_logic_vector(digits);
    end process;
end architecture;
