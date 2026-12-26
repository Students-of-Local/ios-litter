. "$ROUNDS/lib.sh"
stub_up
for k in 1 2 3 4 5 6; do tree k$k; quick K$k; done
smoke K1 +smoke-shell
smoke K6 +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
