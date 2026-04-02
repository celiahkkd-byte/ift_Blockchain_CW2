#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

MODE="${1:-deploy}"

case "$MODE" in
  deploy|bootstrap|read-only) ;;
  *)
    fail "Usage: zsh script/preflight-governed-testnet.sh [deploy|bootstrap|read-only]"
    ;;
esac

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
  case "$MODE" in
    deploy)
      require_governed_deploy_env
      ;;
    bootstrap)
      require_governed_bootstrap_env
      ;;
    read-only)
      require_governed_validation_env
      ;;
  esac

  validate_optional_uint_env_vars MIN_DEPLOYER_NATIVE_BALANCE_WEI MIN_PREFLIGHT_SETTLEMENT_BALANCE
  validate_optional_address_env_vars PREFLIGHT_SETTLEMENT_BALANCE_ACCOUNT

  if [[ "$MODE" == "deploy" ]]; then
    print_governed_deploy_context_summary
  else
    print_governed_bootstrap_context_summary
  fi
}

preflight_rpc() {
  require_rpc_reachable
}

preflight_contracts() {
  local entry label address

  if [[ "$MODE" == "deploy" ]]; then
    require_contract_code_at "timelock owner" "$TIMELOCK_OWNER"
  fi

  require_contract_code_at "settlement token" "$SETTLEMENT_TOKEN_ADDRESS"

  if [[ "$MODE" == "deploy" ]]; then
    return 0
  fi

  local entries=(
    "timelock:$TIMELOCK_ADDRESS"
    "role manager:$ROLE_MANAGER_ADDRESS"
    "migration coordinator:$MIGRATION_COORDINATOR_ADDRESS"
    "token:$STEAM_REVENUE_TOKEN_ADDRESS"
    "primary issuance pool:$PRIMARY_ISSUANCE_POOL_ADDRESS"
    "revenue distributor:$REVENUE_DISTRIBUTOR_ADDRESS"
    "buyback vault:$BUYBACK_VAULT_ADDRESS"
    "transfer venue registry:$TRANSFER_VENUE_REGISTRY_ADDRESS"
    "secondary trading venue:$SECONDARY_TRADING_VENUE_ADDRESS"
    "system emergency controller:$SYSTEM_EMERGENCY_CONTROLLER_ADDRESS"
    "signed order book:$SIGNED_ORDER_BOOK_ADDRESS"
    "market risk controls:$MARKET_RISK_CONTROLS_ADDRESS"
    "settlement router:$SETTLEMENT_ROUTER_ADDRESS"
    "matching engine:$MATCHING_ENGINE_ADDRESS"
  )

  for entry in "${entries[@]}"; do
    label="${entry%%:*}"
    address="${entry#*:}"
    require_contract_code_at "$label" "$address"
  done
}

preflight_wallet() {
  if [[ "$MODE" == "read-only" ]]; then
    log_note "wallet funding check skipped in read-only mode."
    return 0
  fi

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

load_project_env

run_stage "Preflight 1/6: runtime and toolchain" preflight_runtime
run_stage "Preflight 2/6: environment completeness" preflight_environment
run_stage "Preflight 3/6: RPC reachability" preflight_rpc
run_stage "Preflight 4/6: governed contract availability" preflight_contracts
run_stage "Preflight 5/6: operator wallet funding" preflight_wallet
run_stage "Preflight 6/6: settlement-token visibility and balance" preflight_settlement_token

log_step "Governed preflight passed (${MODE} mode)"
