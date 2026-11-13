library ieee;
use ieee.std_logic_1164.all;

entity sample_pair is
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        sample_tick  : in  std_logic;
        v_ready      : in  std_logic;
        i_ready      : in  std_logic;
        sample_valid : out std_logic;
        missed       : out std_logic
    );
end entity;

architecture rtl of sample_pair is
    signal slot_open : std_logic := '0';
    signal sent      : std_logic := '0';
    signal pair_now  : std_logic;
begin
    pair_now <= slot_open and v_ready and i_ready and not sent and not sample_tick;
    sample_valid <= pair_now;
    missed <= sample_tick and slot_open and not sent;

    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                slot_open <= '0';
                sent      <= '0';
            elsif sample_tick = '1' then
                slot_open <= '1';
                sent      <= '0';
            elsif pair_now = '1' then
                sent <= '1';
            end if;
        end if;
    end process;
end architecture;
