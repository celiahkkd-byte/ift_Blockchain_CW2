#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

preflight_runtime() {
  local forge_bin cast_bin curl_bin
  require_zsh_runtime

  forge_bin="$(resolve_forge_bin)" || return 1
  cast_bin="$(resolve_cast_bin)" || return 1
  curl_bin="$(resolve_curl_bin)" || return 1

  log_note "zsh version: ${ZSH_VERSION:-unknown}"
  log_note "forge: $forge_bin"
  log_note "cast: $cast_bin"
  log_note "curl: $curl_bin"
}

preflight_environment() {
  require_owner_led_deploy_env

  log_note "settlement token: $SETTLEMENT_TOKEN_ADDRESS"
  log_note "treasury: $TREASURY_ADDRESS"
  log_note "proceeds recipient: $PROCEEDS_RECIPIENT"
  log_note "revenue operator: $REVENUE_OPERATOR"
  log_note "residual revenue recipient: $RESIDUAL_REVENUE_RECIPIENT"
  log_note "matching fee recipient: $MATCHING_ENGINE_FEE_RECIPIENT"
  log_note "claim reserve floor: ${REQUIRED_CLAIM_RESERVE_FLOOR:-0}"
  log_note "buyback reserve floor: ${REQUIRED_BUYBACK_RESERVE_FLOOR:-0}"
  log_note "claim coverage floor (bps): ${MIN_CLAIM_RESERVE_COVERAGE_BPS:-0}"
  log_note "buyback coverage floor (bps): ${MIN_BUYBACK_RESERVE_COVERAGE_BPS:-0}"
  log_note "max reporting defaults: ${MAX_REPORTING_DEFAULTS:-0}"
  log_note "distress cure period (s): ${DISTRESS_CURE_PERIOD:-0}"
}

preflight_rpc() {
  require_rpc_reachable
}

preflight_contracts() {
  require_contract_code_at "settlement token" "$SETTLEMENT_TOKEN_ADDRESS"
}

preflight_wallet() {
  local deployer_address native_balance_wei_value minimum_native_balance_wei native_balance_eth minimum_native_balance_eth

  deployer_address="$(deployer_address_from_private_key)" || fail "Could not derive the deployer address from PRIVATE_KEY."
  native_balance_wei_value="$(native_balance_wei "$deployer_address")" || fail "Could not query deployer native balance."
  minimum_native_balance_wei="${MIN_DEPLOYER_NATIVE_BALANCE_WEI:-10000000000000000}"
  native_balance_eth="$(format_wei_as_eth "$native_balance_wei_value")"
  minimum_native_balance_eth="$(format_wei_as_eth "$minimum_native_balance_wei")"

  log_note "deployer address: $deployer_address"
  log_note "deployer native balance (wei): $native_balance_wei_value"
  log_note "deployer native balance (eth): $native_balance_eth"
  log_note "minimum native balance (wei): $minimum_native_balance_wei"
  log_note "minimum native balance (eth): $minimum_native_balance_eth"

  if decimal_lt "$native_balance_wei_value" "$minimum_native_balance_wei"; then
    fail "Deployer native balance is below MIN_DEPLOYER_NATIVE_BALANCE_WEI."
  fi
}

preflight_settlement_token() {
  local balance_account minimum_balance token_balance token_symbol token_decimals

  token_symbol="$(erc20_symbol_or_unknown "$SETTLEMENT_TOKEN_ADDRESS")"
  token_decimals="$(erc20_decimals_or_unknown "$SETTLEMENT_TOKEN_ADDRESS")"
  log_note "settlement token symbol: $token_symbol"
  log_note "settlement token decimals: $token_decimals"

  balance_account="${PREFLIGHT_SETTLEMENT_BALANCE_ACCOUNT:-${TREASURY_ADDRESS:-}}"
  minimum_balance="${MIN_PREFLIGHT_SETTLEMENT_BALANCE:-0}"

  if ! optional_address_is_set "$balance_account"; then
    log_note "settlement balance check skipped: PREFLIGHT_SETTLEMENT_BALANCE_ACCOUNT is unset."
    return 0
  fi

  token_balance="$(erc20_balance_of "$SETTLEMENT_TOKEN_ADDRESS" "$balance_account")" || fail "Could not query settlement token balance for $balance_account."
  log_note "settlement balance account: $balance_account"
  log_note "settlement balance (raw units): $token_balance"
  log_note "minimum settlement balance (raw units): $minimum_balance"

  if decimal_lt "$token_balance" "$minimum_balance"; then
    fail "Settlement token balance is below MIN_PREFLIGHT_SETTLEMENT_BALANCE."
  fi
}

preflight_validation_suite() {
  zsh "$SCRIPT_DIR/validate-clean.sh"
}

load_project_env

run_stage "Preflight 1/7: runtime and toolchain" preflight_runtime
run_stage "Preflight 2/7: environment completeness" preflight_environment
run_stage "Preflight 3/7: RPC reachability" preflight_rpc
run_stage "Preflight 4/7: settlement-token contract availability" preflight_contracts
run_stage "Preflight 5/7: deployer wallet funding" preflight_wallet
run_stage "Preflight 6/7: settlement-token visibility and balance" preflight_settlement_token
run_stage "Preflight 7/7: local build and test suite" preflight_validation_suite

log_step "Owner-led preflight passed"
