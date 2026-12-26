. "$ROUNDS/lib.sh"
stub_up
tree base6; quick B
tree p1; quick P
tree p2; quick Q
export DIAG_WARM=1 DIAG_ONLY=switch,burst
for n in 1 2 3 4; do bench "base-$n" B "" DIAG_OUT="$OUT/b$n"; bench "both-$n" P "" DIAG_OUT="$OUT/p$n"; bench "fade-$n" Q "" DIAG_OUT="$OUT/q$n"; bench "fade-1$n" Q "" DIAG_OUT="$OUT/q1$n"; bench "both-1$n" P "" DIAG_OUT="$OUT/p1$n"; bench "base-1$n" B "" DIAG_OUT="$OUT/b1$n"; done
unset DIAG_WARM DIAG_ONLY
i=0; for x in B P P B P B B P; do i=$((i+1)); app "$x$i" $x 45 1; done
