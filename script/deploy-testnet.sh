#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_owner_led_deploy_env

log_step "Running pre-deploy validation (build + full test suite)"
zsh "$SCRIPT_DIR/validate-clean.sh"
log_note "Pre-deploy validation passed."

run_forge_script script/Deploy.s.sol:Deploy --broadcast -vv
