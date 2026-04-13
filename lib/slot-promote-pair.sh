#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -lt 3 ]]; then
  cat <<'EOF'
Usage:
  slot promote-pair <slot> <repo-a> <repo-b> [more-repos...]

Examples:
  slot promote-pair w-1 client server
EOF
  exit 1
fi

slot="$1"
shift
repos=("$@")
patch_repos=()
patch_files=()
cleanup_files=()

cleanup() {
  for cleanup_file in "${cleanup_files[@]}"; do
    [[ -n "$cleanup_file" ]] && rm -f "$cleanup_file"
  done
}
trap cleanup EXIT

for repo in "${repos[@]}"; do
  slot_group_repo_root "$repo" >/dev/null
  slot_require_group_slot "$repo" "$slot"
  slot_require_clean_group_primary "$repo"
  slot_require_no_forbidden_promote_paths "$(slot_group_slot_dir "$repo" "$slot")"
done

for repo in "${repos[@]}"; do
  root="$(slot_group_repo_root "$repo")"
  dir="$(slot_group_slot_dir "$repo" "$slot")"
  patch_file="$(mktemp "${TMPDIR:-/tmp}/slot-promote-pair-${repo}-XXXXXX.patch")"
  temp_index="$(mktemp "${TMPDIR:-/tmp}/slot-promote-pair-${repo}-XXXXXX.index")"
  rm -f "$temp_index"
  cleanup_files+=("$patch_file" "$temp_index")

  GIT_INDEX_FILE="$temp_index" git -C "$dir" read-tree HEAD
  GIT_INDEX_FILE="$temp_index" git -C "$dir" add -A

  if GIT_INDEX_FILE="$temp_index" git -C "$dir" diff --cached --quiet HEAD --; then
    printf "Nothing to promote from %s/%s\n" "$repo" "$slot"
    continue
  fi

  GIT_INDEX_FILE="$temp_index" git -C "$dir" diff --cached --binary > "$patch_file"
  git -C "$root" apply --check "$patch_file"

  patch_repos+=("$repo")
  patch_files+=("$patch_file")
done

if (( ${#patch_repos[@]} == 0 )); then
  printf "Nothing to promote from %s across requested repos.\n" "$slot"
  exit 0
fi

for index in "${!patch_repos[@]}"; do
  repo="${patch_repos[$index]}"
  patch_file="${patch_files[$index]}"
  root="$(slot_group_repo_root "$repo")"

  git -C "$root" apply "$patch_file"
done

for repo in "${patch_repos[@]}"; do
  dir="$(slot_group_slot_dir "$repo" "$slot")"
  git -C "$dir" reset --hard HEAD
  git -C "$dir" clean -fd
done

printf "Promoted %s for %s repo(s): %s\n" "$slot" "${#patch_repos[@]}" "${patch_repos[*]}"
