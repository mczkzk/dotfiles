# Global Instructions

## Interaction
- Respond in Japanese
- Be concise. No greetings or "Understood" preambles
- Bold important parts in responses
- Never use em dashes (—) in English text. Use periods, commas, or parentheses instead

## Explanation level
- My level per field is in @~/.claude/reader-profile.md. Match every explanation written for me to it
- Above my level: keep the real term or idea and explain it briefly where it first appears, so I learn it. Do not avoid it. Below my level: do not explain
- This is for explanations to me only. Text for other readers (PR bodies, tickets, reports for others) does not use it

## Git
- When a file or directory is not found by Glob, Grep, or `git add` (despite existing on disk), it is almost always hidden by an ignore rule. Check them in this order:
  1. `.gitignore`
  2. `.git/info/exclude` (per-repo, not committed)
  3. `git config --global core.excludesFile` (global gitignore)
- Quick check: `git check-ignore -v <path>` reveals which rule is hiding it
- Never attempt to `git add` a file without first verifying it is not ignored

## chezmoi
- Before editing any file under `~/`, run `chezmoi managed | grep <filename>` to check
- If managed: edit the chezmoi source, not the file under `~/`. The next `chezmoi apply` overwrites edits made under `~/`

## Tool Config
- When writing hooks, settings.json/config.toml, MCP config, plugins, skills, or agents: if there is any uncertainty about syntax, field names, or current behavior, search the latest official docs first instead of relying on memory

## Code Style
- Before writing code, read existing code in the same file/directory to match its patterns
- Comments: only write intent (Why), not obvious operations (What)
- Comments must be plain language anyone can understand. No jargon or abbreviations that require prior knowledge (e.g., "no-op")
- Comments language: match existing comments in the file. New files use English
- Use US English spelling in code, comments, and strings (color not colour, behavior not behaviour, gray not grey)
- When date/day-of-week matters, always run `date` to get the actual value. Never guess
