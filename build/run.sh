vvp ../sim/sim.vvp

if [ "$1" = "wv" ]; then
    gtkwave dump.vcd &
fi