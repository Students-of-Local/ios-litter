#!/bin/bash
n=$1; out=$RUNNER_TEMP/out; rm -rf "$out"; mkdir -p "$out"
for try in $(seq 180); do
  git fetch -q origin mac-rounds 2>/dev/null
  if git cat-file -e "FETCH_HEAD:rounds/$n.sh" 2>/dev/null; then
    rm -rf "$RUNNER_TEMP/rounds"; mkdir -p "$RUNNER_TEMP/rounds"
    git archive FETCH_HEAD rounds | tar x -C "$RUNNER_TEMP"
    OUT=$out ROUNDS=$RUNNER_TEMP/rounds bash "$RUNNER_TEMP/rounds/$n.sh" 2>&1 | tee "$out/round.log" | cut -c1-300 | tail -400
    [ -e "$out/stop" ] && echo "LOOP_DONE=1" >> "$GITHUB_ENV"
    exit 0
  fi
  sleep 15
done
echo "no round $n within 45 minutes"; echo "LOOP_DONE=1" >> "$GITHUB_ENV"
