. "$ROUNDS/lib.sh"
stub_up
tree base; quick L
bench singles1 L "" DIAG_LAB=singles; grep '^LAB' "$OUT/singles1.log"
bench singles2 L "" DIAG_LAB=singles; grep '^LAB' "$OUT/singles2.log"
