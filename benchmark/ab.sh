#!/usr/bin/env bash
# A/B: the Brook benchmark app built from the working tree against the same
# app built from an older ref, run alternately (machine drift is ~5%, so
# alternating matters) and hidden. Prints each scenario's best median.
#   benchmark/ab.sh                      # vs HEAD, 5 rounds, every scenario
#   ONLY=wide,chain ROUNDS=7 benchmark/ab.sh v1.8.3
# The ref is checked out in a temporary worktree with this benchmark/ copied
# in (so both sides run the same scenarios), and removed afterwards.
set -euo pipefail
cd "$(dirname "$0")"
BENCH="$(pwd)"
REPO="$(cd .. && pwd)"
REF="${1:-HEAD}"
ROUNDS="${ROUNDS:-5}"
ONLY="${ONLY:-}"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/brook-ab.XXXXXX")"
OLD="$TMP/old"
trap 'git -C "$REPO" worktree remove --force "$OLD" >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT

git -C "$REPO" worktree add -q --detach "$OLD" "$REF"
rsync -a --exclude build --exclude .dart_tool --exclude results "$BENCH/" "$OLD/benchmark/"

build() {
  (cd "$1/benchmark/apps/brook" && flutter pub get >/dev/null &&
    flutter build macos --release \
      --dart-define=BENCH_OUT="$TMP/out.json" \
      --dart-define=BENCH_ONLY="$ONLY" >/dev/null 2>&1)
}
echo "== build $REF"; build "$OLD"
echo "== build working tree"; build "$REPO"

app=build/macos/Build/Products/Release/bench_brook.app
for n in $(seq 1 "$ROUNDS"); do
  for side in new old; do
    root="$REPO"; [ "$side" = old ] && root="$OLD"
    rm -f "$TMP/out.json"
    open -W -g -n "$root/benchmark/apps/brook/$app" --args --hidden
    mv "$TMP/out.json" "$TMP/$side-$n.json"
  done
  echo "== round $n/$ROUNDS"
done

python3 - "$TMP" "$REF" <<'PY'
import glob, json, sys
tmp, ref = sys.argv[1], sys.argv[2]
r = {}
for side in ('old', 'new'):
    for f in sorted(glob.glob(f'{tmp}/{side}-*.json')):
        for x in json.load(open(f))['results']:
            if not x.get('ok', True):
                print('NOT OK', side, x['id'], x.get('error', ''))
            if x['id'] == 'memory':
                # A single timing there is noise: compare the bytes.
                m = x.get('metrics', {})
                for k in ('bytesPerValue', 'bytesPerListener'):
                    if k in m:
                        r.setdefault(k, {}).setdefault(side, []).append(m[k])
                continue
            v = x.get('medianUs')
            if v is not None:
                r.setdefault(x['id'], {}).setdefault(side, []).append(v)
print(f"{'scenario':14}{ref[:10]:>10}{'new':>10}{'new/old':>9}  (best median, µs; bytes for memory)")
for k, d in r.items():
    o, n = min(d.get('old', [0])), min(d.get('new', [0]))
    print(f"{k:14}{o:10}{n:10}{(n / o if o else 0):9.2f}  old={sorted(d.get('old', []))} new={sorted(d.get('new', []))}")
PY
