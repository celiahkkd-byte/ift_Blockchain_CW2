#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_governed_bootstrap_env

run_stage "Governed preflight (bootstrap mode)" zsh "$SCRIPT_DIR/preflight-governed-testnet.sh" bootstrap
log_step "Bootstrap input summary"
print_governed_bootstrap_context_summary
run_stage "Queue governed bootstrap batch" run_forge_script script/QueueGovernedBootstrap.s.sol:QueueGovernedBootstrap --broadcast -vv

log_step "Governed bootstrap batch queued"
log_note "Wait at least TIMELOCK_DELAY=${TIMELOCK_DELAY}s before running zsh script/execute-governed-bootstrap.sh."
