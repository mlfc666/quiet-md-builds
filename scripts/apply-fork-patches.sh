#!/usr/bin/env bash
# Apply this fork's patch series on top of the upstream source tree.
#
# Usage: scripts/apply-fork-patches.sh [patches-dir]
#
# The tree in the working directory must already be the exact upstream baseline
# (a release tag or a pinned upstream-main commit) plus this fork's overlay
# files. Patches are applied in filename order with `git am -3`, so a patch
# whose context moved can still apply, while a patch that conflicts with
# upstream fails loudly here instead of being skipped or silently overwritten.
#
# Non-interactive: on any conflict the patch is aborted, the offending files
# are printed in a CI annotation, and the exit status is non-zero.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
patches_dir=${1:-patches}

shopt -s nullglob
list=("$patches_dir"/*.patch)
shopt -u nullglob
if ((${#list[@]} == 0)); then
  echo "No patches in $patches_dir."
  exit 0
fi

git config user.name >/dev/null 2>&1 || git config user.name 'github-actions[bot]'
git config user.email >/dev/null 2>&1 || git config user.email '41898282+github-actions[bot]@users.noreply.github.com'

applied=0
for patch in "${list[@]}"; do
  echo "==> applying $patch"
  if ! git am --3way --no-gpg-sign --quiet "$patch"; then
    conflict=$(git diff --name-only --diff-filter=U 2>/dev/null | tr '\n' ' ')
    unmerged=$(git ls-files -u 2>/dev/null | awk '{print $4}' | sort -u | tr '\n' ' ')
    git am --abort 2>/dev/null || true
    echo "::error::patch $patch does not apply on this baseline; conflicting files: ${conflict:-${unmerged:-<unknown>}}"
    git status --short
    echo "Applied patches before the failure: $applied"
    exit 1
  fi
  applied=$((applied + 1))
done

echo "Applied $applied patch(es):"
printf '  %s\n' "${list[@]}"
