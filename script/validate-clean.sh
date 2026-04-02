#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

enter_project_root

forge_args=()
if env_var_is_true "${FOUNDRY_OFFLINE:-true}"; then
  forge_args+=(--offline)
fi

log_step "Building contracts"
run_forge build "${forge_args[@]}"
log_step "Running full test suite"
RUST_LOG=error run_forge test -q "${forge_args[@]}"
