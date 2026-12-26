. "$ROUNDS/lib.sh"
stub_up
tree d5; quick G
bench seg G "" DIAG_LAB=seg; grep -h '^SEG' "$OUT/seg.log"
"$T/G.app/Contents/MacOS/LocalStudio" +snapshot "$OUT/shots" shell 2>/dev/null | tail -1
for n in 1 2; do bench singles$n G "" DIAG_LAB=singles DIAG_OUT="$OUT/singles$n"; grep -h '^LAB' "$OUT/singles$n.log"; done
bench singlespin G "" DIAG_LAB=singles DIAG_SAMPLE=spin DIAG_OUT="$OUT/singlespin"
