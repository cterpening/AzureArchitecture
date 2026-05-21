#!/bin/bash
#
# Validate a single AzureSandbox pattern directory.
# Runs: terraform fmt, terraform init (no backend), terraform validate, az bicep build.
# Cleans up all Terraform and Bicep build artifacts on exit.
#
# Usage:
#   ./validate-pattern.sh <pattern-dir> [--fix-fmt]
#
#   --fix-fmt   Apply terraform fmt automatically instead of just checking.
#
# Examples:
#   ./validate-pattern.sh networking/hub-spoke-topology
#   ./validate-pattern.sh industry/gaming-backend --fix-fmt
#

set -e

# ── colours ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
NC='\033[0m'

# ── args ──────────────────────────────────────────────────────────────────────
PATTERN_DIR="${1:-.}"
FIX_FMT=false
for arg in "$@"; do [[ "$arg" == "--fix-fmt" ]] && FIX_FMT=true; done

# Resolve to absolute path
PATTERN_DIR="$(cd "$PATTERN_DIR" 2>/dev/null && pwd)" || {
  echo -e "${RED}ERROR: directory not found: ${1}${NC}"; exit 1
}
PATTERN_NAME="${PATTERN_DIR##*/}"

# ── helpers ───────────────────────────────────────────────────────────────────
pass() { echo -e "  ${GREEN}[PASS]${NC} $1"; }
fail() { echo -e "  ${RED}[FAIL]${NC} $1"; OVERALL_FAIL=true; }
info() { echo -e "  ${GRAY}$1${NC}"; }

OVERALL_FAIL=false

cleanup() {
  info "Cleaning up artifacts..."
  rm -rf "${PATTERN_DIR}/.terraform" \
         "${PATTERN_DIR}/.terraform.lock.hcl" \
         "${PATTERN_DIR}/terraform.tfstate" \
         "${PATTERN_DIR}/terraform.tfstate.backup" \
         "${PATTERN_DIR}/.terraform.tfstate.lock.info"
  # Remove compiled Bicep outputs
  find "${PATTERN_DIR}/bicep" -maxdepth 2 -name "*.json" \
    ! -name "parameters*.json" -delete 2>/dev/null || true
}
trap cleanup EXIT

# ── pre-flight ────────────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}Validating: ${PATTERN_NAME}${NC}"
echo -e "${CYAN}$(printf '─%.0s' $(seq 1 50))${NC}"

[[ -f "${PATTERN_DIR}/main.tf" ]] || { echo -e "${RED}ERROR: main.tf not found in ${PATTERN_DIR}${NC}"; exit 1; }
[[ -f "${PATTERN_DIR}/bicep/main.bicep" ]] || { echo -e "${RED}ERROR: bicep/main.bicep not found in ${PATTERN_DIR}${NC}"; exit 1; }

cd "${PATTERN_DIR}"

# ── 1. terraform fmt ──────────────────────────────────────────────────────────
if [[ "$FIX_FMT" == true ]]; then
  if terraform fmt -recursive . > /dev/null 2>&1; then
    pass "terraform fmt (applied)"
  else
    fail "terraform fmt (failed to apply)"
  fi
else
  if terraform fmt -check -recursive . > /dev/null 2>&1; then
    pass "terraform fmt -check"
  else
    fail "terraform fmt -check (run with --fix-fmt to auto-fix)"
    # Continue anyway so we get the rest of the results
    OVERALL_FAIL=true
  fi
fi

# ── 2. terraform init ─────────────────────────────────────────────────────────
if terraform init -backend=false -input=false > /tmp/tf-init-out.txt 2>&1; then
  pass "terraform init -backend=false"
else
  fail "terraform init -backend=false"
  cat /tmp/tf-init-out.txt | sed 's/^/    /'
fi

# ── 3. terraform validate ─────────────────────────────────────────────────────
if terraform validate > /tmp/tf-validate-out.txt 2>&1; then
  pass "terraform validate"
else
  fail "terraform validate"
  cat /tmp/tf-validate-out.txt | sed 's/^/    /'
fi

# ── 4. az bicep build (main) ──────────────────────────────────────────────────
if az bicep build --file bicep/main.bicep --outfile /tmp/bicep-out.json > /tmp/bicep-build-out.txt 2>&1; then
  pass "az bicep build bicep/main.bicep"
  rm -f /tmp/bicep-out.json
else
  fail "az bicep build bicep/main.bicep"
  cat /tmp/bicep-build-out.txt | sed 's/^/    /'
fi

# ── 5. az bicep build (modules) ───────────────────────────────────────────────
if [[ -d "${PATTERN_DIR}/bicep/modules" ]]; then
  for module in "${PATTERN_DIR}/bicep/modules/"*.bicep; do
    [[ -f "$module" ]] || continue
    mod_name="${module##*/}"
    if az bicep build --file "$module" --outfile /tmp/bicep-mod-out.json > /tmp/bicep-mod-build-out.txt 2>&1; then
      pass "az bicep build modules/${mod_name}"
      rm -f /tmp/bicep-mod-out.json
    else
      fail "az bicep build modules/${mod_name}"
      cat /tmp/bicep-mod-build-out.txt | sed 's/^/    /'
    fi
  done
fi

# ── summary ───────────────────────────────────────────────────────────────────
echo ""
if [[ "$OVERALL_FAIL" == false ]]; then
  echo -e "${GREEN}Result: PASS — ${PATTERN_NAME}${NC}"
  exit 0
else
  echo -e "${RED}Result: FAIL — ${PATTERN_NAME}${NC}"
  exit 1
fi
