library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adc0809 is
    port (
        clk         : in  std_logic;
        reset       : in  std_logic;
        sample_tick : in  std_logic;
        eoc         : in  std_logic;
        data_in     : in  std_logic_vector(7 downto 0);
        ale         : out std_logic;
        start       : out std_logic;
        oe          : out std_logic;
        data_out    : out unsigned(7 downto 0);
        ready       : out std_logic
    );
end entity;

architecture rtl of adc0809 is
    type state_t is (idle, latch_address, settle_mux, start_pulse,
                     wait_eoc_low, wait_eoc_high, settle_data);
    signal state    : state_t := idle;
    signal delay    : natural range 0 to 152 := 0;
    signal eoc_meta : std_logic := '1';
    signal eoc_sync : std_logic := '1';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            eoc_meta <= eoc;
            eoc_sync <= eoc_meta;

            if reset = '1' then
                state    <= idle;
                delay    <= 0;
                ale      <= '0';
                start    <= '0';
                oe       <= '0';
                data_out <= (others => '0');
                ready    <= '0';
            elsif sample_tick = '1' then
                -- A new 125 us slot also recovers from a missing EOC.
                state <= latch_address;
                delay <= 14;
                ale   <= '1';
                start <= '0';
                oe    <= '0';
                ready <= '0';
            else
                case state is
                    when idle =>
                        null;

                    when latch_address =>
                        if delay = 0 then
                            state <= settle_mux;
                            delay <= 152;
                            ale   <= '0';
                        else
                            delay <= delay - 1;
                        end if;

                    when settle_mux =>
                        if delay = 0 then
                            state <= start_pulse;
                            delay <= 12;
                            start <= '1';
                        else
                            delay <= delay - 1;
                        end if;

                    when start_pulse =>
                        if delay = 0 then
                            state <= wait_eoc_low;
                            start <= '0';
                        else
                            delay <= delay - 1;
                        end if;

                    when wait_eoc_low =>
                        if eoc_sync = '0' then
                            state <= wait_eoc_high;
                        end if;

                    when wait_eoc_high =>
                        if eoc_sync = '1' then
                            state <= settle_data;
                            delay <= 24;
                            oe    <= '1';
                        end if;

                    when settle_data =>
                        -- The ADC drives the whole bus for 500 ns before capture.
                        if delay = 0 then
                            data_out <= unsigned(data_in);
                            ready    <= '1';
                            oe       <= '0';
                            state    <= idle;
                        else
                            delay <= delay - 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;
