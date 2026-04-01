#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

enter_project_root

log_step "Building contracts"
run_forge build --offline
log_step "Running full test suite"
RUST_LOG=error run_forge test -q --offline
