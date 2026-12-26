. "$ROUNDS/lib.sh"
stub_up
tree d5; quick G
bench seg G "" DIAG_LAB=seg; grep -h '^SEG' "$OUT/seg.log"
"$T/G.app/Contents/MacOS/LocalStudio" +snapshot "$OUT/shots" shell 2>/dev/null | tail -1
