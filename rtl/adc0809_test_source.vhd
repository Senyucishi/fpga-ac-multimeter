library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adc0809_test_source is
    generic (
        CURRENT_CHANNEL   : boolean := false;
        CONVERSION_CYCLES : positive := 4500
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        test_set : in  natural range 0 to 2;
        start    : in  std_logic;
        oe       : in  std_logic;
        eoc      : out std_logic;
        data     : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of adc0809_test_source is
    -- One 50 Hz period at 8,000 samples/s, with ADC midscale at 128.
    -- Set 0 uses 96 voltage codes and 64 current codes with a 60 degree lag.
    type sample_table_t is array (0 to 159) of natural range 0 to 255;
    constant VOLTAGE_SAMPLES : sample_table_t := (
        128, 132, 136, 139, 143, 147, 150, 154, 158, 161, 165, 168, 172, 175, 178, 181,
        184, 187, 190, 193, 196, 198, 201, 203, 206, 208, 210, 212, 214, 215, 217, 218,
        219, 220, 221, 222, 223, 223, 224, 224, 224, 224, 224, 223, 223, 222, 221, 220,
        219, 218, 217, 215, 214, 212, 210, 208, 206, 203, 201, 198, 196, 193, 190, 187,
        184, 181, 178, 175, 172, 168, 165, 161, 158, 154, 150, 147, 143, 139, 136, 132,
        128, 124, 120, 117, 113, 109, 106, 102,  98,  95,  91,  88,  84,  81,  78,  75,
         72,  69,  66,  63,  60,  58,  55,  53,  50,  48,  46,  44,  42,  41,  39,  38,
         37,  36,  35,  34,  33,  33,  32,  32,  32,  32,  32,  33,  33,  34,  35,  36,
         37,  38,  39,  41,  42,  44,  46,  48,  50,  53,  55,  58,  60,  63,  66,  69,
         72,  75,  78,  81,  84,  88,  91,  95,  98, 102, 106, 109, 113, 117, 120, 124
    );
    constant CURRENT_SAMPLES : sample_table_t := (
         73,  74,  75,  77,  78,  80,  82,  83,  85,  87,  89,  91,  93,  95,  97, 100,
        102, 104, 107, 109, 111, 114, 116, 119, 121, 124, 126, 129, 131, 134, 136, 139,
        141, 144, 146, 149, 151, 153, 156, 158, 160, 162, 164, 166, 168, 170, 172, 174,
        176, 177, 179, 180, 182, 183, 184, 185, 186, 187, 188, 189, 190, 190, 191, 191,
        192, 192, 192, 192, 192, 192, 191, 191, 191, 190, 189, 189, 188, 187, 186, 185,
        183, 182, 181, 179, 178, 176, 174, 173, 171, 169, 167, 165, 163, 161, 159, 156,
        154, 152, 149, 147, 145, 142, 140, 137, 135, 132, 130, 127, 125, 122, 120, 117,
        115, 112, 110, 107, 105, 103, 100,  98,  96,  94,  92,  90,  88,  86,  84,  82,
         80,  79,  77,  76,  74,  73,  72,  71,  70,  69,  68,  67,  66,  66,  65,  65,
         64,  64,  64,  64,  64,  64,  65,  65,  65,  66,  67,  67,  68,  69,  70,  71
    );

    constant IN_PHASE_SAMPLES : sample_table_t := (
        128, 131, 134, 137, 141, 144, 147, 150, 153, 156, 159, 161, 164, 167, 170, 172,
        175, 178, 180, 182, 185, 187, 189, 191, 193, 195, 196, 198, 199, 201, 202, 203,
        204, 205, 206, 206, 207, 207, 208, 208, 208, 208, 208, 207, 207, 206, 206, 205,
        204, 203, 202, 201, 199, 198, 196, 195, 193, 191, 189, 187, 185, 182, 180, 178,
        175, 172, 170, 167, 164, 161, 159, 156, 153, 150, 147, 144, 141, 137, 134, 131,
        128, 125, 122, 119, 115, 112, 109, 106, 103, 100,  97,  95,  92,  89,  86,  84,
         81,  78,  76,  74,  71,  69,  67,  65,  63,  61,  60,  58,  57,  55,  54,  53,
         52,  51,  50,  50,  49,  49,  48,  48,  48,  48,  48,  49,  49,  50,  50,  51,
         52,  53,  54,  55,  57,  58,  60,  61,  63,  65,  67,  69,  71,  74,  76,  78,
         81,  84,  86,  89,  92,  95,  97, 100, 103, 106, 109, 112, 115, 119, 122, 125
    );
    constant REVERSE_SAMPLES : sample_table_t := (
        128, 131, 133, 136, 138, 140, 143, 145, 148, 150, 152, 155, 157, 159, 161, 164,
        166, 168, 170, 171, 173, 175, 177, 178, 180, 181, 183, 184, 185, 186, 187, 188,
        189, 190, 190, 191, 191, 192, 192, 192, 192, 192, 192, 192, 191, 191, 190, 190,
        189, 188, 187, 186, 185, 184, 183, 181, 180, 178, 177, 175, 173, 171, 170, 168,
        166, 164, 161, 159, 157, 155, 152, 150, 148, 145, 143, 140, 138, 136, 133, 131,
        128, 125, 123, 120, 118, 116, 113, 111, 108, 106, 104, 101,  99,  97,  95,  92,
         90,  88,  86,  85,  83,  81,  79,  78,  76,  75,  73,  72,  71,  70,  69,  68,
         67,  66,  66,  65,  65,  64,  64,  64,  64,  64,  64,  64,  65,  65,  66,  66,
         67,  68,  69,  70,  71,  72,  73,  75,  76,  78,  79,  81,  83,  85,  86,  88,
         90,  92,  95,  97,  99, 101, 104, 106, 108, 111, 113, 116, 118, 120, 123, 125
    );

    function channel_samples return sample_table_t is
    begin
        if CURRENT_CHANNEL then
            return CURRENT_SAMPLES;
        end if;
        return VOLTAGE_SAMPLES;
    end function;

    constant SAMPLES : sample_table_t := channel_samples;
    signal sample_index : natural range SAMPLES'range := 0;
    signal remaining    : natural range 0 to CONVERSION_CYCLES := 0;
    signal start_prev   : std_logic := '0';
    signal selected_sample : natural range 0 to 255;
    signal converted    : std_logic_vector(7 downto 0) := x"80";
begin
    eoc  <= '1' when remaining = 0 else '0';
    data <= converted when oe = '1' else x"80";

    process (test_set, sample_index)
    begin
        case test_set is
            when 0 =>
                selected_sample <= SAMPLES(sample_index);
            when 1 =>
                selected_sample <= IN_PHASE_SAMPLES(sample_index);
            when 2 =>
                if CURRENT_CHANNEL then
                    selected_sample <= 256 - REVERSE_SAMPLES(sample_index);
                else
                    selected_sample <= REVERSE_SAMPLES(sample_index);
                end if;
        end case;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                start_prev   <= '0';
                remaining    <= 0;
                sample_index <= 0;
                converted    <= x"80";
            else
                start_prev <= start;
                if start_prev = '1' and start = '0' then
                    remaining <= CONVERSION_CYCLES;
                elsif remaining /= 0 then
                    remaining <= remaining - 1;
                    if remaining = 1 then
                        converted <= std_logic_vector(to_unsigned(selected_sample, converted'length));
                        if sample_index = SAMPLES'high then
                            sample_index <= SAMPLES'low;
                        else
                            sample_index <= sample_index + 1;
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture;
