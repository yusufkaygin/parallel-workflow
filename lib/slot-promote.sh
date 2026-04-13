#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -ne 1 ]]; then
  cat <<'EOF'
Usage:
  slot promote <slot>

Example:
  slot promote w-1
EOF
  exit 1
fi

slot="$1"
root="$(slot_repo_root)"
dir="$(slot_dir "$slot")"
patch_file="$(mktemp "${TMPDIR:-/tmp}/slot-promote-XXXXXX.patch")"
temp_index="$(mktemp "${TMPDIR:-/tmp}/slot-promote-XXXXXX.index")"
rm -f "$temp_index"

slot_require_exists "$slot"
slot_require_clean_primary
slot_require_no_forbidden_promote_paths "$dir"

cleanup() {
  rm -f "$patch_file" "$temp_index"
}
trap cleanup EXIT

GIT_INDEX_FILE="$temp_index" git -C "$dir" read-tree HEAD
GIT_INDEX_FILE="$temp_index" git -C "$dir" add -A

if GIT_INDEX_FILE="$temp_index" git -C "$dir" diff --cached --quiet HEAD --; then
  printf "Nothing to promote from %s\n" "$slot"
  exit 0
fi

GIT_INDEX_FILE="$temp_index" git -C "$dir" diff --cached --binary > "$patch_file"
git -C "$root" apply --check "$patch_file"
git -C "$root" apply "$patch_file"

git -C "$dir" reset --hard HEAD
git -C "$dir" clean -fd

printf "Promoted changes from %s into primary checkout.\n" "$slot"
printf "Review path: %s\n" "$root"
