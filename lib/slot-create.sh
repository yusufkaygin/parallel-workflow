#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -lt 1 || $# -gt 2 ]]; then
  cat <<'EOF'
Usage:
  slot create <slot> [base-ref]

Examples:
  slot create w-1
  slot create w-2 main
EOF
  exit 1
fi

slot="$1"
base_ref="${2:-HEAD}"
root="$(slot_repo_root)"
worktree_home="$(slot_worktree_home)"
dir="$(slot_dir "$slot")"

mkdir -p "$worktree_home"

if [[ -e "$dir" ]]; then
  slot_die "Slot already exists: $dir"
fi

git -C "$root" worktree add --detach "$dir" "$base_ref"

if slot_should_auto_sync_vscode; then
  slot_sync_vscode_scan_repositories
fi

printf "Created detached slot.\nrepo: %s\nslot: %s\npath: %s\nbase: %s\n" \
  "$root" "$slot" "$dir" "$base_ref"
