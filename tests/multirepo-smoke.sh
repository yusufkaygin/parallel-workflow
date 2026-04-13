#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SLOT_BIN="$ROOT_DIR/bin/slot"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/slot-multirepo-smoke-XXXXXX")"
CLIENT_DIR="$TEST_ROOT/client"
SERVER_DIR="$TEST_ROOT/server"
CLIENT_SLOT_DIR="$TEST_ROOT/worktrees/client/w-1"
SERVER_SLOT_DIR="$TEST_ROOT/worktrees/server/w-1"

cleanup() {
  rm -rf "$TEST_ROOT"
}
trap cleanup EXIT

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || {
    printf "Expected to find '%s' in output:\n%s\n" "$needle" "$haystack" >&2
    exit 1
  }
}

create_repo() {
  local dir="$1"
  local file="$2"

  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" config user.name "slot-multirepo"
  git -C "$dir" config user.email "slot-multirepo@example.com"
  printf "hello\n" > "$dir/$file"
  git -C "$dir" add "$file"
  git -C "$dir" commit -q -m "init"
}

create_repo "$CLIENT_DIR" "client.txt"
create_repo "$SERVER_DIR" "server.txt"

(
  cd "$CLIENT_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" create w-1 >/dev/null
)

(
  cd "$SERVER_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" create w-1 >/dev/null
)

printf "client change\n" >> "$CLIENT_SLOT_DIR/client.txt"
printf "server change\n" >> "$SERVER_SLOT_DIR/server.txt"

(
  cd "$CLIENT_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" promote-pair w-1 client server >/dev/null
)

client_status="$(git -C "$CLIENT_DIR" status --short)"
server_status="$(git -C "$SERVER_DIR" status --short)"
assert_contains "$client_status" "M client.txt"
assert_contains "$server_status" "M server.txt"

git -C "$CLIENT_DIR" restore --staged --worktree client.txt >/dev/null 2>&1 || true
git -C "$SERVER_DIR" restore --staged --worktree server.txt >/dev/null 2>&1 || true

printf "dirty slot\n" > "$CLIENT_SLOT_DIR/leftover.txt"
set +e
sync_all_output="$(
  cd "$CLIENT_DIR" &&
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" sync-all client server 2>&1
)"
sync_all_code=$?
set -e
[[ $sync_all_code -ne 0 ]] || { echo "sync-all dirty slot guard failed" >&2; exit 1; }
assert_contains "$sync_all_output" "slot has local changes"
rm -f "$CLIENT_SLOT_DIR/leftover.txt"

printf "primary dirty\n" > "$CLIENT_DIR/local.txt"
pair_sync_output="$(
  cd "$CLIENT_DIR" &&
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" sync-pair w-1 client server 2>&1
)"
assert_contains "$pair_sync_output" "HEAD only"
[[ -e "$CLIENT_DIR/local.txt" ]] || { echo "primary dirty file should remain" >&2; exit 1; }
rm -f "$CLIENT_DIR/local.txt"

(
  cd "$CLIENT_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" SLOT_VSCODE_AUTO_SYNC=1 bash "$SLOT_BIN" vscode-sync >/dev/null
)

[[ -f "$CLIENT_DIR/.vscode/settings.json" ]] || { echo "vscode-sync failed" >&2; exit 1; }

(
  cd "$CLIENT_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" drop w-1 >/dev/null
)

(
  cd "$SERVER_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" drop w-1 >/dev/null
)

echo "slot-workflow multi-repo smoke test passed"
