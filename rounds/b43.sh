. "$ROUNDS/lib.sh"
stub_up
tree d2; quick E
for v in none termA; do bench term-$v E "$v" DIAG_TERM=1 DIAG_OUT="$OUT/term-$v"; done
bench parkedspin A parked DIAG_WARM=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/parkedspin"
bench spin A "" DIAG_WARM=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/spin"
