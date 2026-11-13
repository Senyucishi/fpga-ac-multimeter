library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity unsigned_divider is
    generic (
        NUM_WIDTH : positive;
        DEN_WIDTH : positive
    );
    port (
        clk         : in  std_logic;
        reset       : in  std_logic;
        start       : in  std_logic;
        numerator   : in  unsigned(NUM_WIDTH - 1 downto 0);
        denominator : in  unsigned(DEN_WIDTH - 1 downto 0); -- nonzero
        quotient    : out unsigned(NUM_WIDTH - 1 downto 0);
        done        : out std_logic
    );
end entity;

architecture rtl of unsigned_divider is
    signal bits_left : natural range 0 to NUM_WIDTH := 0;
    signal work_bits : unsigned(NUM_WIDTH - 1 downto 0);
    signal divisor   : unsigned(DEN_WIDTH - 1 downto 0);
    signal residue   : unsigned(DEN_WIDTH - 1 downto 0);
begin
    process (clk)
        variable trial : unsigned(DEN_WIDTH downto 0);
        variable next_bits : unsigned(NUM_WIDTH - 1 downto 0);
    begin
        if rising_edge(clk) then
            done <= '0';
            if reset = '1' then
                bits_left <= 0;
            elsif bits_left /= 0 then
                trial := residue & work_bits(work_bits'high);
                next_bits := shift_left(work_bits, 1);
                if trial >= divisor then
                    trial := trial - divisor;
                    next_bits(0) := '1';
                end if;
                residue   <= resize(trial, residue'length);
                work_bits <= next_bits;
                bits_left <= bits_left - 1;

                if bits_left = 1 then
                    quotient <= next_bits;
                    done     <= '1';
                end if;
            elsif start = '1' then
                bits_left <= NUM_WIDTH;
                divisor   <= denominator;
                work_bits <= numerator;
                residue   <= (others => '0');
            end if;
        end if;
    end process;
end architecture;
