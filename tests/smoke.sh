#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SLOT_BIN="$ROOT_DIR/bin/slot"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/slot-smoke-XXXXXX")"
REPO_DIR="$TEST_ROOT/repo"
SLOT_DIR="$TEST_ROOT/worktrees/repo/w-1"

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

mkdir -p "$REPO_DIR"
git -C "$REPO_DIR" init -q
git -C "$REPO_DIR" config user.name "slot-smoke"
git -C "$REPO_DIR" config user.email "slot-smoke@example.com"

printf "hello\n" > "$REPO_DIR/app.txt"
git -C "$REPO_DIR" add app.txt
git -C "$REPO_DIR" commit -q -m "init"

(
  cd "$REPO_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" create w-1 >/dev/null
)

[[ -d "$SLOT_DIR" ]] || { echo "slot create failed" >&2; exit 1; }

printf "worker change\n" >> "$SLOT_DIR/app.txt"
printf "new file\n" > "$SLOT_DIR/new.txt"

(
  cd "$REPO_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" promote w-1 >/dev/null
)

status_after_promote="$(git -C "$REPO_DIR" status --short)"
assert_contains "$status_after_promote" "M app.txt"
assert_contains "$status_after_promote" "?? new.txt"

git -C "$REPO_DIR" restore --staged --worktree app.txt >/dev/null 2>&1 || true
rm -f "$REPO_DIR/new.txt"

printf "dirty slot\n" > "$SLOT_DIR/temp.txt"
set +e
dirty_slot_output="$(
  cd "$REPO_DIR" &&
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" sync w-1 2>&1
)"
dirty_slot_code=$?
set -e
[[ $dirty_slot_code -ne 0 ]] || { echo "dirty slot guard failed" >&2; exit 1; }
assert_contains "$dirty_slot_output" "Slot has local changes"
rm -f "$SLOT_DIR/temp.txt"

printf "dirty primary\n" > "$REPO_DIR/dirty.txt"
sync_output="$(
  cd "$REPO_DIR" &&
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" sync w-1 2>&1
)"
assert_contains "$sync_output" "Sync will use HEAD only"
[[ ! -e "$SLOT_DIR/temp.txt" ]] || { echo "slot sync should clean slot" >&2; exit 1; }
[[ -e "$REPO_DIR/dirty.txt" ]] || { echo "primary changes should remain" >&2; exit 1; }
rm -f "$REPO_DIR/dirty.txt"

printf "bad\n" > "$SLOT_DIR/bad.patch"
set +e
forbidden_output="$(
  cd "$REPO_DIR" &&
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" promote w-1 2>&1
)"
forbidden_code=$?
set -e
[[ $forbidden_code -ne 0 ]] || { echo "forbidden path guard failed" >&2; exit 1; }
assert_contains "$forbidden_output" "Forbidden paths found"
rm -f "$SLOT_DIR/bad.patch"

(
  cd "$REPO_DIR"
  SLOT_WORKTREE_HOME="$TEST_ROOT/worktrees" bash "$SLOT_BIN" drop w-1 >/dev/null
)

[[ ! -d "$SLOT_DIR" ]] || { echo "slot drop failed" >&2; exit 1; }

echo "slot-workflow smoke test passed"
