---
name: commit
description: Create a git commit with proper format following repository conventions
allowed-tools:
  - Bash(git:*)
---

Create a git commit following these steps:

1. Run `git status` to see all untracked files
2. Run `git diff` to see both staged and unstaged changes
3. Run `git log --oneline -5` to see recent commit messages for style reference
4. Analyze all changes and draft an appropriate commit message
5. Add relevant untracked files to staging area if needed
   - If `~/.config/git/public-review.sh --needed "$(git remote get-url origin)"` exits 0, the repository belongs to an owner outside the employer's organization (public or private). After staging, run `git diff --cached | ~/.config/git/public-review.sh`. If it exits non-zero, stop, show its findings, and do not commit
6. Create the commit with a simple, concise message
   - Keep commit messages short and focused
   - Use simple git commit -m "message" format (avoid HEREDOC)
   - Focus on the main purpose, avoid detailed bullet points
   - Follow repository's existing commit message style

**Stop and ask the user if you notice:**
- Changes to files completely unrelated to the current task/feature
- Modification of sensitive files (.env, credentials files)
- In a repository outside the employer's organization (see step 5): names or knowledge that belong to a specific employer or project (company, product, internal repository, ticket key, person, site). Read the diff for these yourself too, because you know the conversation and the review script does not
- Changes that contradict explicit user instructions (e.g., "don't touch UserServices" but it's modified)

Do not run `git restore`, `git reset`, or other commands that discard changes unless the user asks for it: uncommitted work they throw away cannot be recovered.
