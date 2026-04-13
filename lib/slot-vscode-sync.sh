#!/usr/bin/env bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

if [[ $# -ne 0 ]]; then
  cat <<'EOF'
Usage:
  slot vscode-sync

Example:
  slot vscode-sync
EOF
  exit 1
fi

slot_sync_vscode_scan_repositories

printf "Synced VS Code scanRepositories for %s\n" "$(slot_repo_root)"
