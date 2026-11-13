library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity window_accumulator is
    generic (
        WINDOW_SAMPLES : positive range 1 to 8000 := 8000;
        V_ZERO_CODE    : natural range 0 to 255 := 128;
        I_ZERO_CODE    : natural range 0 to 255 := 128
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        discard      : in  std_logic;
        sample_valid : in  std_logic;
        v_code       : in  unsigned(7 downto 0);
        i_code       : in  unsigned(7 downto 0);
        sum_v2       : out unsigned(28 downto 0);
        sum_i2       : out unsigned(28 downto 0);
        sum_vi       : out signed(29 downto 0);
        v_clipped    : out std_logic;
        i_clipped    : out std_logic;
        window_valid : out std_logic
    );
end entity;

architecture rtl of window_accumulator is
    signal samples : natural range 0 to WINDOW_SAMPLES - 1 := 0;
    signal v2_acc  : unsigned(28 downto 0) := (others => '0');
    signal i2_acc  : unsigned(28 downto 0) := (others => '0');
    signal vi_acc  : signed(29 downto 0) := (others => '0');
    signal v_clip_acc, i_clip_acc : std_logic := '0';

    signal v_centered, i_centered : signed(8 downto 0);
    signal v_squared, i_squared   : signed(17 downto 0);
    signal vi_product             : signed(17 downto 0);
begin
    v_centered <= signed('0' & v_code) - to_signed(V_ZERO_CODE, 9);
    i_centered <= signed('0' & i_code) - to_signed(I_ZERO_CODE, 9);
    v_squared  <= v_centered * v_centered;
    i_squared  <= i_centered * i_centered;
    vi_product <= v_centered * i_centered;

    process (clk)
        variable next_v2, next_i2 : unsigned(28 downto 0);
        variable next_vi          : signed(29 downto 0);
        variable next_v_clip, next_i_clip : std_logic;
    begin
        if rising_edge(clk) then
            window_valid <= '0';
            if reset = '1' or discard = '1' then
                samples  <= 0;
                v2_acc   <= (others => '0');
                i2_acc   <= (others => '0');
                vi_acc   <= (others => '0');
                v_clip_acc <= '0';
                i_clip_acc <= '0';
            elsif sample_valid = '1' then
                next_v2 := v2_acc + resize(unsigned(v_squared), v2_acc'length);
                next_i2 := i2_acc + resize(unsigned(i_squared), i2_acc'length);
                next_vi := vi_acc + resize(vi_product, vi_acc'length);
                next_v_clip := v_clip_acc;
                next_i_clip := i_clip_acc;
                if v_code = 0 or v_code = 255 then
                    next_v_clip := '1';
                end if;
                if i_code = 0 or i_code = 255 then
                    next_i_clip := '1';
                end if;

                if samples = WINDOW_SAMPLES - 1 then
                    sum_v2       <= next_v2;
                    sum_i2       <= next_i2;
                    sum_vi       <= next_vi;
                    v_clipped    <= next_v_clip;
                    i_clipped    <= next_i_clip;
                    window_valid <= '1';
                    samples      <= 0;
                    v2_acc       <= (others => '0');
                    i2_acc       <= (others => '0');
                    vi_acc       <= (others => '0');
                    v_clip_acc   <= '0';
                    i_clip_acc   <= '0';
                else
                    samples  <= samples + 1;
                    v2_acc   <= next_v2;
                    i2_acc   <= next_i2;
                    vi_acc   <= next_vi;
                    v_clip_acc <= next_v_clip;
                    i_clip_acc <= next_i_clip;
                end if;
            end if;
        end if;
    end process;
end architecture;
