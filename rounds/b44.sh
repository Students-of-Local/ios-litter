. "$ROUNDS/lib.sh"
stub_up
tree d3; quick F
bench lab1 F "" DIAG_LAB=1 DIAG_OUT="$OUT/lab1"
bench lab2 F "" DIAG_LAB=1 DIAG_OUT="$OUT/lab2"
bench labspin F "" DIAG_LAB=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/labspin"
