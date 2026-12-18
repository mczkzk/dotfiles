# Claude Code User Configuration

Global configuration for Claude Code (`~/.claude/`), managed via chezmoi.

## Structure

```
dot_claude/
├── CLAUDE.md              # Global instructions (loaded every session)
├── README.md              # This file
├── .jira.env              # JIRA API credentials (age-encrypted in chezmoi, deployed as 0600)
├── reader-profile.md      # My level per field, referenced from CLAUDE.md (age-encrypted in chezmoi)
├── settings.json          # Permission and tool settings (see "settings.json ownership" below)
├── statusline-command.sh  # Status line renderer
├── skills/mczkzk/         # Personal plugin holding my skills and agents (see "Personal plugin" below)
├── rules/                 # Path-scoped rules (loaded when matching files)
└── scripts/               # Hook and helper scripts
```

| File | Description |
|------|-------------|
| `rules/ts-guidelines.md` | TypeScript coding guidelines (`*.ts`, `*.tsx`) |
| `rules/ui-ux.md` | What to check by eye before reporting a visible UI change (`*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.astro`, `*.html`, `*.css`, `*.scss`). Points to `/ux-check` |
| `scripts/deny-check.sh` | Pre-tool use hook for command validation |
| `scripts/chezmoi-guard.sh` | Pre-tool use hook: blocks Write/Edit to chezmoi-managed paths, suggests source path |
| `scripts/md-to-html.sh` | Turns a Markdown draft into an HTML page with a copy button per post (used by `/paste-ready-draft`) |

### settings.json ownership

Claude Code writes to `settings.json` itself (`/model`, `/config`, and per-model values it adds on its own), so chezmoi does not own the whole file. `modify_settings.json` reads the current file, overwrites only the keys listed in `.chezmoitemplates/claude-settings.json` at the repository root, and keeps every other key.

- Shared on every machine (edit the template): permissions, hooks, plugins, status line, effort level, and the other keys in the template
- Per machine (change from inside Claude Code): `model`, `modelSettings`, and any key Claude Code adds later
- Changing a shared key from inside Claude Code (for example installing a plugin with `/plugin`) makes `cpush` and `cupdate` show the changed property with both values and leave `settings.json` as is, while the rest still syncs. The notice repeats until you decide. Copy the new value into the template to keep it, or run `chezmoi apply ~/.claude/settings.json` to discard it. `chezmoi re-add` does nothing for this file
- Changes Claude Code makes to its own keys do not stop `cpush`. It applies the file, which keeps them, and lists the keys that changed ("this machine only, changed in ...") so a setting picked in a Claude Code dialog is noticed. To share one, add it to the template. The last seen values are kept in `~/.local/state/cpush/` to tell what changed
- Removing a key from the template does not remove it from machines that already have it. Add it to the removal list in `modify_settings.json` (as done for `pluginConfigs`)

To let a setting differ between PCs:
- A whole top-level key: remove it from the template. Each PC keeps its current value and changes it from inside Claude Code from then on
- Part of a shared key (for example one plugin in `enabledPlugins`): add a flag under `[data]` in `~/.config/chezmoi/chezmoi.toml` and branch on it in the template, as done for pstack and ponytail with `claude_extra_plugins`

## Personal plugin

My skills and agents live in one plugin, `mczkzk`, at `skills/mczkzk/` (`.claude-plugin/plugin.json`, `skills/`, `agents/`). Claude Code loads a plugin folder under `~/.claude/skills/` in place, so `chezmoi apply` is all a machine needs (no marketplace, no `settings.json` entry). Run `/reload-plugins` or start a new session after editing.

Why a plugin: a personal skill with the same name as a built-in command or bundled skill silently replaces it, and a name Claude Code later reserves stops loading. Plugin names are namespaced, so `/mczkzk:dig` always works, and the bare `/dig` still works while nothing else uses that name.

- Skills: type the bare name (`/dig`). Inside a skill, refer to another skill as `/mczkzk:<name>`, because Claude only sees the namespaced name
- Agents: always `mczkzk:<name>` (the bare name is not found)
- Plugin agents ignore the `hooks`, `mcpServers` and `permissionMode` frontmatter fields
- chezmoi does not delete files whose source was removed: after moving or deleting a skill or agent, list its old path in `.chezmoiremove` at the repository root, run `cupdate` on every machine, then delete `.chezmoiremove` (left in place, it would also delete anything later created at those paths)

## Skills

| Skill | Invoke | Usage |
|-------|--------|-------|
| `/commit` | manual | One-shot. Commits and done |
| `/mczkzk:feature-dev` | manual | Fetches JIRA/GitHub context, creates plan.md/SPEC.md, launches `/feature-dev:feature-dev` |
| `/mczkzk:simplify` | manual | Convention check + test → `/simplify` with context |
| `/create-pr` | manual | One-shot. Opens a PR with auto-filled template. A repo can ship its own PR skill that supersedes this |
| `/mczkzk:code-review` | manual | Review of a PR, a branch, uncommitted changes (`--local`) or existing code under a path: reads the change itself, launches only the specialist agents (out of 12) the change gives something to check, plus a Codex reviewer + confidence scoring + JIRA/Slack/plan.md context |
| `/pr-review-respond` | manual | Interactive. Refine reply text |
| `/scrum-poker` | manual | One-shot. Returns estimate only |
| `/jira-fetch` | manual | One-shot. Fetches JIRA ticket to `.claude/tasks/` |
| `/e2e-verify` | manual | Interactive. Verify UI with Playwright, take screenshots. Without a test plan, builds a representative happy path from the diff (or the README and routes) and shows it before running. Starts a local app itself when its URL does not answer (config `start`, the repo's run skill, or `/run`'s patterns) and stops it afterwards. `video` also records the failing step via `/e2e-record` |
| `/ux-check` | manual/auto | After a visible UI change, before reporting it: screenshots of the whole screen with lifelike content, per state and width, shown to `mczkzk:ux-reviewer`, which is not told why it was built that way. Fix what would mislead, report what pictures cannot show |
| `/e2e-record` | manual/auto | One-shot. Record a UI flow with Playwright as an mp4 (needs ffmpeg). Standalone, or called by `/e2e-verify video` |
| `/video-debug` | manual | Extract frames from screen recording for visual debugging |
| `/visual-explainer` | manual/auto | Interactive. Explain a mechanism, cause, or open question as one HTML report built from real screenshots, diagrams, video, and measured numbers (published as a private Artifact, optional PDF via headless Chrome). For study topics such as math, the page is built around interactive diagrams |
| `/catchup` | manual/auto | One-shot. Rebuilds context on the current branch's task from `.claude/tasks/`, git, and the PR, then reports progress and the next step |
| `/spike-branch` | manual | Interactive. Spike implementation on throwaway branch, document findings, split into subtasks |
| `/paste-ready-draft` | manual/auto | Turns a Markdown draft for Slack, JIRA or GitHub into an HTML page with two copy buttons per post (formatted text, or the Markdown itself), so pasted text keeps its formatting. Never posts |
| `/dig` | manual/auto | Before answering a factual question, check everything that can be checked without changing anything (written rules, actual practice counted in full, counter-examples). For root causes, test several hypotheses against each other. Never answer while a checkable item is left unchecked |
| `/cc-reference` | manual/auto | Check docs before writing config |
| `/new-repo` | manual | Interactive. Discuss repo name, create GitHub repo (local-first or GitHub-first) |
| `/deps-upgrade` | manual/auto | Upgrade the runtime and dependencies of a repo, any ecosystem or several at once (JS/TS, Python, Go, Rust, Ruby, Terraform, Docker base images, GitHub Actions; per-ecosystem commands in `references/ecosystems.md`). If Renovate or Dependabot pull requests are waiting, sorts them first (merge, run then merge, upgrade by hand, or close with a reason), merging or closing only after the user approves the table. Then: runtime first, then in-range updates, then each major on its own, a check and a commit after every step. Checks the vendors' recent security incidents first and does not upgrade during one (also when asked which version of a tool to install). Skips releases younger than 7 days and majors the rest does not support yet (with the reason). Adds the package manager's release-age setting (pnpm `minimumReleaseAge`) when the repo lacks it. Then runs the real thing unless only lint/test tools changed: the repo's E2E tests, else `/e2e-verify` for a web app, else `/run` (Terraform: `plan`, never `apply`). Ends with a PR. Recommends Renovate or Dependabot when the repo has none, and sets it up once the user agrees (`references/auto-updates.md`: which one, what to auto-merge, pitfalls; syntax from the current docs) |
| `/icon` | manual/auto | Interactive. Make an app or project icon (the current repository's unless told otherwise): collect the real icons of the same kind of app and read their tone, mix in what is particular to this one, show 5 candidates in different directions at real sizes beside the real icons, then turn the chosen one into every file the project needs. Text becomes outlines of an open-licensed font |
| `/chezmoi-edit` | manual/auto | Auto-resolves chezmoi source path when editing managed files under ~/ |

## Development Workflow

### My PR flow

0. **Spike** (if needed) — `/spike-branch` when the task is too complex to split upfront
1. **Implement** —
   - Small: Direct instructions or `/feature-dev:feature-dev`
   - Medium: `/mczkzk:feature-dev [ticket or feature]`
   - Large: `/batch [instruction]` (repetitive; e.g. migrate all files from X to Y)
   - Stuck: `/codex:rescue [what to investigate or fix]` (delegate investigation/fix to Codex)
2. **Simplify** —
   - Small: `/simplify`
   - Medium/Large: `/mczkzk:simplify [target]` (convention check + test + simplify)
3. **E2E** — `/ux-check` after a visible UI change (does it read right to the person using it), `/e2e-verify` to verify UI changes with Playwright (optional). Add `video` for a reproduction video, or `/e2e-record` to record a flow on its own
4. **PR** — `/create-pr` to open a PR with auto-filled template
5. **Review** — fix if needed
   - Default: `/mczkzk:code-review` (with agents + JIRA/Slack/plan.md)
   - Worried: `/codex:review` or `/codex:adversarial-review` (cross-model; latter challenges design choices)
   - Security: `/security-review` (branch diff, light) or `/claude-security` (whole repo or diff, multi-agent verified, can suggest patches; slow and token-heavy)
6. **Respond** — `/pr-review-respond` when reviewer leaves comments (especially useful for English replies); fix if needed
7. **Archive** — Move completed tasks to `.claude/tasks/archive/`

`/commit` after each meaningful change. Push is always manual. `/catchup` to resume a task at any step (new session or after a context reset).

### Reviewing others' PRs
Run **Step 3** (E2E, optional) then **Step 5** (Review) from My PR flow.

## Agents (subagents)

Defined in `skills/mczkzk/agents/`, invoked by skills via the Agent tool as `mczkzk:<name>`.

| Agent | Model | Used by | Role |
|-------|-------|---------|------|
| `mczkzk:test-runner` | haiku | simplify | Run tests in isolated context |
| `mczkzk:reuse-finder` | sonnet | code-review | Find existing code to reuse |
| `mczkzk:security-reviewer` | sonnet | code-review | OWASP-focused security review |
| `mczkzk:convention-checker` | sonnet | code-review, simplify | Project convention compliance |
| `mczkzk:complexity-analyzer` | sonnet | scrum-poker | Code complexity metrics |
| `mczkzk:web-researcher` | sonnet | — | Web search for docs and solutions |
| `mczkzk:code-tracer` | opus | code-review | Code path and dependency tracing |
| `mczkzk:git-historian` | sonnet | code-review | Git blame, log, and change pattern analysis |
| `mczkzk:past-pr-reviewer` | sonnet | code-review | Past PR comment re-applicability check |
| `mczkzk:code-comment-checker` | sonnet | code-review | Code comment compliance verification |
| `mczkzk:claim-verifier` | sonnet | code-review | Verify strong claims in comments match code behavior |
| `mczkzk:performance-checker` | sonnet | code-review | Detect performance regressions on hot paths |
| `mczkzk:symmetry-checker` | sonnet | code-review | Find asymmetric validation / control-flow gaps |
| `mczkzk:output-validity-checker` | opus | code-review | Adversarially test whether normal input can yield no valid result |
| `mczkzk:ux-reviewer` | opus | ux-check | Read screenshots as a first-time user, without the design intent, and report what would be misread |

## Plugins / MCP

### Required by skills
- Slack MCP — Used by `/mczkzk:code-review` for discussion context (MCP registry)
- Atlassian MCP — Used by `/mczkzk:code-review` for JIRA context (MCP registry). `/jira-fetch` (and `/mczkzk:feature-dev` through it) calls the JIRA REST API directly with `.jira.env` instead

### [Bundled skills](https://code.claude.com/docs/en/skills#bundled-skills) (included with Claude Code)
- simplify — Code quality pass with 3 parallel agents (reuse, quality, efficiency). Called by `/mczkzk:simplify`
- batch — Codebase-wide parallel changes. Decomposes into 5-30 units, each in isolated git worktree. **Each unit auto-creates a PR**
- security-review — Security review of the current branch's pending changes

### Plugins (claude-plugins-official)
- [feature-dev](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/feature-dev) — Guided feature development with codebase exploration and architecture design
- [skill-creator](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/skill-creator) — Create, modify, and eval custom skills
- [context7](https://github.com/upstash/context7) — Library docs lookup (MCP server by Upstash, installed as a plugin)
- rust-analyzer-lsp, swift-lsp — Language server integration for Rust and Swift
- [claude-security](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/claude-security) — Codebase or diff vulnerability scan with a 3-agent verification panel, plus optional verified patch files. Not in `enabledPlugins`, so enable `claude-security@claude-plugins-official` on a machine where `/claude-security` is missing
  - Writes its report to `CLAUDE-SECURITY-<timestamp>/` at the repo root (excluded in this repo via `.chezmoiignore`)
  - "Suggest patches" runs a verification round per finding and takes a while. To just see fix ideas, ask for them directly instead

### Plugins (third-party)
- [codex-plugin-cc](https://github.com/openai/codex-plugin-cc) — Delegate investigation or fixes to Codex CLI as a rescue subagent (`/codex:rescue`, `/codex:setup`), or ask it for a cross-model review (`/codex:review`, `/codex:adversarial-review`)

pstack and ponytail are per machine: they are left out of `settings.json` where `claude_extra_plugins = false` is set under `[data]` in `~/.config/chezmoi/chezmoi.toml` (asked once by `chezmoi init`, on by default).

- [pstack](https://github.com/cursor/plugins) — Rigorous engineering workflows by Lauren Tan (poteto). `/pstack:poteto-mode` picks a playbook for the task and runs the other skills as needed. `/pstack:setup-pstack` chooses the model per role
- [ponytail](https://github.com/DietrichGebert/ponytail) — "Lazy senior dev" mode: smallest change that fully solves the task. Active in every session through a SessionStart hook (`/ponytail`, `/ponytail-review`, `/ponytail-audit`)

### MCP servers
- [playwright](https://github.com/microsoft/playwright-mcp) — Browser automation and testing (by Microsoft)
- [chrome-devtools-mcp](https://github.com/ChromeDevTools/chrome-devtools-mcp) — Chrome DevTools debugging (by Google Chrome team)

## References

- [Best Practices](https://code.claude.com/docs/en/best-practices) — Tips and patterns for effective use
- [CLAUDE.md (Memory)](https://code.claude.com/docs/en/memory) — Persistent context configuration
- [Skills](https://code.claude.com/docs/en/skills) — Create and manage custom skills
- [Sub-agents](https://code.claude.com/docs/en/sub-agents) — Delegate tasks to specialized agents
- [Hooks](https://code.claude.com/docs/en/hooks-guide) — Automate workflows around tool events
- [MCP](https://code.claude.com/docs/en/mcp) — Connect external tools and services
- [Permissions](https://code.claude.com/docs/en/permissions) — Configure tool access and allowlists
