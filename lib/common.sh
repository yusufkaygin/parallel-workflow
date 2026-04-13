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

slot_require_clean_slot() {
  local slot="$1"
  local dir
  local status

  dir="$(slot_dir "$slot")"
  status="$(git -C "$dir" status --short)"

  [[ -z "$status" ]] || slot_die "Slot has local changes. Promote, commit, stash, or clean it before sync.
$status"
}

slot_warn_dirty_primary_head_only() {
  local root
  local status

  root="$(slot_repo_root)"
  status="$(git -C "$root" status --short)"

  if [[ -n "$status" ]]; then
    printf "Warning: primary checkout is dirty. Sync will use HEAD only; Changes and Staged Changes are not included.\n%s\n" "$status" >&2
  fi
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

slot_require_node() {
  command -v node >/dev/null 2>&1 || slot_die "Node.js is required for VS Code settings sync."
}

slot_vscode_settings_path() {
  printf '%s/.vscode/settings.json\n' "$(slot_repo_root)"
}

slot_sync_vscode_scan_repositories() {
  slot_require_node

  local root
  local repo
  local settings_path
  local worktree_home
  local -a slots=()

  root="$(slot_repo_root)"
  repo="$(slot_repo_name)"
  settings_path="$(slot_vscode_settings_path)"
  worktree_home="$(slot_worktree_home)"

  mkdir -p "$(dirname "$settings_path")"

  if [[ -d "$worktree_home" ]]; then
    while IFS= read -r slot_name; do
      [[ -n "$slot_name" ]] && slots+=("$slot_name")
    done < <(find "$worktree_home" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | sort)
  fi

  node - "$settings_path" "$repo" "${slots[@]}" <<'EOF'
const fs = require('fs');

const [, , settingsPath, repo, ...slots] = process.argv;
let settings = {};

if (fs.existsSync(settingsPath)) {
  settings = JSON.parse(fs.readFileSync(settingsPath, 'utf8'));
}

settings['git.scanRepositories'] = slots.map((slot) => `../worktrees/${repo}/${slot}`);
settings['git.detectWorktrees'] = true;
settings['git.detectWorktreesLimit'] = Math.max(Number(settings['git.detectWorktreesLimit'] || 0), 20);
settings['scm.alwaysShowRepositories'] = true;
settings['scm.repositories.selectionMode'] = 'multiple';
settings['scm.repositories.explorer'] = false;
settings['scm.repositories.visible'] = Math.max(Number(settings['scm.repositories.visible'] || 0), 20);

fs.writeFileSync(settingsPath, `${JSON.stringify(settings, null, 2)}\n`);
EOF
}

slot_should_auto_sync_vscode() {
  case "${SLOT_VSCODE_AUTO_SYNC:-0}" in
    1|true|TRUE|yes|YES)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

slot_group_root() {
  if [[ -n "${SLOT_GROUP_ROOT:-}" ]]; then
    printf '%s\n' "$SLOT_GROUP_ROOT"
    return
  fi

  printf '%s\n' "$(dirname "$(slot_repo_root)")"
}

slot_group_repo_root() {
  local repo="$1"
  local repo_root

  repo_root="$(slot_group_root)/$repo"
  git -C "$repo_root" rev-parse --show-toplevel >/dev/null 2>&1 \
    || slot_die "Group repo not found: $repo_root"
  printf '%s\n' "$repo_root"
}

slot_group_worktree_home() {
  local repo="$1"

  if [[ -n "${SLOT_WORKTREE_HOME:-}" ]]; then
    printf '%s/%s\n' "$SLOT_WORKTREE_HOME" "$repo"
    return
  fi

  printf '%s/worktrees/%s\n' "$(slot_group_root)" "$repo"
}

slot_group_slot_dir() {
  local repo="$1"
  local slot="$2"

  printf '%s/%s\n' "$(slot_group_worktree_home "$repo")" "$slot"
}

slot_require_group_slot() {
  local repo="$1"
  local slot="$2"
  local dir

  dir="$(slot_group_slot_dir "$repo" "$slot")"
  [[ -d "$dir" ]] || slot_die "Group slot not found: $dir"
}

slot_require_clean_group_primary() {
  local repo="$1"
  local root
  local status

  root="$(slot_group_repo_root "$repo")"
  status="$(git -C "$root" status --short)"
  [[ -z "$status" ]] || slot_die "'$repo' primary checkout is dirty. Clean it first.
$status"
}

slot_warn_dirty_group_primary_head_only() {
  local repo="$1"
  local root
  local status

  root="$(slot_group_repo_root "$repo")"
  status="$(git -C "$root" status --short)"

  if [[ -n "$status" ]]; then
    printf "Warning: '%s' primary checkout is dirty. Sync will use HEAD only; Changes and Staged Changes are not included.\n%s\n" "$repo" "$status" >&2
  fi
}

slot_require_clean_group_slot() {
  local repo="$1"
  local slot="$2"
  local dir
  local status

  dir="$(slot_group_slot_dir "$repo" "$slot")"
  status="$(git -C "$dir" status --short)"

  [[ -z "$status" ]] || slot_die "'$repo/$slot' slot has local changes. Promote, commit, stash, or clean it before sync.
$status"
}

slot_usage_header() {
  cat <<'EOF'
Usage:
EOF
}
