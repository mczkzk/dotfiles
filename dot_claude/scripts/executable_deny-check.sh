#!/bin/bash

# Read JSON input and extract command and tool name
input=$(cat)
command=$(echo "$input" | jq -r '.tool_input.command' 2>/dev/null || echo "")
tool_name=$(echo "$input" | jq -r '.tool_name' 2>/dev/null || echo "")

# Only check Bash commands
if [ "$tool_name" != "Bash" ]; then
  exit 0
fi

# Deny recursive rm (rm -r, rm -rf, rm --recursive, etc.)
# Checks each subcommand split by ; && ||
check_recursive_rm() {
  local cmd="$1"
  cmd="${cmd#"${cmd%%[![:space:]]*}"}"
  # Match: rm followed by flags containing -r or --recursive
  if [[ "$cmd" =~ ^rm[[:space:]] ]] && [[ "$cmd" =~ (^|[[:space:]])(--recursive|-[a-zA-Z]*r[a-zA-Z]*) ]]; then
    echo "Error: Command denied: recursive rm is not allowed: '$cmd'" >&2
    exit 2
  fi
}

# Deny anything that skips or replaces the git hooks that scan for secrets before commit and push
check_git_hook_bypass() {
  local cmd="$1"
  # Only a person may wave the public-repository review through
  if [[ "$cmd" == *PUBLIC_REVIEW_SKIP* ]]; then
    echo "Error: Command denied: skipping the public review is not allowed: '$cmd'" >&2
    exit 2
  fi
  cmd="${cmd#"${cmd%%[![:space:]]*}"}"
  [[ "$cmd" =~ (^|[[:space:]])git[[:space:]] ]] || return 0
  if [[ "$cmd" =~ --no-verify ]] || [[ "$(echo "$cmd" | tr '[:upper:]' '[:lower:]')" == *core.hookspath* ]]; then
    echo "Error: Command denied: skipping git hooks is not allowed: '$cmd'" >&2
    exit 2
  fi
  # git commit -n is short for --no-verify (also inside combined flags like -an)
  if [[ "$cmd" =~ (^|[[:space:]])commit[[:space:]] ]] && [[ "$cmd" =~ [[:space:]]-[a-zA-Z]*n[a-zA-Z]*([[:space:]]|$) ]]; then
    echo "Error: Command denied: git commit -n skips git hooks: '$cmd'" >&2
    exit 2
  fi
}

# Check full command and each subcommand for recursive rm
check_recursive_rm "$command"
check_git_hook_bypass "$command"
temp_rm="${command//;/$'\n'}"
temp_rm="${temp_rm//&&/$'\n'}"
temp_rm="${temp_rm//\|\|/$'\n'}"
temp_rm="${temp_rm//|/$'\n'}"
IFS=$'\n'
for part in $temp_rm; do
  [ -z "$(echo "$part" | tr -d '[:space:]')" ] && continue
  check_recursive_rm "$part"
  check_git_hook_bypass "$part"
done
unset IFS

# Read deny patterns from settings.json
settings_file="$HOME/.claude/settings.json"

# Get all deny patterns for Bash commands.
# "git add -f:*" means "starts with git add -f", so turn the trailing ":*" into a glob "*"
deny_patterns=$(jq -r '.permissions.deny[] | select(startswith("Bash(")) | gsub("^Bash\\("; "") | gsub("\\)$"; "") | gsub(":\\*$"; "*")' "$settings_file" 2>/dev/null)

# Function to check if command matches deny pattern
matches_deny_pattern() {
  local cmd="$1"
  local pattern="$2"

  # Remove leading and trailing whitespace
  cmd="${cmd#"${cmd%%[![:space:]]*}"}" # Remove leading whitespace
  cmd="${cmd%"${cmd##*[![:space:]]}"}" # Remove trailing whitespace

  # Glob pattern matching (wildcard support)
  [[ "$cmd" == $pattern ]]
}

# First check the entire command
while IFS= read -r pattern; do
  # Skip empty lines
  [ -z "$pattern" ] && continue

  # Check if entire command matches pattern
  if matches_deny_pattern "$command" "$pattern"; then
    echo "Error: Command denied: '$command' (pattern: '$pattern')" >&2
    exit 2
  fi
done <<<"$deny_patterns"

# Split command by logical operators and pipes, check each part
# Split by semicolon, &&, ||, and | (pipe)
temp_command="${command//;/$'\n'}"
temp_command="${temp_command//&&/$'\n'}"
temp_command="${temp_command//\|\|/$'\n'}"
temp_command="${temp_command//|/$'\n'}"

IFS=$'\n'
for cmd_part in $temp_command; do
  # Skip empty parts
  [ -z "$(echo "$cmd_part" | tr -d '[:space:]')" ] && continue

  # Check against each deny pattern
  while IFS= read -r pattern; do
    # Skip empty lines
    [ -z "$pattern" ] && continue

    # Check if this command part matches pattern
    if matches_deny_pattern "$cmd_part" "$pattern"; then
      echo "Error: Command denied: '$cmd_part' (pattern: '$pattern')" >&2
      exit 2
    fi
  done <<<"$deny_patterns"
done

# Allow command
exit 0
