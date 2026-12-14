---
name: simplify
description: "Run convention check and tests, then launch /simplify with context. Use instead of /simplify directly for safer, convention-aware code cleanup."
argument-hint: "[target: what to simplify like 'src/auth/' or 'files changed since main'] (empty = auto-detect)"
allowed-tools:
  - Read
  - Glob
  - Grep
  - Bash(gh:*)
  - Bash(git:*)
  - Agent
  - AskUserQuestion
---

# Custom Simplify

Pre-flight checks before `/simplify`: convention check + test verification.

## Process

### 0. Resolve Target
- If `$ARGUMENTS` is provided, use it as the target
- If empty, auto-detect in order:
  1. **PR detection**: `gh pr view --json number -q .number` → changed files (`gh pr diff <number> --name-only`)
  2. **Main branch diff**: `git diff main...HEAD --name-only`
  3. **Ask user**

### 1. Pre-Flight (parallel)

Launch **2 agents in parallel**:

| Agent | Role |
|-------|------|
| `mczkzk:convention-checker` | Check target files against project conventions and neighboring file patterns |
| `mczkzk:test-runner` | Run tests to confirm green before changes |

**If `mczkzk:test-runner` returns FAIL**: Report failure and stop. Fix tests first.

**If `mczkzk:test-runner` returns PASS**: Proceed.

### 2. Launch /simplify

Invoke the bundled `/simplify` skill (Skill tool name `simplify`, not this skill, which is `mczkzk:simplify`) with the resolved target and mczkzk:convention-checker findings:

```
Simplify the following files: [resolved target files]

Convention issues to address:
[mczkzk:convention-checker findings, if any]

Scope rules:
- Before keeping any helper the diff adds or calls, grep for an existing function that does the same thing. If the diff calls a file-local copy while a shared one exists, switch to the shared one, even though the copy predates the diff.
- When the diff passes a key or label between modules (Set.has, map lookup), the producer and the matcher must use the same function.
```

### 3. Post-Check

After `/simplify` completes, run `mczkzk:test-runner` agent to verify no regressions.

- **PASS** → Done
- **FAIL** → Report which tests broke. Ask user whether to revert or fix.
