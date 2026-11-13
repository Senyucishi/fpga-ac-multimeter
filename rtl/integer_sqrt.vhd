library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity integer_sqrt is
    generic (ROOT_WIDTH : positive);
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        start    : in  std_logic;
        radicand : in  unsigned(2 * ROOT_WIDTH - 1 downto 0);
        root     : out unsigned(ROOT_WIDTH - 1 downto 0);
        done     : out std_logic
    );
end entity;

architecture rtl of integer_sqrt is
    signal pairs_left : natural range 0 to ROOT_WIDTH := 0;
    signal data_bits  : unsigned(radicand'range);
    signal partial    : unsigned(ROOT_WIDTH - 1 downto 0);
    signal residue    : unsigned(ROOT_WIDTH downto 0);
begin
    process (clk)
        variable trial, next_residue : unsigned(ROOT_WIDTH + 2 downto 0);
        variable next_root           : unsigned(ROOT_WIDTH - 1 downto 0);
    begin
        if rising_edge(clk) then
            done <= '0';
            if reset = '1' then
                pairs_left <= 0;
            elsif pairs_left /= 0 then
                next_residue := residue & data_bits(data_bits'high downto data_bits'high - 1);
                trial := '0' & partial & "01";
                next_root := shift_left(partial, 1);
                if next_residue >= trial then
                    next_residue := next_residue - trial;
                    next_root(0) := '1';
                end if;
                partial    <= next_root;
                residue    <= resize(next_residue, residue'length);
                data_bits  <= shift_left(data_bits, 2);
                pairs_left <= pairs_left - 1;

                if pairs_left = 1 then
                    root <= next_root;
                    done <= '1';
                end if;
            elsif start = '1' then
                pairs_left <= ROOT_WIDTH;
                data_bits  <= radicand;
                partial    <= (others => '0');
                residue    <= (others => '0');
            end if;
        end if;
    end process;
end architecture;
