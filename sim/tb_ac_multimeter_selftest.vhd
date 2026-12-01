library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ac_multimeter_selftest is
    generic (BOARD_TIMING : boolean := false);
end entity;

architecture bench of tb_ac_multimeter_selftest is
    function debounce_setting return positive is
    begin
        if BOARD_TIMING then
            return 1000000;
        end if;
        return 8;
    end function;

    type segments_t is array (0 to 5) of std_logic_vector(6 downto 0);
    signal clock_50 : std_logic := '0';
    signal key : std_logic_vector(2 downto 0) := "110";
    signal sw : std_logic_vector(1 downto 0) := "00";
    signal hex : segments_t;
    signal ledr : std_logic_vector(9 downto 0);
    signal finished : boolean := false;
begin
    clock_50 <= not clock_50 after 10 ns when not finished;

    dut : entity work.ac_multimeter_selftest_top
        generic map (DEBOUNCE_CYCLES => debounce_setting)
        port map (
            clock_50 => clock_50, key => key, sw => sw, ledr => ledr,
            hex0 => hex(0), hex1 => hex(1), hex2 => hex(2),
            hex3 => hex(3), hex4 => hex(4), hex5 => hex(5)
        );

    process
        procedure expect_mode(constant mode : natural; constant test_set : natural := 0) is
        begin
            assert ledr(9 downto 5) = ('1' & std_logic_vector(to_unsigned(test_set, 2)) & "00")
                report "Self-test did not pass in set " & integer'image(test_set) &
                       ", mode " & integer'image(mode)
                severity failure;
            assert ledr(4 downto 0) = std_logic_vector(shift_left(to_unsigned(1, 5), mode))
                report "Wrong mode selected" severity failure;
            if test_set = 2 and mode = 2 then
                assert hex(5) = "0111111" report "Reverse power must show a minus sign" severity failure;
            end if;
        end procedure;

        procedure next_mode(constant mode, test_set : natural) is
        begin
            key(1) <= '0';
            wait for 2 us;
            expect_mode(mode, test_set);
            key(1) <= '1';
            wait for 2 us;
        end procedure;

        procedure select_set(constant switches : std_logic_vector(1 downto 0);
                             constant test_set : natural) is
        begin
            sw <= switches;
            wait for 1 us;
            assert ledr = ('0' & std_logic_vector(to_unsigned(test_set, 2)) & "0000001")
                and hex(0) = "0111111"
                report "Changing set must clear the old result and select voltage" severity failure;
            wait for 20999000 ns;
            expect_mode(0, test_set);
        end procedure;
    begin
        wait for 200 ns;
        assert ledr = "0000000001" and hex(0) = "0111111"
            report "Reset must show waiting display" severity failure;
        key(0) <= '1';
        wait for 20999800 ns;
        expect_mode(0);
        assert hex = ("0110000", "1110111", "0000000", "0100100", "0011001", "1111111")
            report "Voltage display should be 428.3" severity failure;

        key(2) <= '0';
        wait for 1 ms;
        assert ledr = "1111111111" and hex = (0 to 5 => "0000000")
            report "Lamp test must light all LEDs and segments" severity failure;
        key(2) <= '1';
        wait for 1 ms;
        expect_mode(0);

        if BOARD_TIMING then
            key(1) <= '0';
            wait for 19 ms;
            expect_mode(0);
            wait for 2 ms;
            expect_mode(1);
            key(1) <= '1';
            wait for 1 ms;
        else
            for step in 1 to 5 loop
                next_mode(step mod 5, 0);
            end loop;
            next_mode(1, 0);
        end if;

        assert hex = ("0000010", "0010010", "1110111", "0000000", "0100100", "1111111")
            report "Current display should be 28.56" severity failure;

        select_set("01", 1);
        assert hex = ("0011001", "1110111", "1111000", "0010010", "0110000", "1111111")
            report "In-phase voltage should be 357.4" severity failure;
        if not BOARD_TIMING then
            for mode in 1 to 4 loop
                next_mode(mode, 1);
            end loop;
        end if;

        select_set("10", 2);
        assert hex = ("1000000", "1110111", "0000010", "0000000", "0100100", "1111111")
            report "Reverse-case voltage should be 286.0" severity failure;
        if not BOARD_TIMING then
            for mode in 1 to 4 loop
                next_mode(mode, 2);
            end loop;
            sw <= "11";
            wait for 1 us;
            assert ledr = "0000000001" and hex(0) = "0111111"
                report "Switch state 11 must select set 0" severity failure;
        end if;

        key(0) <= '0';
        wait for 1 ms;
        assert ledr(9) = '0' and ledr(6 downto 0) = "0000001" and hex(0) = "0111111"
            report "KEY0 must restore the waiting voltage mode" severity failure;
        key(0) <= '1';
        wait for 1 ms;

        report "tb_ac_multimeter_selftest passed";
        finished <= true;
        wait;
    end process;
end architecture;
