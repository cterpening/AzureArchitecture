#!/bin/bash
# check-secrets.sh — PreToolUse hook for Bash commands
# Blocks git commit/push if staged files contain potential secret patterns.
# Place in .claude/hooks/ and reference from settings.json.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Only check on git commit or git push
if ! echo "$COMMAND" | grep -qE '^git (commit|push)'; then
  exit 0
fi

# Check staged content for secret-like patterns
STAGED=$(git diff --cached --diff-filter=ACM -U0 2>/dev/null || true)

SECRET_PATTERNS=(
  'AKIA[0-9A-Z]{16}'                       # AWS access key
  'sk-[a-zA-Z0-9]{32,}'                    # OpenAI / Anthropic key
  'ghp_[a-zA-Z0-9]{36}'                    # GitHub personal access token
  'op://[^ ]*'                             # 1Password reference (if leaked raw)
  '-----BEGIN (RSA |EC |DSA )?PRIVATE KEY' # PEM private key
  '[0-9]+:[a-zA-Z0-9]+:[0-9a-f-]+:[0-9a-f-]+:[0-9a-f-]+' # IBM ICA key format
)

for pattern in "${SECRET_PATTERNS[@]}"; do
  if echo "$STAGED" | grep -qE "$pattern"; then
    echo "Blocked: staged content matches secret pattern. Review with 'git diff --cached' before committing." >&2
    exit 2
  fi
done

exit 0
