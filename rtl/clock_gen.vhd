library ieee;
use ieee.std_logic_1164.all;

entity clock_gen is
    port (
        clk         : in  std_logic; -- 50 MHz
        reset       : in  std_logic;
        adc_clk     : out std_logic;
        sample_tick : out std_logic
    );
end entity;

architecture rtl of clock_gen is
    signal adc_count    : natural range 0 to 49 := 0;
    signal sample_count : natural range 0 to 6249 := 0;
begin
    -- 1 MHz square wave for both ADCs. 8 kHz enable for the FPGA logic.
    sample_tick <= '1' when sample_count = 6249 and reset = '0' else '0';

    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                adc_clk      <= '0';
                adc_count    <= 0;
                sample_count <= 0;
            else
                if adc_count = 0 then
                    adc_clk <= '1';
                elsif adc_count = 25 then
                    adc_clk <= '0';
                end if;

                if adc_count = 49 then
                    adc_count <= 0;
                else
                    adc_count <= adc_count + 1;
                end if;

                if sample_count = 6249 then
                    sample_count <= 0;
                else
                    sample_count <= sample_count + 1;
                end if;
            end if;
        end if;
    end process;
end architecture;
