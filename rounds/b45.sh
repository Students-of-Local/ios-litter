. "$ROUNDS/lib.sh"
stub_up
tree d4; quick G
for n in 1 2 3; do bench views$n G "" DIAG_LAB=views DIAG_OUT="$OUT/views$n"; grep -h '^LAB' "$OUT/views$n.log"; done
