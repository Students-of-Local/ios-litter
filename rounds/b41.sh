. "$ROUNDS/lib.sh"
stub_up
tree d1; quick E
bench term1 E "" DIAG_TERM=1 DIAG_OUT="$OUT/term1"
bench termA E termA DIAG_TERM=1 DIAG_OUT="$OUT/termA"
for n in 1 2 3; do
bench cold$n E "" DIAG_COLD=1 DIAG_OUT="$OUT/cold$n"
bench warmall$n E "" DIAG_COLD=1 DIAG_WARMUP=panel,palette,terminal,popover DIAG_OUT="$OUT/warmall$n"
bench warmdraw$n E "" DIAG_COLD=1 DIAG_WARMUP=panel,palette,terminal,popover,draw DIAG_OUT="$OUT/warmdraw$n"
done
grep -h WARM "$OUT"/warm*.log
bench coldspin E "" DIAG_COLD=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/coldspin"
bench warmspin E "" DIAG_COLD=1 DIAG_WARMUP=panel,palette,terminal,popover,draw DIAG_SAMPLE=spin DIAG_OUT="$OUT/warmspin"
