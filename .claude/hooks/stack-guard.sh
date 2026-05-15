#!/bin/bash
# stack-guard.sh — optional PreToolUse guard for stack-specific risky commands.
# Blocks clearly destructive infrastructure/database commands and warns on commands
# that should normally be previewed first. This hook is intentionally opt-in via
# profile-stack-guards.json so the baseline template stays lightweight.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

if [ -z "$COMMAND" ]; then
  exit 0
fi

BLOCKED_PATTERNS=(
  'terraform[[:space:]]+destroy'
  'terraform[[:space:]]+apply([^\n]*[[:space:]])-auto-approve'
  'kubectl[[:space:]]+delete[[:space:]]+namespace'
  'kubectl[[:space:]]+delete[[:space:]]+all'
  'DROP[[:space:]]+DATABASE'
  'DROP[[:space:]]+TABLE'
  'TRUNCATE[[:space:]]+TABLE'
)

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qiE "$pattern"; then
    echo "Blocked by stack guard: command matched '$pattern'" >&2
    exit 2
  fi
done

if echo "$COMMAND" | grep -qiE '^kubectl[[:space:]]+apply' && ! echo "$COMMAND" | grep -qi -- '--dry-run'; then
  echo "Stack guard warning: consider kubectl apply --dry-run=server before applying manifests." >&2
fi

if echo "$COMMAND" | grep -qiE '^helm[[:space:]]+(upgrade|install)' && ! echo "$COMMAND" | grep -qiE -- '(--dry-run|template|diff)'; then
  echo "Stack guard warning: consider helm template, helm diff, or --dry-run before release changes." >&2
fi

if echo "$COMMAND" | grep -qiE '^terraform[[:space:]]+apply' && ! echo "$COMMAND" | grep -qiE '(^|[[:space:]])terraform[[:space:]]+plan|\.tfplan'; then
  echo "Stack guard warning: prefer applying a reviewed plan file instead of an implicit plan." >&2
fi

exit 0
