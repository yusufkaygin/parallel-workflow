#!/usr/bin/env bash

set -euo pipefail

slot_die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

slot_repo_root() {
  local start="${SLOT_REPO_ROOT:-$PWD}"
  git -C "$start" rev-parse --show-toplevel 2>/dev/null \
    || slot_die "Run this command inside a Git repository or set SLOT_REPO_ROOT."
}

slot_repo_name() {
  basename "$(slot_repo_root)"
}

slot_primary_label() {
  local root
  root="$(slot_repo_root)"
  git -C "$root" rev-parse --abbrev-ref HEAD
}

slot_primary_head() {
  local root
  root="$(slot_repo_root)"
  git -C "$root" rev-parse HEAD
}

slot_worktree_home() {
  local root
  root="$(slot_repo_root)"

  if [[ -n "${SLOT_WORKTREE_HOME:-}" ]]; then
    printf '%s/%s\n' "$SLOT_WORKTREE_HOME" "$(slot_repo_name)"
    return
  fi

  printf '%s/worktrees/%s\n' "$(dirname "$root")" "$(slot_repo_name)"
}

slot_dir() {
  local slot="$1"
  printf '%s/%s\n' "$(slot_worktree_home)" "$slot"
}

slot_require_clean_primary() {
  local root
  local status
  root="$(slot_repo_root)"
  status="$(git -C "$root" status --short)"

  [[ -z "$status" ]] || slot_die "Primary checkout is dirty. Clean it first.
$status"
}

slot_require_exists() {
  local slot="$1"
  local dir
  dir="$(slot_dir "$slot")"
  [[ -d "$dir" ]] || slot_die "Slot not found: $dir"
}

slot_collect_changed_paths() {
  local dir="$1"

  {
    git -C "$dir" diff --name-only HEAD --relative
    git -C "$dir" ls-files --others --exclude-standard
  } | sort -u
}

slot_is_forbidden_promote_path() {
  local path="$1"

  case "$path" in
    .env|.env.*|*/.env|*/.env.*|node_modules/*|*/node_modules/*|dist/*|*/dist/*|coverage/*|*/coverage/*|*.log|*.patch)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

slot_require_no_forbidden_promote_paths() {
  local dir="$1"
  local -a forbidden_paths=()

  while IFS= read -r path; do
    [[ -n "$path" ]] || continue

    if slot_is_forbidden_promote_path "$path"; then
      forbidden_paths+=("$path")
    fi
  done < <(slot_collect_changed_paths "$dir")

  if (( ${#forbidden_paths[@]} > 0 )); then
    slot_die "Forbidden paths found in slot changes. Remove them before promote.
$(printf '%s\n' "${forbidden_paths[@]}")"
  fi
}
