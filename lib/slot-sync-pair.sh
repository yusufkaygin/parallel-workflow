#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -lt 3 ]]; then
  cat <<'EOF'
Usage:
  slot sync-pair <slot> <repo-a> <repo-b> [more-repos...]

Examples:
  slot sync-pair w-1 client server
EOF
  exit 1
fi

slot="$1"
shift
repos=("$@")

for repo in "${repos[@]}"; do
  root="$(slot_group_repo_root "$repo")"
  dir="$(slot_group_slot_dir "$repo" "$slot")"

  slot_require_group_slot "$repo" "$slot"
  slot_require_clean_group_slot "$repo" "$slot"
  slot_warn_dirty_group_primary_head_only "$repo"

  primary_head="$(git -C "$root" rev-parse HEAD)"
  git -C "$dir" reset --hard "$primary_head"
  git -C "$dir" clean -fd
done

printf "Synced %s for repo set: %s\n" "$slot" "${repos[*]}"
