#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -ne 1 ]]; then
  cat <<'EOF'
Usage:
  slot sync <slot>

Example:
  slot sync w-1
EOF
  exit 1
fi

slot="$1"
root="$(slot_repo_root)"
dir="$(slot_dir "$slot")"
primary_head="$(slot_primary_head)"

slot_require_exists "$slot"
slot_require_clean_slot "$slot"
slot_warn_dirty_primary_head_only

git -C "$dir" reset --hard "$primary_head"
git -C "$dir" clean -fd

printf "Synced %s to %s (%s)\n" "$slot" "$root" "$primary_head"
