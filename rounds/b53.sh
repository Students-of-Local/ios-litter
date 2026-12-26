. "$ROUNDS/lib.sh"
stub_up
tree n4i; quick I
tree n4; quick N
tree base4; quick B
bench trace I "" DIAG_WARM=1 DIAG_BODIES=1 DIAG_OUT="$OUT/trace"
for n in 1 2 3; do bench "wB$n" B "" DIAG_WARM=1 DIAG_OUT="$OUT/wB$n"; bench "wN$n" N "" DIAG_WARM=1 DIAG_OUT="$OUT/wN$n"; done
for n in 1 2 3 4; do app "B$n" B 45 1; app "N$n" N 45 1; done
