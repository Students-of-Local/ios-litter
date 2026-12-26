. "$ROUNDS/lib.sh"
stub_up
tree base; quick B || exit 1
tree n1; quick N || exit 1
bench b-1 B "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette
bench n-1 N "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette
bench n-2 N "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette
bench b-2 B "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette
bench b-3 B "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette
bench n-3 N "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette
app B1 B 45 1
app N2 N 45 1
app N3 N 45 1
app B4 B 45 1
app B5 B 45 1
app N6 N 45 1
app N7 N 45 1
app B8 B 45 1
