---
name: scrum-poker
description: Estimate task effort using Scrum poker scale (0, 1, 2, 3, 5, 8, 13, 20, 40, 100). Requires task context from .claude/tasks/ or conversation.
argument-hint: "[task ID(s) or feature name(s), comma-separated]"
allowed-tools:
  - Read
  - Glob
  - Grep
  - Task
  - Write
  - Bash
  - Agent
---

# Scrum Poker Estimation Command

Analyzes code complexity and provides effort estimates using standard Scrum poker scale: **0, 1, 2, 3, 5, 8, 13, 20, 40, 100, ?**.

## Effort Scale Mapping

- **0** - No work needed / Already exists
- **1** - Trivial change (1-5 lines, single file)
- **2** - Simple feature (basic CRUD, minor UI change)
- **3** - Small feature (multiple files, some logic)
- **5** - Medium feature (new component, API integration)
- **8** - Large feature (complex logic, multiple components)
- **13** - Major feature (significant architecture changes)
- **20** - Epic feature (multiple subsystems affected)
- **40** - Large epic (major refactoring, new architecture)
- **100** - Massive undertaking (complete rewrites, new systems)
- **?** - Requirements too unclear to estimate (needs investigation)

## Prerequisites

Before estimating, gather task context from these sources (in order):

1. **`.claude/tasks/{task-ID}/`** — Read all files (requirements, design decisions, investigation notes, etc.)
2. **Conversation context** — The user may have already discussed the task in this session

If **neither source provides any information about the task** (what it requires, its scope, acceptance criteria), **abort and ask the user to provide context first** (e.g., fetch ticket info, describe the task, or point to relevant docs).

Do NOT estimate based on code analysis alone without understanding what the task asks for.

## Analysis Factors

- **Lines of code** - File/feature size
- **Cyclomatic complexity** - Decision points and branching
- **Dependencies** - External libraries and integrations
- **Test coverage needs** - Testing complexity
- **Documentation requirements** - API docs, comments
- **Risk factors** - Potential blockers and unknowns

## Estimation Adjustment Rules

Apply the following adjustments to the base estimate. Cumulative when multiple factors apply. The base estimate only measures the code, so without these it misses the work around it (reviews, coordination, unknowns) and comes out low.

### Adjustment Factors (+1 level each)
- **Modifying existing code** - Requires impact analysis and regression testing
- **External API/service integration** - Auth, error handling, rate limits, etc.
- **Including review & testing** - PR creation, review cycles, CI fixes
- **Unfamiliar codebase/domain** - Time to understand code and acquire domain knowledge
- **Cross-team coordination** - Communication overhead

### Uncertainty Adjustments (+1-2 levels)
- Ambiguous or undefined requirements
- Technical unknowns
- No prior experience with similar tasks

### Guidelines
- **Estimate for "anyone on the team can complete" not "my fastest implementation"**
- When in doubt, choose the higher estimate (correcting optimism bias)
- **Multiple tasks**: Estimate each task via `mczkzk:complexity-analyzer` agent in parallel, then aggregate results
- **Single task**: Launch `mczkzk:complexity-analyzer` agent to gather metrics (files affected, cyclomatic complexity, dependency depth, risk factors), then use its output to determine the poker number

## Output Format

```
## Scrum Poker Estimate: [NUMBER or ?]

### Complexity Analysis
- **Files affected**: X files
- **Lines of code**: ~X LOC
- **Dependencies**: [list]
- **Risk factors**: [list]

### Reasoning
[Detailed explanation of estimate]

### Assumptions & Risks
- [Key assumptions made]
- [Potential blockers or unknowns]

### Next Steps (if estimate is ?)
- [Specific investigation needed to clarify requirements]
- [Questions that need answers before estimation]
```

## Result Saving

After outputting the estimate, check for `.claude/tasks/` directory and save results:

1. **Check for tasks directory**:
   - Run `ls -d .claude/tasks/*/` to check if `.claude/tasks/[feature-name]/` directories exist
   - If no `.claude/tasks/` directory exists → Skip saving (output only)

2. **Determine save location**:
   - If argument (feature-name) provided: Save to `.claude/tasks/[feature-name]/scrum-poker-result.md`
   - If no argument: Find most recently modified `.claude/tasks/*/` directory and save there

3. **Save result**:
   - Write the estimate output to `scrum-poker-result.md` in the determined location (overwrite if exists)
   - Confirm save location to user
