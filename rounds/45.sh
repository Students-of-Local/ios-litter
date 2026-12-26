. "$ROUNDS/lib.sh"
stub_up
tree n5i; quick I
tree n5; quick S
tree n4; quick N
bench trace I "" DIAG_WARM=1 DIAG_BODIES=1 DIAG_OUT="$OUT/trace"
for n in 1 2 3; do bench "wN$n" N "" DIAG_WARM=1 DIAG_OUT="$OUT/wN$n"; bench "wS$n" S "" DIAG_WARM=1 DIAG_OUT="$OUT/wS$n"; done
for n in 1 2 3 4; do app "S$n" S 45 1; app "N$n" N 45 1; done
