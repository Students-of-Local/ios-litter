. "$ROUNDS/lib.sh"
stub_up
tree n6; quick V
tree base4; quick B
sleep 60
i=0; for x in B V V B V B B V V B; do i=$((i+1)); app "$x$i" $x 45 1; done
