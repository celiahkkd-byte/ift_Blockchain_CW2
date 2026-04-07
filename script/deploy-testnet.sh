#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

load_project_env
require_owner_led_deploy_env

log_step "Owner-led preflight"
if ! zsh "$SCRIPT_DIR/preflight-owner-led-testnet.sh"; then
  fail "Owner-led preflight failed. Do not attempt broadcast. Fix the reported prerequisite, then rerun the deployment from the start. If any on-chain activity had already started, treat the run as abandoned and prefer a clean redeployment."
fi

log_step "Owner-led deployment broadcast (slow, sequential)"
if ! run_forge_script script/Deploy.s.sol:Deploy --broadcast --slow -vv; then
  fail "Owner-led deployment broadcast failed. Treat this deployment as abandoned rather than partially repairable. Fix the cause, then rerun from a fresh deployment path."
fi

chain_id="$(rpc_chain_id)"
print_owner_led_deployment_summary "$chain_id"
log_note "Next step: copy the addresses from the summary, keep the broadcast JSON, and verify the deployed contracts before any follow-on bootstrap."
