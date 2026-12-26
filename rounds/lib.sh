export PROVIDER=anthropic MODEL=claude-haiku-5-5 THINKING=low
R=$ROUNDS; T=$RUNNER_TEMP
stub_up() { pkill -f "stub.py 18777"; python3 "$R/stub.py" 18777 > "$T/stub.log" 2>&1 & sleep 1; }
quick() { # name: rebuild only the Swift part of studio-$1 and keep it as $T/$1.app
  ( cd "$GITHUB_WORKSPACE/studio" && nu macos/build.nu --configuration Release ) > "$OUT/build-$1.log" 2>&1 || { echo "BUILD $1 FAILED"; grep -n 'error:' "$OUT/build-$1.log" | head -20; return 1; }
  rm -rf "$T/$1.app"; ditto "$GITHUB_WORKSPACE/studio/macos/build/Release/LocalStudio.app" "$T/$1.app"; echo "built $1 at $(date +%T)"
}
app() { # label app seconds seed [env...]: one stress run
  local label=$1 name=$2 secs=$3 seed=$4; shift 4
  local root=$(mktemp -d "$T/s.XXXXXX") began=$(date +%s)
  env STRESS_TRACE=1 "$@" DIAG_OUT="$OUT/$label" bash "$R/host.sh" "$root" 18777 perl -e 'alarm 480; exec @ARGV' "$T/$name.app/Contents/MacOS/LocalStudio" +stress $secs $seed > "$OUT/$label.log" 2>&1; local code=$?
  echo "=== $label ($name) exit $code after $(($(date +%s) - began)) s, load $(sysctl -n vm.loadavg)"
  grep -E '^(CAL|frame time|main-thread|hitches|thread switch|invariant|FAIL|PASS)|^ +[0-9.]+ s ' "$OUT/$label.log" | cut -c1-300
  pkill -f "$root/d.sock"
}
smoke() { # app flag...
  local name=$1; shift
  for flag in "$@"; do
    local root=$(mktemp -d "$T/s.XXXXXX") began=$(date +%s)
    bash "$R/host.sh" "$root" 18777 perl -e 'alarm 480; exec @ARGV' "$T/$name.app/Contents/MacOS/LocalStudio" $flag > "$OUT/smoke$flag.log" 2>&1; local code=$?
    echo "== $name $flag exit $code after $(($(date +%s) - began)) s"; grep -E 'PASS|FAIL|BAD' "$OUT/smoke$flag.log" | tail -4 | cut -c1-400
    pkill -f "$root/d.sock"
  done
}
names() { # label app: names for our own addresses in a sampled run
  local dir=$OUT/$1 app=$2
  [ -d "$T/$app.dSYM" ] || dsymutil "$(ls "$GITHUB_WORKSPACE"/studio/macos/.build/*/release/LocalStudio | head -1)" -o "$T/$app.dSYM" 2>&1 | tail -2
  local base=$(grep 'MacOS/LocalStudio$' "$dir/images.txt" | head -1 | cut -d' ' -f1)
  atos -i -o "$T/$app.dSYM/Contents/Resources/DWARF/LocalStudio" -arch arm64 -l "0x$base" -f "$dir/addresses.txt" > "$dir/own.txt" 2> "$dir/own.err"
  echo "own names: base $base, $(grep -c 'in LocalStudio' "$dir/own.txt") of $(wc -l < "$dir/addresses.txt")"
}
tree() { # patch [base]: put studio at that commit plus that patch, keeping build products
  [ -d "$GITHUB_WORKSPACE/studio" ] || git clone -q https://github.com/Students-of-Local/local-studio "$GITHUB_WORKSPACE/studio"
  ( cd "$GITHUB_WORKSPACE/studio" && git fetch -q && git reset -q --hard && git clean -fdq -e macos/.build -e macos/Generated -e macos/build -e target && git checkout -q ${2:-f4f893b5f} && { [ ! -s "$R/$1.patch" ] || git apply "$R/$1.patch"; } && git add -A && echo "tree $1 $(git write-tree)" && git reset -q )
}
bench() { # label app offs [env...]
  local label=$1 name=$2 offs=$3; shift 3
  local root=$(mktemp -d "$T/s.XXXXXX") began=$(date +%s)
  env DIAG_BENCH=1 DIAG_OFF="$offs" "$@" bash "$R/host.sh" "$root" 18777 perl -e 'alarm 300; exec @ARGV' "$T/$name.app/Contents/MacOS/LocalStudio" +stress 1 1 > "$OUT/$label.log" 2>&1; local code=$?
  echo "=== $label ($name, off: $offs) exit $code after $(($(date +%s) - began)) s"
  grep -E '^(BENCH|CAL|FAIL)' "$OUT/$label.log" | cut -c1-200
  pkill -f "$root/d.sock"
}
shots() { # app folder [part]
  "$T/$1.app/Contents/MacOS/LocalStudio" +snapshot "$OUT/$2" ${3:-} 2>/dev/null | tail -1
}
