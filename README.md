# slot-workflow

Portable Git worktree slots for local review-first workflows.

Turkish guide: [tr.md](./tr.md)

## What it solves

When multiple AI agents or parallel workers write into the same checkout, local state becomes noisy and integration gets hard to control.

`slot-workflow` gives you a stricter model:

- `primary checkout`: the main review and test area
- `slot`: an isolated detached worktree for one task or one agent

You integrate changes back into the primary checkout as regular uncommitted `Changes`, then review, test and commit only from the primary checkout.

## Core commands

Single-repo commands:

- `slot create <slot> [base-ref]`
- `slot promote <slot>`
- `slot sync <slot>`
- `slot drop <slot>`
- `slot vscode-sync`

Multi-repo commands:

- `slot promote-pair <slot> <repo-a> <repo-b> [more-repos...]`
- `slot sync-pair <slot> <repo-a> <repo-b> [more-repos...]`
- `slot sync-all <repo-a> <repo-b> [more-repos...]`

The multi-repo commands are useful when you keep sibling repositories such as `client` and `server` under the same parent folder.

## Safety model

- `promote` fails if the primary checkout is dirty.
- `promote-pair` fails if any target primary checkout is dirty.
- `sync` fails if the slot itself is dirty, so local work is not lost.
- `sync-pair` and `sync-all` fail if any target slot is dirty.
- `sync` and the group sync commands warn if the primary checkout is dirty and then sync against `HEAD` only.
- `promote` blocks risky paths such as `.env`, `node_modules`, `dist`, `coverage`, `*.log`, `*.patch`.
- `promote` uses a temporary index, so failed preflight checks do not mutate slot staging state.

## Directory model

If your repository is:

```text
/c/Users/<you>/projects/api
```

slots are created under:

```text
/c/Users/<you>/projects/worktrees/api/<slot>
```

For multi-repo use, sibling repositories are assumed to live under the same parent directory:

```text
/c/Users/<you>/projects/client
/c/Users/<you>/projects/server
/c/Users/<you>/projects/worktrees/client/w-1
/c/Users/<you>/projects/worktrees/server/w-1
```

You can override defaults with environment variables.

## Requirements

Required:

- Git
- Bash or Git Bash
- a Git repository as the target workspace

Optional:

- Node.js for `slot vscode-sync` and `SLOT_VSCODE_AUTO_SYNC=1`

## Quick start

Run commands inside the target repository:

```bash
bash /path/to/slot-workflow/bin/slot create w-1
bash /path/to/slot-workflow/bin/slot promote w-1
bash /path/to/slot-workflow/bin/slot sync w-1
bash /path/to/slot-workflow/bin/slot drop w-1
```

If you want a shorter command, add this to `~/.bashrc`:

```bash
slot() {
  bash "/path/to/slot-workflow/bin/slot" "$@"
}
```

Then reload:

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

1. Keep the primary checkout clean.
2. Create one slot per task or per agent.
3. Let the worker edit only inside that slot.
4. Promote the slot back into the primary checkout.
5. Review and test in the primary checkout.
6. Commit only from the primary checkout.
7. Sync or drop the slot before reuse.

## Multi-repo workflow

Example repo set:

```text
client
server
```

Promote the same slot into both repositories:

```bash
slot promote-pair w-1 client server
```

Sync the same slot across both repositories:

```bash
slot sync-pair w-1 client server
```

Sync every detected slot across both repositories:

```bash
slot sync-all client server
```

These commands assume sibling repository roots under a shared parent folder. If needed, set `SLOT_GROUP_ROOT`.

## VS Code integration

Ready-made examples are included:

- [examples/vscode/tasks.json](./examples/vscode/tasks.json)
- [examples/vscode/settings.json](./examples/vscode/settings.json)

### Tasks

Copy [examples/vscode/tasks.json](./examples/vscode/tasks.json) into your target repo at `.vscode/tasks.json`.

Replace `__SLOT_BIN__` with the actual path to the toolkit entrypoint, for example:

```text
/c/Users/<you>/software-tools/slot-workflow/bin/slot
```

The example includes:

- `Slot: Repo`
- `Slot: Repo Pair`
- `Slot: Sync All`
- `Slot: VS Code Sync`

The single-repo task also enables:

```text
SLOT_VSCODE_AUTO_SYNC=1
```

so `create` and `drop` can refresh `git.scanRepositories` automatically.

### Source Control visibility

If you want:

- Explorer to show only the primary repo
- Source Control to show the primary repo plus slot repositories

copy [examples/vscode/settings.json](./examples/vscode/settings.json) into `.vscode/settings.json` and replace `__REPO_NAME__`.

Important settings:

- `git.scanRepositories`
- `git.detectWorktrees`
- `scm.alwaysShowRepositories`
- `scm.repositories.selectionMode = "multiple"`
- `scm.repositories.explorer = false`

You can also generate the scan list from the current repo by running:

```bash
slot vscode-sync
```

or automatically after `create` and `drop` by setting:

```bash
SLOT_VSCODE_AUTO_SYNC=1
```

## Environment variables

- `SLOT_REPO_ROOT`
  - override the target repository for single-repo commands

- `SLOT_WORKTREE_HOME`
  - override the parent folder that stores worktrees

- `SLOT_GROUP_ROOT`
  - override the parent folder that contains sibling repositories for multi-repo commands

- `SLOT_VSCODE_AUTO_SYNC`
  - when set to `1`, `true` or `yes`, `create` and `drop` update `.vscode/settings.json`

## Examples

Create from the current `HEAD`:

```bash
slot create w-1
```

Create from a specific ref:

```bash
slot create w-2 main
```

Promote changes into the primary checkout:

```bash
slot promote w-1
```

Sync a clean slot to the primary checkout `HEAD`:

```bash
slot sync w-1
```

Update `.vscode/settings.json` scan paths:

```bash
slot vscode-sync
```

Promote one slot across sibling repos:

```bash
slot promote-pair w-1 client server
```

Sync one slot across sibling repos:

```bash
slot sync-pair w-1 client server
```

Sync all slots across sibling repos:

```bash
slot sync-all client server
```

## Tests

Smoke tests are included:

- [tests/smoke.sh](./tests/smoke.sh)
- `tests/multirepo-smoke.sh`

Run them with:

```bash
bash tests/smoke.sh
bash tests/multirepo-smoke.sh
```

## Notes

- The toolkit stays isolated from your app code.
- It does not require CI integration.
- It can be used as a minimal single-repo tool or extended into a multi-repo workflow.
