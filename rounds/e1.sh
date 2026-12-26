. "$ROUNDS/lib.sh"
stub_up
tree base; quick B
for i in 1 2 3; do app B$i B 45 $i; done
app S1 B 45 1 DIAG_SAMPLE=spin; names S1 B
app S2 B 45 2 DIAG_SAMPLE=spin; names S2 B
