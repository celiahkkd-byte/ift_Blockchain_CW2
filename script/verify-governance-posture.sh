#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_governance_posture_env

log_step "Governance posture context"
print_governed_bootstrap_context_summary
run_stage "Verify governance posture" run_forge_script script/VerifyGovernancePosture.s.sol:VerifyGovernancePosture -vv
