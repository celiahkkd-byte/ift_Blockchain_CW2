#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_governed_deploy_env

run_stage "Governed preflight (deploy mode)" zsh "$SCRIPT_DIR/preflight-governed-testnet.sh" deploy
run_stage "Pre-deploy validation (build + full test suite)" zsh "$SCRIPT_DIR/validate-clean.sh"

run_stage "Governed deployment broadcast" run_forge_script script/DeployGovernedSystem.s.sol:DeployGovernedSystem --broadcast -vv

log_step "Governed deploy broadcast complete"
log_note "Backfill the deployed *_ADDRESS values in .env before the bootstrap step."
log_note "Next: zsh script/queue-governed-bootstrap.sh"
log_note "Release remains blocked until the bootstrap batch executes, TIMELOCK_OWNER disables owner bypass, and zsh script/release-governed-testnet.sh passes."
