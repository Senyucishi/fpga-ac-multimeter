#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
ghdl=${GHDL:-ghdl}

# GHDL 93 work-library files cannot reliably store non-ASCII source paths.
cp "$root"/rtl/*.vhd "$root"/sim/tb_*.vhd "$build/"
cd "$build"

"$ghdl" -a --std=93 clock_gen.vhd adc0809.vhd sample_pair.vhd window_accumulator.vhd \
    unsigned_divider.vhd integer_sqrt.vhd power_calculator.vhd mode_control.vhd \
    binary_to_bcd.vhd seven_segment.vhd meter_display.vhd ac_multimeter_top.vhd \
    adc0809_test_source.vhd ac_multimeter_selftest_top.vhd tb_*.vhd
for test in tb_power_calculator tb_ac_multimeter tb_ac_multimeter_selftest; do
    "$ghdl" -e --std=93 "$test"
    "$ghdl" -r --std=93 "$test" --assert-level=error
done

if [ "${1:-}" = "--synth" ]; then
    "$ghdl" synth --std=93 ac_multimeter_top > /dev/null
    "$ghdl" synth --std=93 ac_multimeter_selftest_top > /dev/null
fi
