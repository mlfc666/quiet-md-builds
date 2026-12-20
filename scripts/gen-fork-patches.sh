#!/usr/bin/env bash
# Regenerate this fork's patch series from its merge commits on main.
#
# Usage: scripts/gen-fork-patches.sh [out-dir]
#
# The baseline is the newest `.upstream-baseline` snapshot commit on the current
# branch. Each later commit that changes upstream-owned source paths is
# exported as a numbered `git format-patch` file; the current series is replaced
# so it always mirrors history. Run on `main` for patches/stable.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
out=${1:-patches}
snapshot=$(git log -1 --format=%H -- .upstream-baseline 2>/dev/null || true)
if [ -z "$snapshot" ]; then
  echo "No .upstream-baseline snapshot commit on this branch." >&2
  exit 1
fi

mkdir -p "$out"
rm -f "$out"/*.patch

commits=$(git rev-list --reverse "$snapshot..HEAD" -- \
  'src/*' 'crates/*' 'Cargo.toml' 'Cargo.lock' 'packaging/*')
n=0
for commit in $commits; do
  n=$((n + 1))
  GIT_COMMITTER_DATE='2024-01-01 00:00:00 +0000' \
    git format-patch --start-number "$n" -1 --full-index --no-signature --zero-commit \
      --ignore-blank-lines -o "$out" "$commit"
done
if ((n == 0)); then
  echo "No source commits since snapshot $snapshot."
  exit 0
fi
ls -1 "$out"/*.patch
