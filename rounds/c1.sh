. "$ROUNDS/lib.sh"
stub_up
tree n5; quick S
tree base4; quick B
sleep 60
i=0; for x in B S S B S B B S; do i=$((i+1)); app "$x$i" $x 45 1; done
