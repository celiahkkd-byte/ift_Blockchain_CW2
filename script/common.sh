#!/bin/zsh

COMMON_SCRIPT_DIR="${SCRIPT_DIR:-$(cd "$(dirname "$0")" && pwd)}"
ROOT_DIR="$(cd "$COMMON_SCRIPT_DIR/.." && pwd)"
ZERO_ADDRESS="0x0000000000000000000000000000000000000000"

project_root() {
  echo "$ROOT_DIR"
}

enter_project_root() {
  cd "$ROOT_DIR"
}

fail() {
  echo "Error: $*" >&2
  exit 1
}

log_step() {
  echo "==> $*"
}

log_note() {
  echo "    $*"
}

load_project_env() {
  enter_project_root

  if [[ ! -f .env ]]; then
    fail "Missing .env file. Copy .env.example to .env and replace the zero-address / example placeholders first."
  fi

  set -a
  source .env
  set +a
}

resolve_forge_bin() {
  if command -v forge >/dev/null 2>&1; then
    command -v forge
    return 0
  fi

  if [[ -x /opt/homebrew/bin/forge ]]; then
    echo /opt/homebrew/bin/forge
    return 0
  fi

  echo "forge not found in PATH and /opt/homebrew/bin/forge is unavailable." >&2
  return 1
}

resolve_cast_bin() {
  if command -v cast >/dev/null 2>&1; then
    command -v cast
    return 0
  fi

  if [[ -x /opt/homebrew/bin/cast ]]; then
    echo /opt/homebrew/bin/cast
    return 0
  fi

  echo "cast not found in PATH and /opt/homebrew/bin/cast is unavailable." >&2
  return 1
}

run_forge() {
  local forge_bin="${FORGE_BIN:-$(resolve_forge_bin)}"
  "$forge_bin" "$@"
}

run_cast() {
  local cast_bin="${CAST_BIN:-$(resolve_cast_bin)}"
  "$cast_bin" "$@"
}

run_forge_script() {
  if [[ -z "${RPC_URL:-}" ]]; then
    fail "Missing RPC_URL in environment."
  fi

  local target="$1"
  shift
  log_step "Running forge script ${target}"
  run_forge script "$target" --rpc-url "$RPC_URL" "$@"
}

require_env_vars() {
  local missing=0
  local var_name

  for var_name in "$@"; do
    if [[ -z "${(P)var_name:-}" ]]; then
      echo "Missing required environment variable: $var_name" >&2
      missing=1
    fi
  done

  if (( missing != 0 )); then
    exit 1
  fi
}

env_var_is_true() {
  local value="${1:-}"
  value="${value:l}"
  [[ "$value" == "1" || "$value" == "true" || "$value" == "yes" ]]
}

run_stage() {
  local stage_label="$1"
  shift

  log_step "$stage_label"
  if "$@"; then
    return 0
  fi

  fail "$stage_label failed."
}

env_value_looks_like_placeholder() {
  local value="${1:-}"
  local lowered="${value:l}"

  [[ "$lowered" == *"replace_with"* \
    || "$lowered" == *"your-testnet-rpc"* \
    || "$lowered" == *"example"* \
    || "$lowered" == *"contract_metadata_cid"* \
    || "$lowered" == *"asset_metadata_cid"* \
    || "$lowered" == *"policy_metadata_cid"* \
    || "$lowered" == *"market_access_metadata_cid"* \
    || "$lowered" == *"market_policy_metadata_cid"* \
    || "$lowered" == *"deployed_"* ]]
}

require_rpc_url_env_var() {
  local var_name="${1:-RPC_URL}"
  require_env_vars "$var_name"

  local value="${(P)var_name}"
  if [[ "$value" != http://* && "$value" != https://* && "$value" != ws://* && "$value" != wss://* ]]; then
    fail "$var_name must start with http://, https://, ws://, or wss://."
  fi
  if env_value_looks_like_placeholder "$value"; then
    fail "$var_name still looks like the example placeholder."
  fi
}

require_private_key_env_var() {
  local var_name="${1:-PRIVATE_KEY}"
  require_env_vars "$var_name"

  local value="${(P)var_name}"
  if [[ ! "$value" == 0x[[:xdigit:]]## ]] || (( ${#value} != 66 )); then
    fail "$var_name must be a 32-byte hex private key."
  fi
  if [[ "$value" == "0x0000000000000000000000000000000000000000000000000000000000000000" ]]; then
    fail "$var_name cannot be the zero private key."
  fi
}

require_address_env_vars() {
  local var_name value
  require_env_vars "$@"

  for var_name in "$@"; do
    value="${(P)var_name}"
    if [[ ! "$value" == 0x[[:xdigit:]]## ]] || (( ${#value} != 42 )); then
      fail "$var_name must be a 20-byte hex address."
    fi
    if [[ "$value" == "$ZERO_ADDRESS" ]]; then
      fail "$var_name is still the zero-address placeholder."
    fi
  done
}

validate_optional_address_env_vars() {
  local var_name value
  for var_name in "$@"; do
    value="${(P)var_name:-}"
    if [[ -z "$value" ]]; then
      continue
    fi
    if [[ ! "$value" == 0x[[:xdigit:]]## ]] || (( ${#value} != 42 )); then
      fail "$var_name must be a 20-byte hex address or be left unset."
    fi
  done
}

require_uint_env_vars() {
  local var_name value
  require_env_vars "$@"

  for var_name in "$@"; do
    value="${(P)var_name}"
    if [[ ! "$value" == <-> ]]; then
      fail "$var_name must be an unsigned integer."
    fi
  done
}

validate_optional_uint_env_vars() {
  local var_name value
  for var_name in "$@"; do
    value="${(P)var_name:-}"
    if [[ -z "$value" ]]; then
      continue
    fi
    if [[ ! "$value" == <-> ]]; then
      fail "$var_name must be an unsigned integer when set."
    fi
  done
}

require_nonplaceholder_string_env_vars() {
  local var_name value
  require_env_vars "$@"

  for var_name in "$@"; do
    value="${(P)var_name}"
    if [[ -z "$value" ]]; then
      fail "$var_name cannot be empty."
    fi
    if env_value_looks_like_placeholder "$value"; then
      fail "$var_name still looks like an example or placeholder value."
    fi
  done
}

validate_optional_nonplaceholder_string_env_vars() {
  local var_name value
  for var_name in "$@"; do
    value="${(P)var_name:-}"
    if [[ -z "$value" ]]; then
      continue
    fi
    if env_value_looks_like_placeholder "$value"; then
      fail "$var_name still looks like an example or placeholder value."
    fi
  done
}

validate_optional_bool_env_vars() {
  local var_name value lowered
  for var_name in "$@"; do
    value="${(P)var_name:-}"
    if [[ -z "$value" ]]; then
      continue
    fi
    lowered="${value:l}"
    if [[ "$lowered" != "1" && "$lowered" != "0" && "$lowered" != "true" && "$lowered" != "false" && "$lowered" != "yes" && "$lowered" != "no" ]]; then
      fail "$var_name must be one of: true, false, yes, no, 1, 0."
    fi
  done
}

require_zsh_runtime() {
  [[ -n "${ZSH_VERSION:-}" ]] || fail "These operator scripts must run under zsh."
}

address_is_zero() {
  local value="${1:-}"
  [[ "${value:l}" == "${ZERO_ADDRESS:l}" ]]
}

optional_address_is_set() {
  local value="${1:-}"
  [[ -n "$value" ]] || return 1
  address_is_zero "$value" && return 1
  return 0
}

addresses_equal() {
  [[ "${1:l}" == "${2:l}" ]]
}

normalize_decimal_string() {
  local value="${1:-0}"
  value="${value##0}"
  if [[ -z "$value" ]]; then
    value="0"
  fi
  echo "$value"
}

decimal_gte() {
  local left right
  left="$(normalize_decimal_string "$1")"
  right="$(normalize_decimal_string "$2")"

  if (( ${#left} > ${#right} )); then
    return 0
  fi
  if (( ${#left} < ${#right} )); then
    return 1
  fi

  [[ "$left" == "$right" || "$left" > "$right" ]]
}

decimal_lt() {
  ! decimal_gte "$1" "$2"
}

rpc_chain_id() {
  run_cast chain-id --rpc-url "$RPC_URL"
}

rpc_block_number() {
  run_cast block-number --rpc-url "$RPC_URL"
}

rpc_code_at() {
  run_cast code "$1" --rpc-url "$RPC_URL"
}

require_rpc_reachable() {
  local chain_id block_number
  chain_id="$(rpc_chain_id)" || fail "RPC_URL is unreachable or incompatible with cast chain-id."
  block_number="$(rpc_block_number)" || fail "RPC_URL is reachable but latest block could not be queried."
  log_note "RPC chain id: $chain_id"
  log_note "RPC latest block: $block_number"
}

deployer_address_from_private_key() {
  run_cast wallet address --private-key "$PRIVATE_KEY"
}

native_balance_wei() {
  local address="$1"
  local raw_hex
  raw_hex="$(run_cast rpc eth_getBalance "$address" latest --rpc-url "$RPC_URL" | tr -d '"[:space:]')"
  run_cast to-dec "$raw_hex"
}

format_wei_as_eth() {
  run_cast from-wei "$1"
}

erc20_balance_of() {
  local token_address="$1"
  local account="$2"
  run_cast call "$token_address" "balanceOf(address)(uint256)" "$account" --rpc-url "$RPC_URL"
}

erc20_symbol_or_unknown() {
  local token_address="$1"
  local symbol
  if symbol="$(run_cast call "$token_address" "symbol()(string)" --rpc-url "$RPC_URL" 2>/dev/null)"; then
    echo "$symbol"
    return 0
  fi

  echo "UNKNOWN"
}

erc20_decimals_or_unknown() {
  local token_address="$1"
  local decimals
  if decimals="$(run_cast call "$token_address" "decimals()(uint8)" --rpc-url "$RPC_URL" 2>/dev/null)"; then
    echo "$decimals"
    return 0
  fi

  echo "UNKNOWN"
}

owner_of_contract() {
  run_cast call "$1" "owner()(address)" --rpc-url "$RPC_URL"
}

bool_call() {
  run_cast call "$1" "$2" "${@:3}" --rpc-url "$RPC_URL"
}

require_contract_code_at() {
  local label="$1"
  local address="$2"
  local code

  code="$(rpc_code_at "$address")" || fail "Could not read code for $label at $address."
  if [[ "$code" == "0x" ]]; then
    fail "$label at $address has no deployed code."
  fi
}

print_governed_deploy_context_summary() {
  log_note "timelock owner: $TIMELOCK_OWNER"
  log_note "timelock delay: ${TIMELOCK_DELAY}s"
  log_note "settlement token: $SETTLEMENT_TOKEN_ADDRESS"
  log_note "treasury: $TREASURY_ADDRESS"
  log_note "proceeds recipient: $PROCEEDS_RECIPIENT"
  log_note "matching fee recipient: $MATCHING_ENGINE_FEE_RECIPIENT"
}

print_governed_bootstrap_context_summary() {
  log_note "timelock: $TIMELOCK_ADDRESS"
  log_note "role manager: $ROLE_MANAGER_ADDRESS"
  log_note "migration coordinator: $MIGRATION_COORDINATOR_ADDRESS"
  log_note "token: $STEAM_REVENUE_TOKEN_ADDRESS"
  log_note "venue registry: $TRANSFER_VENUE_REGISTRY_ADDRESS"
  log_note "secondary venue: $SECONDARY_TRADING_VENUE_ADDRESS"
  log_note "matching engine: $MATCHING_ENGINE_ADDRESS"
  log_note "bootstrap batch label: ${BOOTSTRAP_BATCH_LABEL:-governed-bootstrap-v1}"
  log_note "expected owner bypass disabled: ${EXPECT_OWNER_BYPASS_DISABLED:-true}"
  log_note "maker/taker fee bps: ${MATCHING_ENGINE_MAKER_FEE_BPS}/${MATCHING_ENGINE_TAKER_FEE_BPS}"
}

require_governed_address_book_env() {
  require_address_env_vars \
    TIMELOCK_ADDRESS \
    TREASURY_ADDRESS \
    ROLE_MANAGER_ADDRESS \
    MIGRATION_COORDINATOR_ADDRESS \
    STEAM_REVENUE_TOKEN_ADDRESS \
    PRIMARY_ISSUANCE_POOL_ADDRESS \
    REVENUE_DISTRIBUTOR_ADDRESS \
    BUYBACK_VAULT_ADDRESS \
    TRANSFER_VENUE_REGISTRY_ADDRESS \
    SECONDARY_TRADING_VENUE_ADDRESS \
    SYSTEM_EMERGENCY_CONTROLLER_ADDRESS \
    SIGNED_ORDER_BOOK_ADDRESS \
    MARKET_RISK_CONTROLS_ADDRESS \
    SETTLEMENT_ROUTER_ADDRESS \
    MATCHING_ENGINE_ADDRESS
}

require_governed_bootstrap_config_env() {
  require_address_env_vars SETTLEMENT_TOKEN_ADDRESS
  require_uint_env_vars TIMELOCK_DELAY MATCHING_ENGINE_MAKER_FEE_BPS MATCHING_ENGINE_TAKER_FEE_BPS
  require_nonplaceholder_string_env_vars TRANSFER_VENUE_POLICY_URI MARKET_POLICY_URI
  validate_optional_nonplaceholder_string_env_vars BOOTSTRAP_BATCH_LABEL
  validate_optional_address_env_vars \
    VENUE_REGISTRY_ADMIN \
    EMERGENCY_OPERATOR \
    METADATA_ADMIN \
    TREASURY_ADMIN \
    ALLOWLIST_ADMIN \
    SALE_ADMIN \
    DISTRIBUTION_ADMIN \
    REVENUE_OPERATOR \
    BUYBACK_ADMIN \
    RESERVE_MANAGER \
    MARKET_ADMIN \
    MARKET_GUARDIAN
  validate_optional_bool_env_vars \
    ENABLE_SYSTEM_ALLOWLIST_BYPASS \
    EXPECT_OWNER_BYPASS_DISABLED \
    SKIP_RELEASE_GATE_AFTER_BOOTSTRAP \
    ACKNOWLEDGE_RELEASE_GATE_SKIP \
    KEEP_READINESS_SUMMARY_LOGS
}

require_owner_led_deploy_env() {
  require_rpc_url_env_var RPC_URL
  require_private_key_env_var PRIVATE_KEY
  require_address_env_vars \
    SETTLEMENT_TOKEN_ADDRESS \
    TREASURY_ADDRESS \
    PROCEEDS_RECIPIENT \
    REVENUE_OPERATOR \
    RESIDUAL_REVENUE_RECIPIENT \
    MATCHING_ENGINE_FEE_RECIPIENT
  require_uint_env_vars \
    TOKEN_INITIAL_SUPPLY \
    SALE_INVENTORY \
    TOKEN_PRICE \
    MATCHING_ENGINE_MAKER_FEE_BPS \
    MATCHING_ENGINE_TAKER_FEE_BPS
  require_nonplaceholder_string_env_vars \
    ASSET_REFERENCE \
    CONTRACT_URI \
    ASSET_DOCUMENT_URI \
    POLICY_URI \
    TRANSFER_VENUE_POLICY_URI \
    MARKET_POLICY_URI
}

require_governed_deploy_env() {
  require_rpc_url_env_var RPC_URL
  require_private_key_env_var PRIVATE_KEY
  require_address_env_vars \
    TIMELOCK_OWNER \
    TIMELOCK_PROPOSER \
    TIMELOCK_EXECUTOR \
    TIMELOCK_CANCELLER \
    SETTLEMENT_TOKEN_ADDRESS \
    TREASURY_ADDRESS \
    PROCEEDS_RECIPIENT \
    REVENUE_OPERATOR \
    RESIDUAL_REVENUE_RECIPIENT \
    MATCHING_ENGINE_FEE_RECIPIENT
  require_uint_env_vars TIMELOCK_DELAY TOKEN_INITIAL_SUPPLY TOKEN_PRICE
  require_nonplaceholder_string_env_vars \
    ASSET_REFERENCE \
    CONTRACT_URI \
    ASSET_DOCUMENT_URI \
    POLICY_URI \
    TRANSFER_VENUE_POLICY_URI \
    MARKET_POLICY_URI
}

require_governed_bootstrap_env() {
  require_rpc_url_env_var RPC_URL
  require_private_key_env_var PRIVATE_KEY
  require_governed_address_book_env
  require_governed_bootstrap_config_env
}

require_governance_posture_env() {
  require_rpc_url_env_var RPC_URL
  require_address_env_vars TIMELOCK_OWNER TIMELOCK_PROPOSER TIMELOCK_EXECUTOR TIMELOCK_CANCELLER
  require_uint_env_vars TIMELOCK_DELAY
  require_governed_address_book_env
  validate_optional_bool_env_vars EXPECT_OWNER_BYPASS_DISABLED
}

require_governed_validation_env() {
  require_governance_posture_env
  require_governed_bootstrap_config_env
  require_address_env_vars MATCHING_ENGINE_FEE_RECIPIENT
  require_nonplaceholder_string_env_vars POLICY_URI
  validate_optional_bool_env_vars EXPECT_TRANSFER_RESTRICTIONS_ENABLED EXPECT_INVESTOR_ELIGIBILITY_ENFORCED
  validate_optional_uint_env_vars EXPECT_MAX_PROTOCOL_FEE_BPS
}
