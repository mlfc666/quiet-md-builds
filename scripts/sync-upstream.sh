#!/usr/bin/env bash
# Snapshot an upstream release tag into this fork's main branch.
#
#   scripts/sync-upstream.sh release <tag> <tag-sha>
#
# The fork follows only upstream release tags: it never tracks upstream's
# branch and never merges upstream history. main's tree is always:
#   upstream tag's tree  +  this fork's overlay files (scripts/fork-overlay.txt)
# and this fork's source changes are kept as patches/stable/*.patch, applied by
# scripts/apply-fork-patches.sh in the build workflows. `.upstream-baseline`
# records which upstream commit the snapshot came from.
set -euo pipefail

tag=${1:?usage: sync-upstream.sh <tag> <tag-sha>}
upstream=${2:?usage: sync-upstream.sh <tag> <tag-sha>}

cd "${GITHUB_WORKSPACE:-$(git rev-parse --show-toplevel)}"
git fetch --no-tags origin '+refs/heads/main:refs/remotes/origin/main'
git config user.name >/dev/null 2>&1 || git config user.name 'github-actions[bot]'
git config user.email >/dev/null 2>&1 || git config user.email '41898282+github-actions[bot]@users.noreply.github.com'

# Work tree = upstream tag's tree, then the overlay files from main.
git checkout -q -B main refs/remotes/origin/main
git read-tree --reset -u "$upstream"
git show refs/remotes/origin/main:scripts/fork-overlay.txt | grep -v '^[[:space:]]*$' | while read -r path; do
  [ -n "$path" ] || continue
  # Remove the old copy first: checkout with a pathspec keeps files that the
  # fork's version does not have.
  rm -rf -- "$path"
  git checkout refs/remotes/origin/main -- "$path"
done
printf '%s\n' "$upstream" > .upstream-baseline
git add -A
if git diff --cached --quiet; then
  echo "main: tree already matches upstream $tag ($(git rev-parse --short "$upstream")); nothing to push."
  exit 0
fi

# Commit the resolved tree as a merge whose first parent is our previous tip
# and second parent is the upstream tag commit. The tree is chosen explicitly
# (upstream + overlay), so there are no merge conflicts, while upstream's
# history stays reachable for changelogs and comparisons.
old=$(git rev-parse HEAD)
tree=$(git write-tree)
if [ "$old" = "$upstream" ]; then
  commit=$(printf 'sync: snapshot upstream %s + fork overlay\n' "$tag" | git commit-tree "$tree" -p "$old")
else
  commit=$(printf 'sync: snapshot upstream %s + fork overlay\n' "$tag" | git commit-tree "$tree" -p "$old" -p "$upstream")
fi
git reset -q --soft "$commit"

# Prove the patch series applies before moving main or publishing a tag.
# A patch that upstream absorbed or changed shows up here as a failed sync,
# never as a release whose builds all fail later.
check=$(mktemp -d)
git worktree add -q --detach "$check" "$commit"
if ! (cd "$check" && bash scripts/apply-fork-patches.sh patches/stable); then
  git worktree remove --force "$check" 2>/dev/null || rm -rf "$check"
  git worktree prune
  git reset -q --hard HEAD^
  echo "::error::fork patches do not apply on upstream $tag ($(git rev-parse --short "$upstream")); update patches/stable and retry." >&2
  exit 1
fi
git worktree remove --force "$check" 2>/dev/null || rm -rf "$check"
git worktree prune

# A push made with the workflow's GITHUB_TOKEN is an App token and GitHub
# refuses it when the new tree carries workflow files, even ones identical to
# main's. FORK_TOKEN is a user PAT with the `workflow` scope: git's smart HTTP
# wants it as the password for x-access-token, supplied via GIT_ASKPASS so it
# never lands in the remote URL or the command line.
if [ -n "${FORK_TOKEN:-}" ]; then
  # Checkout leaves an Authorization header for GITHUB_TOKEN in the local
  # config; drop it or the request carries two credentials.
  git config --unset-all http.https://github.com/.extraheader 2>/dev/null || true
  askpass=$(mktemp)
  printf '#!/bin/sh\nprintf "%%s\\n" %q\n' "$FORK_TOKEN" > "$askpass"
  chmod 700 "$askpass"
  GIT_ASKPASS="$askpass" GIT_TERMINAL_PROMPT=0 \
    git -c credential.helper= \
      push "https://x-access-token@github.com/${GITHUB_REPOSITORY:-mlfc666/quiet-md-builds}.git" \
        "HEAD:refs/heads/main"
  rc=$?
  rm -f "$askpass"
  exit "$rc"
else
  git push origin "HEAD:refs/heads/main"
fi
