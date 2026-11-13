library ieee;
use ieee.std_logic_1164.all;

entity mode_control is
    generic (DEBOUNCE_CYCLES : positive := 1000000);
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        key_n     : in  std_logic;
        mode      : out natural range 0 to 4
    );
end entity;

architecture rtl of mode_control is
    signal key_meta, key_sync, stable_key : std_logic := '1';
    signal count : natural range 0 to DEBOUNCE_CYCLES - 1 := 0;
    signal selection : natural range 0 to 4 := 0;
begin
    mode <= selection;

    process (clk)
    begin
        if rising_edge(clk) then
            key_meta <= key_n;
            key_sync <= key_meta;

            if reset = '1' then
                count      <= 0;
                stable_key <= '1';
                selection  <= 0;
            elsif key_sync = stable_key then
                count <= 0;
            elsif count = DEBOUNCE_CYCLES - 1 then
                count      <= 0;
                stable_key <= key_sync;
                if key_sync = '0' then
                    if selection = 4 then
                        selection <= 0;
                    else
                        selection <= selection + 1;
                    end if;
                end if;
            else
                count <= count + 1;
            end if;
        end if;
    end process;
end architecture;
