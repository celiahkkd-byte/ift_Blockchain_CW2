#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/common.sh"

summary_failures=0
summary_log_root=""

sanitize_label() {
  local label="$1"
  label="${label:l}"
  label="${label//[^a-z0-9]/-}"
  label="${label//--/-}"
  echo "$label"
}

cleanup_summary_logs() {
  if [[ -z "$summary_log_root" ]]; then
    return 0
  fi

  if (( summary_failures == 0 )) && ! env_var_is_true "${KEEP_READINESS_SUMMARY_LOGS:-false}"; then
    rm -rf "$summary_log_root"
    return 0
  fi

  log_note "readiness summary logs: $summary_log_root"
}

summary_status_line() {
  local label="$1"
  local status="$2"
  printf '%-28s %s\n' "${label}:" "$status"
}

run_summary_check() {
  local label="$1"
  shift

  local slug logfile
  slug="$(sanitize_label "$label")"
  logfile="$summary_log_root/${slug}.log"

  if "$@" >"$logfile" 2>&1; then
    summary_status_line "$label" "PASS"
    return 0
  fi

  summary_status_line "$label" "FAIL"
  tail -n 8 "$logfile" | sed 's/^/    /'
  summary_failures=$((summary_failures + 1))
  return 0
}

check_core_modules_ownership() {
  local entry label address actual_owner
  local modules=(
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

  for entry in "${modules[@]}"; do
    label="${entry%%:*}"
    address="${entry#*:}"
    actual_owner="$(owner_of_contract "$address")" || {
      echo "Could not query owner for $label at $address."
      return 1
    }

    if ! addresses_equal "$actual_owner" "$TIMELOCK_ADDRESS"; then
      echo "$label owner mismatch: expected $TIMELOCK_ADDRESS, got $actual_owner."
      return 1
    fi
  done
}

require_bool_true() {
  local label="$1"
  local actual="$2"

  if [[ "$actual" != "true" ]]; then
    echo "$label expected true, got $actual."
    return 1
  fi
}

check_market_stack_wiring() {
  local actual

  actual="$(run_cast call "$SIGNED_ORDER_BOOK_ADDRESS" "matchingEngine()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$MATCHING_ENGINE_ADDRESS" || {
    echo "signed order book matching engine mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$SETTLEMENT_ROUTER_ADDRESS" "matchingEngine()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$MATCHING_ENGINE_ADDRESS" || {
    echo "settlement router matching engine mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$MATCHING_ENGINE_ADDRESS" "ORDER_BOOK()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$SIGNED_ORDER_BOOK_ADDRESS" || {
    echo "matching engine order book mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$MATCHING_ENGINE_ADDRESS" "SETTLEMENT_ROUTER()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$SETTLEMENT_ROUTER_ADDRESS" || {
    echo "matching engine settlement router mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$MATCHING_ENGINE_ADDRESS" "RISK_CONTROLS()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$MARKET_RISK_CONTROLS_ADDRESS" || {
    echo "matching engine risk controls mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$MATCHING_ENGINE_ADDRESS" "feeRecipient()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$MATCHING_ENGINE_FEE_RECIPIENT" || {
    echo "matching engine fee recipient mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$SYSTEM_EMERGENCY_CONTROLLER_ADDRESS" "matchingEngine()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$MATCHING_ENGINE_ADDRESS" || {
    echo "emergency controller matching engine mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$SYSTEM_EMERGENCY_CONTROLLER_ADDRESS" "marketRiskControls()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$MARKET_RISK_CONTROLS_ADDRESS" || {
    echo "emergency controller risk controls mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$REVENUE_DISTRIBUTOR_ADDRESS" "venueRegistryAdmin()(address)" --rpc-url "$RPC_URL")" || return 1
  addresses_equal "$actual" "$TRANSFER_VENUE_REGISTRY_ADDRESS" || {
    echo "revenue distributor venue registry admin mismatch: $actual"
    return 1
  }

  actual="$(run_cast call "$TRANSFER_VENUE_REGISTRY_ADDRESS" "isVenueTransferEnabled(address)(bool)" "$SECONDARY_TRADING_VENUE_ADDRESS" --rpc-url "$RPC_URL")" || return 1
  require_bool_true "secondary venue transfer enablement" "$actual" || return 1

  actual="$(run_cast call "$TRANSFER_VENUE_REGISTRY_ADDRESS" "isVenueTransferEnabled(address)(bool)" "$MATCHING_ENGINE_ADDRESS" --rpc-url "$RPC_URL")" || return 1
  require_bool_true "matching engine venue enablement" "$actual" || return 1

  actual="$(run_cast call "$MARKET_RISK_CONTROLS_ADDRESS" "settlementAssetAllowed(address)(bool)" "$SETTLEMENT_TOKEN_ADDRESS" --rpc-url "$RPC_URL")" || return 1
  require_bool_true "market settlement asset allowlist" "$actual" || return 1
}

trap cleanup_summary_logs EXIT

load_project_env
require_governed_validation_env

summary_log_root="$(mktemp -d "${TMPDIR:-/tmp}/svt-launch-readiness.XXXXXX")"

log_step "Launch-readiness summary"
run_summary_check "environment and rpc" zsh "$SCRIPT_DIR/preflight-governed-testnet.sh" read-only
run_summary_check "governance posture" zsh "$SCRIPT_DIR/verify-governance-posture.sh"
run_summary_check "bootstrap consistency" zsh "$SCRIPT_DIR/validate-governed-bootstrap.sh"
run_summary_check "core modules ownership" check_core_modules_ownership
run_summary_check "market stack wiring" check_market_stack_wiring

if (( summary_failures != 0 )); then
  fail "Launch-readiness summary reported ${summary_failures} failing check(s)."
fi

log_step "Launch-readiness summary passed"
