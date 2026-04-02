#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_governed_validation_env

log_step "Bootstrap validation context"
print_governed_bootstrap_context_summary
run_stage "Validate governed bootstrap" run_forge_script script/ValidateGovernedBootstrap.s.sol:ValidateGovernedBootstrap -vv
