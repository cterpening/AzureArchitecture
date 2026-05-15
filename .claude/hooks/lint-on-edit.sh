#!/bin/bash
# lint-on-edit.sh — PostToolUse hook for Write|Edit
# Runs a quick validation after Claude writes or edits a file.
# Adapt the linter/checker to your project's toolchain.
# Place in .claude/hooks/ and reference from settings.json.

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

# Skip if no file path
if [ -z "$FILE_PATH" ] || [ ! -f "$FILE_PATH" ]; then
  exit 0
fi

EXT="${FILE_PATH##*.}"

case "$EXT" in
  py)
    # Python syntax check
    python -m py_compile "$FILE_PATH" 2>&1 || true
    ;;
  ps1|psm1)
    # PowerShell parse check (requires pwsh)
    if command -v pwsh &>/dev/null; then
      pwsh -NoProfile -Command "[System.Management.Automation.Language.Parser]::ParseFile('$FILE_PATH', [ref]\$null, [ref]\$null)" 2>&1 | head -5 || true
    fi
    ;;
  sh|bash)
    # Bash syntax check
    bash -n "$FILE_PATH" 2>&1 || true
    ;;
  json)
    # JSON syntax check
    python -m json.tool "$FILE_PATH" >/dev/null 2>&1 || echo "JSON syntax error in $FILE_PATH" || true
    ;;
  *)
    # No checker for this extension
    ;;
esac

exit 0
