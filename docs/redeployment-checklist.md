# Clean Redeployment Checklist

Use this when a prior owner-led Sepolia deployment failed or only partially
completed. Prefer a fresh rerun over patching a half-failed deployment.

## Checklist

1. Replace `PRIVATE_KEY` if the previous wallet was used in a failed or
   partially broadcast attempt.
2. If the deployer wallet changed, update these wallet-controlled addresses in
   `.env`:
   - `TREASURY_ADDRESS`
   - `PROCEEDS_RECIPIENT`
   - `REVENUE_OPERATOR`
   - `RESIDUAL_REVENUE_RECIPIENT`
   - `MATCHING_ENGINE_FEE_RECIPIENT`
3. Keep finalized token parameters unchanged unless you intentionally revise
   them:
   - `TOKEN_INITIAL_SUPPLY`
   - `SALE_INVENTORY`
   - `TOKEN_PRICE`
   - `REQUIRED_CLAIM_RESERVE_FLOOR`
   - `REQUIRED_BUYBACK_RESERVE_FLOOR`
   - `MIN_CLAIM_RESERVE_COVERAGE_BPS`
   - `MIN_BUYBACK_RESERVE_COVERAGE_BPS`
   - `MAX_REPORTING_DEFAULTS`
   - `DISTRESS_CURE_PERIOD`
4. Keep finalized metadata and IPFS URIs unchanged unless you intentionally
   revise the disclosure package:
   - `CONTRACT_URI`
   - `ASSET_DOCUMENT_URI`
   - `POLICY_URI`
   - `TRANSFER_VENUE_POLICY_URI`
   - `MARKET_POLICY_URI`
5. Rerun `zsh script/preflight-owner-led-testnet.sh`.
6. Redeploy with the slow owner-led path:
   - `zsh script/deploy-testnet.sh`
7. Verify the final on-chain address summary and keep the broadcast record.

## When To Abandon A Failed Run

Treat a failed owner-led deployment as abandoned if any constructor, broadcast,
or post-deploy configuration step reverted after partial on-chain activity.
Start again with a fresh wallet and a clean `.env` if you need a deterministic
re-run.
