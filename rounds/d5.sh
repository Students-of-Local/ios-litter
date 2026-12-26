. "$ROUNDS/lib.sh"
stub_up
tree s1; quick S
tree base7; quick B
export DIAG_WARM=1 DIAG_ONLY=send
for n in 1 2 3 4 5; do bench "bs$n" B "" DIAG_OUT="$OUT/bs$n"; bench "ss$n" S "" DIAG_OUT="$OUT/ss$n"; bench "ss1$n" S "" DIAG_OUT="$OUT/ss1$n"; bench "bs1$n" B "" DIAG_OUT="$OUT/bs1$n"; done
