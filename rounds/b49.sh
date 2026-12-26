. "$ROUNDS/lib.sh"
stub_up
tree n1; quick N
tree base; quick B
for n in 1 2; do bench singles$n N "" DIAG_LAB=singles DIAG_OUT="$OUT/singles$n"; grep -h '^LAB' "$OUT/singles$n.log"; done
for n in 1 2; do bench base$n B "" DIAG_WARM=1; bench new$n N "" DIAG_WARM=1; done
for n in 1 2 3 4; do app "B$n" B 45 1; app "N$n" N 45 1; done
