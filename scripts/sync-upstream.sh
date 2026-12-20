#!/usr/bin/env bash
# Snapshot an upstream commit into a fork branch under this fork's overlay.
#
#   scripts/sync-upstream.sh track  <upstream-main-sha>   # rewrite upstream-main
#   scripts/sync-upstream.sh release <tag> <tag-sha>      # rewrite main
#
# The fork never merges upstream history. A branch's tree is always:
#   upstream commit's tree  +  this fork's overlay files (scripts/fork-overlay.txt)
# and the fork's source changes are kept as `patches/*/*.patch`, applied by
# scripts/apply-fork-patches.sh in the build workflows. `.upstream-baseline`
# records which upstream commit a snapshot came from.
set -euo pipefail

mode=${1:?usage: sync-upstream.sh track <sha> | release <tag> <sha>}
cd "${GITHUB_WORKSPACE:-$(git rev-parse --show-toplevel)}"

git fetch --no-tags origin '+refs/heads/main:refs/remotes/origin/main'
git config user.name >/dev/null 2>&1 || git config user.name 'github-actions[bot]'
git config user.email >/dev/null 2>&1 || git config user.email '41898282+github-actions[bot]@users.noreply.github.com'

overlay() {
  # The overlay list itself is read from main, so a fix to the list reaches
  # every branch once it is on main.
  git show refs/remotes/origin/main:scripts/fork-overlay.txt | grep -v '^[[:space:]]*$' | while read -r path; do
    [ -n "$path" ] || continue
    # Remove the old copy first: checkout with a pathspec keeps files that the
    # fork's version does not have.
    rm -rf -- "$path"
    git checkout refs/remotes/origin/main -- "$path"
  done
}

snapshot() { # branch upstream-commit commit-message patch-set
  local branch=$1 upstream=$2 message=$3 set=$4
  git fetch --no-tags origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null || true
  if git rev-parse -q --verify "refs/remotes/origin/$branch" >/dev/null; then
    git checkout -q -B "$branch" "refs/remotes/origin/$branch"
  else
    git checkout -q -B "$branch" "$upstream"
  fi

  # Work tree = upstream commit's tree, then overlay commit files.
  git read-tree --reset -u "$upstream"
  overlay
  printf '%s\n' "$upstream" > .upstream-baseline
  git add -A
  if git diff --cached --quiet; then
    echo "$branch: tree already matches upstream $(git rev-parse --short "$upstream"); nothing to push."
    return 0
  fi

  # Commit the resolved tree as a merge whose first parent is our previous tip
  # and second parent is the upstream commit. The tree is chosen explicitly
  # (upstream + overlay), so there are no merge conflicts, while upstream's
  # commit history stays reachable for changelogs and comparisons.
  old=$(git rev-parse HEAD)
  tree=$(git write-tree)
  if [ "$old" = "$upstream" ]; then
    commit=$(printf '%s\n' "$message" | git commit-tree "$tree" -p "$old")
  else
    commit=$(printf '%s\n' "$message" | git commit-tree "$tree" -p "$old" -p "$upstream")
  fi
  git reset -q --soft "$commit"

  # Prove the patch series applies before moving the branch or publishing a tag.
  # A patch that upstream absorbed or changed shows up here as a failed sync,
  # never as a release whose builds all fail later.
  check=$(mktemp -d)
  git worktree add -q --detach "$check" "$commit"
  if ! (cd "$check" && bash scripts/apply-fork-patches.sh "patches/$set"); then
    git worktree remove --force "$check" 2>/dev/null || rm -rf "$check"
    git worktree prune
    git reset -q --hard HEAD^
    echo "::error::$branch: fork patches do not apply on upstream $(git rev-parse --short "$upstream"); update patches/$set and retry." >&2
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
          "HEAD:refs/heads/$branch"
    rc=$?
    rm -f "$askpass"
    return "$rc"
  else
    git push origin "HEAD:refs/heads/$branch"
  fi
}

case "$mode" in
  track)
    upstream=${2:?track needs an upstream commit}
    snapshot upstream-main "$upstream" "sync: snapshot upstream main $(git rev-parse --short "$upstream")" daily
    ;;
  release)
    tag=${2:?release needs a tag}
    upstream=${3:?release needs the tag commit}
    snapshot main "$upstream" "sync: snapshot upstream $tag + fork overlay" stable
    ;;
  *)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
