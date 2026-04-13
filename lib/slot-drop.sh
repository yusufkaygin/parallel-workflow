#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -ne 1 ]]; then
  cat <<'EOF'
Usage:
  slot drop <slot>

Example:
  slot drop w-1
EOF
  exit 1
fi

slot="$1"
root="$(slot_repo_root)"
dir="$(slot_dir "$slot")"

slot_require_exists "$slot"

git -C "$root" worktree remove --force "$dir" || true
git -C "$root" worktree prune

if slot_should_auto_sync_vscode; then
  slot_sync_vscode_scan_repositories
fi

printf "Dropped slot %s\n" "$slot"
