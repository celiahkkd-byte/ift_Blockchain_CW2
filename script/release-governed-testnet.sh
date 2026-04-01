#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_governed_validation_env

# --- Owner-bypass posture must be locked before release ---
if ! env_var_is_true "${EXPECT_OWNER_BYPASS_DISABLED:-true}"; then
  fail "EXPECT_OWNER_BYPASS_DISABLED must remain true for the governed release gate."
fi

run_stage "Phase 0/4: governed read-only preflight" zsh "$SCRIPT_DIR/preflight-governed-testnet.sh" read-only

run_stage "Phase 1/4: build and full test suite" zsh "$SCRIPT_DIR/validate-clean.sh"

run_stage "Phase 2/4: governance posture verification" zsh "$SCRIPT_DIR/verify-governance-posture.sh"
run_stage "Phase 3/4: governed bootstrap validation" zsh "$SCRIPT_DIR/validate-governed-bootstrap.sh"
run_stage "Phase 4/4: concise launch-readiness summary" zsh "$SCRIPT_DIR/launch-readiness-summary.sh"

log_step "Governed release gate passed"
