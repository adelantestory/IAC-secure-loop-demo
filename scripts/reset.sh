#!/usr/bin/env bash
#
# reset.sh — restore the IaC demo to a clean baseline.
#
# Deletes local demo branches, recreates them from canonical files in
# branches/, reopens seeded issues (via gh CLI if available).
# Takes under 60 seconds.
#
# Usage:
#   ./scripts/reset.sh           # reset everything
#   ./scripts/reset.sh --local   # reset local only, don't touch remote
#
set -euo pipefail

LOCAL_ONLY=false
for arg in "$@"; do
  case "$arg" in
    --local) LOCAL_ONLY=true ;;
  esac
done

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

DEMO_BRANCHES=(
  "demo/01-copilot-audit"
  "demo/02-gates-catch"
  "demo/03-hardened"
  "demo/04-cli-workflow"
  "demo/05-terraform-lens"
)

echo "→ Resetting demo to main branch"
git checkout main
git pull --ff-only origin main 2>/dev/null || true

for branch in "${DEMO_BRANCHES[@]}"; do
  echo "→ Removing local branch: $branch"
  git branch -D "$branch" 2>/dev/null || true

  if ! $LOCAL_ONLY; then
    echo "→ Removing remote branch: $branch"
    git push origin --delete "$branch" 2>/dev/null || true
  fi
done

echo "→ Recreating demo branches from branches/ source"
for branch in "${DEMO_BRANCHES[@]}"; do
  dir_name="${branch/\//-}"
  src="branches/${dir_name}"
  if [[ ! -d "$src" ]]; then
    echo "  skip: $src not present"
    continue
  fi

  git checkout -b "$branch"
  cp -r "$src"/* . 2>/dev/null || true
  git add -A
  git commit -m "demo: reset $branch to canonical state" || true

  if ! $LOCAL_ONLY; then
    git push -u origin "$branch" --force
  fi

  git checkout main
done

if command -v gh >/dev/null 2>&1 && ! $LOCAL_ONLY; then
  echo "→ Reopening seeded issues (via gh CLI)"
  for issue_file in seeded-issues/*.md; do
    [[ -f "$issue_file" ]] || continue
    title=$(head -n 1 "$issue_file" | sed 's/^# //')
    body=$(tail -n +2 "$issue_file")
    existing=$(gh issue list --search "$title in:title" --json number --jq '.[0].number' 2>/dev/null || true)
    if [[ -n "$existing" && "$existing" != "null" ]]; then
      gh issue close "$existing" >/dev/null 2>&1 || true
    fi
    gh issue create --title "$title" --body "$body" --label "demo" >/dev/null
  done
fi

echo "✓ Demo reset complete. You are on main."
