# slot-workflow

Portable Git worktree slots for local review-first workflows.

This toolkit is designed for a common setup where:

- your primary checkout stays clean and reviewable
- AI agents or parallel workers edit code in isolated worktree slots
- changes are promoted back into the primary checkout as regular uncommitted `Changes`
- you review, test and commit only from the primary checkout

## What problem it solves

When multiple agents write into the same working tree, files collide, local state gets noisy and it becomes hard to see what should actually ship.

`slot-workflow` gives you a simple model:

- `primary checkout`: your main review and test area
- `slot`: an isolated detached worktree for one agent or one task

This keeps the integration step explicit without forcing worker commits into your main history.

## Core behavior

- `slot create <name>` creates a detached worktree from the current primary checkout `HEAD`
- `slot promote <name>` stages everything in the slot, applies it to the primary checkout as normal `Changes`, then cleans the slot
- `slot sync <name>` resets the slot to the current primary checkout `HEAD`
- `slot drop <name>` force-removes the slot

Safety guards:

- `promote` fails if the primary checkout is dirty
- `sync` fails if the primary checkout is dirty
- `promote` blocks obviously risky paths such as `.env`, `node_modules`, `dist`, `coverage`, `*.log`, `*.patch`

## Directory model

By default, if your repo is:

```text
/c/Users/<you>/projects/api
```

slots are created under:

```text
/c/Users/<you>/projects/worktrees/api/<slot>
```

You can override this with:

- `SLOT_REPO_ROOT`
- `SLOT_WORKTREE_HOME`

## Requirements

- Git
- Bash or Git Bash
- a Git repository as the target workspace

## Quick start

Run commands inside the target repository:

```bash
bash /path/to/slot-workflow/bin/slot create w-1
bash /path/to/slot-workflow/bin/slot promote w-1
bash /path/to/slot-workflow/bin/slot sync w-1
bash /path/to/slot-workflow/bin/slot drop w-1
```

If you want a shorter command, add a shell function to your `~/.bashrc`:

```bash
slot() {
  bash "/path/to/slot-workflow/bin/slot" "$@"
}
```

Then reload your shell:

```bash
source ~/.bashrc
```

After that:

```bash
slot create w-1
slot promote w-1
slot sync w-1
slot drop w-1
```

## Recommended workflow

1. Keep your primary checkout clean.
2. Create one slot per task or agent.
3. Let the worker edit only inside that slot.
4. Promote the slot into the primary checkout.
5. Review and test in the primary checkout.
6. Commit only from the primary checkout.
7. Sync or drop the slot before reuse.

## VS Code integration

A generic VS Code task example is included here:

- [examples/vscode/tasks.json](./examples/vscode/tasks.json)

Usage:

1. Copy it into your target repo at `.vscode/tasks.json`
2. Replace `__SLOT_BIN__` with the actual Git Bash path to the toolkit entrypoint

Example replacement:

```text
/c/Users/<you>/software-tools/slot-workflow/bin/slot
```

Then in VS Code:

- run `Tasks: Run Task`
- choose `Slot`
- choose the action
- enter the slot name

The example task intentionally does not hardcode your personal paths.

## Example commands

Create from the current `HEAD`:

```bash
slot create w-1
```

Create from a specific ref:

```bash
slot create w-2 main
```

Promote slot changes into the primary checkout:

```bash
slot promote w-1
```

Reset a slot to the current primary checkout:

```bash
slot sync w-1
```

Remove a slot:

```bash
slot drop w-1
```

## Optional environment variables

Use a different target repository:

```bash
SLOT_REPO_ROOT=/c/projects/api slot create w-1
```

Use a different slot storage root:

```bash
SLOT_WORKTREE_HOME=/c/worktrees slot create w-1
```

## Smoke test

A self-contained smoke test is included:

- [tests/smoke.sh](./tests/smoke.sh)

Run it with:

```bash
bash tests/smoke.sh
```

It creates a temporary repo, validates `create/promote/sync/drop`, checks dirty-primary guards and checks forbidden-path guards.

## Notes

- This toolkit does not change your repository structure by itself.
- It acts only on the repository where you run it, unless you explicitly set `SLOT_REPO_ROOT`.
- It is designed to stay isolated from your existing app code and CI setup.
