#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_governed_bootstrap_env

run_stage "Governed preflight (bootstrap mode)" zsh "$SCRIPT_DIR/preflight-governed-testnet.sh" bootstrap
log_step "Bootstrap input summary"
print_governed_bootstrap_context_summary
run_stage "Execute governed bootstrap batch" run_forge_script script/ExecuteGovernedBootstrap.s.sol:ExecuteGovernedBootstrap --broadcast -vv

if env_var_is_true "${SKIP_RELEASE_GATE_AFTER_BOOTSTRAP:-false}"; then
  if ! env_var_is_true "${ACKNOWLEDGE_RELEASE_GATE_SKIP:-false}"; then
    fail "SKIP_RELEASE_GATE_AFTER_BOOTSTRAP=true requires ACKNOWLEDGE_RELEASE_GATE_SKIP=true."
  fi
  log_step "Bootstrap batch executed"
  log_note "Automatic release gate skipped because SKIP_RELEASE_GATE_AFTER_BOOTSTRAP=true."
  exit 0
fi

if env_var_is_true "${EXPECT_OWNER_BYPASS_DISABLED:-true}"; then
  log_step "Bootstrap batch executed"
  log_note "Release gate not run automatically because EXPECT_OWNER_BYPASS_DISABLED=true."
  log_note "Next: call CoreTimelock.disableOwnerBypass() from TIMELOCK_OWNER, then run zsh script/release-governed-testnet.sh."
  log_note "Optional quick summary after owner bypass is disabled: zsh script/launch-readiness-summary.sh"
  exit 0
fi

run_stage "Automatic governed release gate" zsh "$SCRIPT_DIR/release-governed-testnet.sh"
