. "$ROUNDS/lib.sh"
stub_up
tree frz; quick F
export DIAG_WARM=1 DIAG_ONLY=switch,burst
for n in 1 2 3 4 5; do bench "none-$n" F none DIAG_OUT="$OUT/none-$n"; bench "frozen-$n" F frozen DIAG_OUT="$OUT/frozen-$n"; bench "frozen-1$n" F frozen DIAG_OUT="$OUT/frozen-1$n"; bench "none-1$n" F none DIAG_OUT="$OUT/none-1$n"; done
