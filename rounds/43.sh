. "$ROUNDS/lib.sh"
stub_up
tree n2; quick N
tree base3; quick B
sleep 60
for n in 1 2 3 4; do app "B$n" B 45 1; app "N$n" N 45 1; done
app "Nspin" N 45 1 DIAG_SAMPLE=slow
