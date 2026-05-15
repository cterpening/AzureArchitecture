#!/bin/bash
# block-destructive.sh — PreToolUse hook for Bash commands
# Blocks dangerous commands: rm -rf, git push --force, git reset --hard,
# DROP TABLE, TRUNCATE TABLE, format, and mkfs.
# Place in .claude/hooks/ and reference from settings.json.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Patterns that should never run without explicit user approval
BLOCKED_PATTERNS=(
  'rm -rf /'
  'rm -rf ~'
  'rm -rf \*'
  'git push --force'
  'git push -f '
  'git reset --hard'
  'DROP TABLE'
  'DROP DATABASE'
  'TRUNCATE TABLE'
  'mkfs\.'
  'format [A-Z]:'
  ':(){:|:&};:'
)

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qiE "$pattern"; then
    echo "Blocked: destructive command matched pattern '$pattern'" >&2
    exit 2
  fi
done

exit 0
