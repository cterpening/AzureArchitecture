#!/bin/bash
#
# Validate all AzureSandbox patterns.
# Discovers every directory containing main.tf under known category folders
# and runs validate-pattern.sh for each.
#
# Usage:
#   ./validate-all.sh [--fix-fmt]
#
#   --fix-fmt   Pass through to validate-pattern.sh to auto-apply terraform fmt.
#

set -e

# ── colours ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
NC='\033[0m'

# ── resolve repo root ─────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VALIDATE_SCRIPT="${SCRIPT_DIR}/validate-pattern.sh"

[[ -x "$VALIDATE_SCRIPT" ]] || chmod +x "$VALIDATE_SCRIPT"

# ── args ──────────────────────────────────────────────────────────────────────
FIX_FMT_ARG=""
for arg in "$@"; do [[ "$arg" == "--fix-fmt" ]] && FIX_FMT_ARG="--fix-fmt"; done

# ── discover patterns ─────────────────────────────────────────────────────────
CATEGORIES=(integration web compute networking data devops ai-ml database industry hybrid)
PATTERN_DIRS=()

for cat in "${CATEGORIES[@]}"; do
  cat_dir="${REPO_ROOT}/${cat}"
  [[ -d "$cat_dir" ]] || continue
  while IFS= read -r -d '' tf_file; do
    dir="$(dirname "$tf_file")"
    # Only include dirs that also have bicep/main.bicep
    [[ -f "${dir}/bicep/main.bicep" ]] && PATTERN_DIRS+=("$dir")
  done < <(find "$cat_dir" -maxdepth 2 -name "main.tf" -print0 2>/dev/null)
done

TOTAL=${#PATTERN_DIRS[@]}

echo ""
echo -e "${CYAN}AzureSandbox — Validate All Patterns${NC}"
echo -e "${CYAN}$(printf '═%.0s' $(seq 1 50))${NC}"
echo -e "${GRAY}Found ${TOTAL} patterns to validate${NC}"
echo ""

# ── run validation ────────────────────────────────────────────────────────────
declare -A RESULTS
PASS_COUNT=0
FAIL_COUNT=0

for dir in "${PATTERN_DIRS[@]}"; do
  name="${dir##*/}"
  if bash "$VALIDATE_SCRIPT" "$dir" $FIX_FMT_ARG; then
    RESULTS["$name"]="PASS"
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    RESULTS["$name"]="FAIL"
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
  echo ""
done

# ── summary table ─────────────────────────────────────────────────────────────
echo -e "${CYAN}$(printf '═%.0s' $(seq 1 50))${NC}"
echo -e "${CYAN}Summary${NC}"
echo -e "${CYAN}$(printf '─%.0s' $(seq 1 50))${NC}"
printf "%-45s %s\n" "Pattern" "Result"
printf "%-45s %s\n" "$(printf '─%.0s' $(seq 1 45))" "──────"

for name in "${!RESULTS[@]}"; do
  result="${RESULTS[$name]}"
  if [[ "$result" == "PASS" ]]; then
    printf "%-45s ${GREEN}%s${NC}\n" "$name" "PASS"
  else
    printf "%-45s ${RED}%s${NC}\n" "$name" "FAIL"
  fi
done | sort

echo ""
echo -e "${CYAN}$(printf '─%.0s' $(seq 1 50))${NC}"
echo -e "Total: ${TOTAL}  |  ${GREEN}Pass: ${PASS_COUNT}${NC}  |  ${RED}Fail: ${FAIL_COUNT}${NC}"
echo ""

[[ $FAIL_COUNT -eq 0 ]] && exit 0 || exit 1
