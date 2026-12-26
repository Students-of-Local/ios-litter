. "$ROUNDS/lib.sh"
stub_up
tree c2; quick C
smoke C +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
tree clean; quick M
shots C new; shots M old
tree n2; quick N
tree base2; quick B
for n in 1 2 3; do bench "cB$n" B "" DIAG_COLD=1 DIAG_OUT="$OUT/cB$n"; bench "cN$n" N "" DIAG_COLD=1 DIAG_OUT="$OUT/cN$n"; done
for n in 1 2 3; do bench "wB$n" B "" DIAG_WARM=1 DIAG_OUT="$OUT/wB$n"; bench "wN$n" N "" DIAG_WARM=1 DIAG_OUT="$OUT/wN$n"; done
