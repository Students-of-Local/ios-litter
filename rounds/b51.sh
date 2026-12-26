. "$ROUNDS/lib.sh"
stub_up
tree n2; quick N
tree base3; quick B
sleep 90
for n in 1 2 3; do bench "wB$n" B "" DIAG_WARM=1 DIAG_OUT="$OUT/wB$n"; bench "wN$n" N "" DIAG_WARM=1 DIAG_OUT="$OUT/wN$n"; done
for n in 1 2 3; do app "B$n" B 45 1; app "N$n" N 45 1; done
for n in 1 2; do bench "cB$n" B "" DIAG_COLD=1 DIAG_OUT="$OUT/cB$n"; bench "cN$n" N "" DIAG_COLD=1 DIAG_OUT="$OUT/cN$n"; done
