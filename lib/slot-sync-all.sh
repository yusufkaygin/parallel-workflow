#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -lt 2 ]]; then
  cat <<'EOF'
Usage:
  slot sync-all <repo-a> <repo-b> [more-repos...]

Examples:
  slot sync-all client server
EOF
  exit 1
fi

repos=("$@")
sync_roots=()
sync_slots=()

for repo in "${repos[@]}"; do
  slot_group_repo_root "$repo" >/dev/null
  slot_warn_dirty_group_primary_head_only "$repo"
done

for repo in "${repos[@]}"; do
  worktree_home="$(slot_group_worktree_home "$repo")"

  if [[ ! -d "$worktree_home" ]]; then
    continue
  fi

  shopt -s nullglob
  slot_dirs=("$worktree_home"/*)
  shopt -u nullglob

  for dir in "${slot_dirs[@]}"; do
    [[ -d "$dir" ]] || continue

    if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      sync_roots+=("$repo")
      sync_slots+=("$(basename "$dir")")
    fi
  done
done

if (( ${#sync_roots[@]} == 0 )); then
  printf "No slots found for requested repos.\n"
  exit 0
fi

for index in "${!sync_roots[@]}"; do
  slot_require_clean_group_slot "${sync_roots[$index]}" "${sync_slots[$index]}"
done

for index in "${!sync_roots[@]}"; do
  repo="${sync_roots[$index]}"
  slot="${sync_slots[$index]}"
  root="$(slot_group_repo_root "$repo")"
  dir="$(slot_group_slot_dir "$repo" "$slot")"
  primary_head="$(git -C "$root" rev-parse HEAD)"

  git -C "$dir" reset --hard "$primary_head"
  git -C "$dir" clean -fd
done

printf "Synced %s slot(s) across repo set: %s\n" "${#sync_roots[@]}" "${repos[*]}"
