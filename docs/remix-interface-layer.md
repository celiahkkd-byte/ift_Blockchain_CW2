# Remix Interface Layer

The files in `contracts/remix/` are interface-only attachment targets for
Remix inspection, demo, and presentation use.

They are intentionally separate from the implementation contracts and do not:

- alter protocol behaviour,
- replace the real implementation contracts,
- introduce wrapper logic,
- require redeployment on their own.

The formal source of truth remains the implementation contracts in
`contracts/`, and Foundry remains the formal deployment, validation, and test
path.

## When To Use The Lightweight Remix Files

If the contracts are already deployed, Remix does not need the full
implementation files again.

The repository includes lightweight interaction files in:

- `contracts/remix/`

They exist mainly to reduce the friction that can appear in Remix when the full
implementation stack is loaded, including contract-size and compilation
warnings.

Do not deploy the contracts again in Remix once the system has already been
deployed on-chain. Clicking **Deploy** in that situation will create fresh
contracts at fresh addresses, which is not what you want for inspection,
coursework screenshots, or post-deployment interaction.

If you want to perform a full deployment from scratch, use the repository's
default deployment path instead of Remix re-deployment:

- default full-stack path: Foundry owner-led deployment via `Deploy.s.sol`
- production-oriented path: Foundry governed deployment via
  `DeployGovernedSystem.s.sol`

The `contracts/remix/` files exist specifically to support this lighter
interaction path:

- reduce the friction and warnings that come from loading the full
  implementation stack into Remix
- expose only the ABI / function signatures needed for interaction
- attach to the contracts that are already live instead of deploying duplicates

Then follow this sequence:

1. Upload the relevant interaction file from `contracts/remix/`.
2. Compile that interface file so Remix learns the ABI and function
   signatures.
3. In **Deploy & Run Transactions**, choose `Injected Provider - MetaMask`.
4. Do not click **Deploy**. Use **At Address** and attach the already deployed
   contract address.

This is the intended Remix path for live inspection and coursework
demonstration after deployment has already happened elsewhere.

## How to Use in Remix

1. Import or open the relevant file from `contracts/remix/`.
2. Compile that interface file in Remix. The files only depend on
   `contracts/remix/IRemixCommon.sol` and `contracts/remix/IRemixSharedTypes.sol`.
3. In the Deploy & Run panel, choose `Injected Provider - MetaMask`.
4. Use `At Address` / attach-to-address against the deployed contract you want
   to inspect instead of clicking **Deploy**.
5. Use the attached interface contract to read state or call the exposed
   user/admin/lifecycle functions.

These interface files are intended for already deployed contracts. They do not
change storage, constructor inputs, or deployment wiring.

## Interface-to-Module Mapping

- `ISteamRevenueTokenFull.sol` -> `SteamRevenueToken`
- `IPrimaryIssuancePoolFull.sol` -> `PrimaryIssuancePool`
- `IRevenueDistributorFull.sol` -> `RevenueDistributor`
- `IBuybackVaultFull.sol` -> `BuybackVault`
- `ITransferVenueRegistryFull.sol` -> `TransferVenueRegistry`
- `ISecondaryTradingVenueFull.sol` -> `SecondaryTradingVenue`
- `ISystemEmergencyControllerFull.sol` -> `SystemEmergencyController`
- `ISignedOrderBookFull.sol` -> `SignedOrderBook`
- `IMarketRiskControlsFull.sol` -> `MarketRiskControls`
- `ISettlementRouterFull.sol` -> `SettlementRouter`
- `IMatchingEngineFull.sol` -> `MatchingEngine`
- `ISteamRevenueAnalyticsFull.sol` -> `SteamRevenueAnalytics`
- `ICoreTimelockFull.sol` -> `CoreTimelock`
- `IRoleManagerFull.sol` -> `RoleManager`
- `IMigrationCoordinatorFull.sol` -> `MigrationCoordinator`

Shared helper files:

- `IRemixCommon.sol` -> common ownership, ERC-20, governance-delay, and
  recovery-delay interfaces
- `IRemixSharedTypes.sol` -> shared enums and structs used by the market,
  reporting, distress, and migration surfaces

## Full-Stack Address Quick Reference

For the 12-module owner-led full-stack, attach the deployed addresses to the
following Remix interface files:

| Deployment address label | Module | Remix file |
| --- | --- | --- |
| `STEAM_REVENUE_TOKEN_ADDRESS` | `SteamRevenueToken` | `contracts/remix/ISteamRevenueTokenFull.sol` |
| `PRIMARY_ISSUANCE_POOL_ADDRESS` | `PrimaryIssuancePool` | `contracts/remix/IPrimaryIssuancePoolFull.sol` |
| `REVENUE_DISTRIBUTOR_ADDRESS` | `RevenueDistributor` | `contracts/remix/IRevenueDistributorFull.sol` |
| `BUYBACK_VAULT_ADDRESS` | `BuybackVault` | `contracts/remix/IBuybackVaultFull.sol` |
| `TRANSFER_VENUE_REGISTRY_ADDRESS` | `TransferVenueRegistry` | `contracts/remix/ITransferVenueRegistryFull.sol` |
| `SECONDARY_TRADING_VENUE_ADDRESS` | `SecondaryTradingVenue` | `contracts/remix/ISecondaryTradingVenueFull.sol` |
| `SYSTEM_EMERGENCY_CONTROLLER_ADDRESS` | `SystemEmergencyController` | `contracts/remix/ISystemEmergencyControllerFull.sol` |
| `SIGNED_ORDER_BOOK_ADDRESS` | `SignedOrderBook` | `contracts/remix/ISignedOrderBookFull.sol` |
| `MARKET_RISK_CONTROLS_ADDRESS` | `MarketRiskControls` | `contracts/remix/IMarketRiskControlsFull.sol` |
| `SETTLEMENT_ROUTER_ADDRESS` | `SettlementRouter` | `contracts/remix/ISettlementRouterFull.sol` |
| `MATCHING_ENGINE_ADDRESS` | `MatchingEngine` | `contracts/remix/IMatchingEngineFull.sol` |
| `STEAM_REVENUE_ANALYTICS_ADDRESS` | `SteamRevenueAnalytics` | `contracts/remix/ISteamRevenueAnalyticsFull.sol` |

## Current Sepolia Owner-Led Address Book

The current owner-led full-stack deployment recorded in `.env` and
`.env.example` is:

| Module | Address | Remix file |
| --- | --- | --- |
| `Settlement token (USDC)` | `0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238` | n/a |
| `SteamRevenueToken` | `0xAce6e66Eafd6754a6882E3CB4d6f44a3c10Ce8d7` | `contracts/remix/ISteamRevenueTokenFull.sol` |
| `PrimaryIssuancePool` | `0xEf6F4B02e64256B072addA01282ea83A151314fc` | `contracts/remix/IPrimaryIssuancePoolFull.sol` |
| `RevenueDistributor` | `0xb4bF09e0D004c23AD9901e66f00D0C71683E69e0` | `contracts/remix/IRevenueDistributorFull.sol` |
| `BuybackVault` | `0x776fD84305814b65E547C0916816289b4Cbf49Da` | `contracts/remix/IBuybackVaultFull.sol` |
| `TransferVenueRegistry` | `0x91d16cb1C02beC431162EC497D23903754A5913E` | `contracts/remix/ITransferVenueRegistryFull.sol` |
| `SecondaryTradingVenue` | `0x32Ba6df0D68E89e8F5a3F9d02E9CEE1b04e93dB0` | `contracts/remix/ISecondaryTradingVenueFull.sol` |
| `SystemEmergencyController` | `0x799a103d3BA26eF7263cf0f43Ae96f7e090aa96b` | `contracts/remix/ISystemEmergencyControllerFull.sol` |
| `SignedOrderBook` | `0x1bA4015D529f8c4Cf4C41ce22Cda419C70E83188` | `contracts/remix/ISignedOrderBookFull.sol` |
| `MarketRiskControls` | `0x59bF596530a6d3EC2A0eA06E53456592e2749101` | `contracts/remix/IMarketRiskControlsFull.sol` |
| `SettlementRouter` | `0x3B94c5a53eCBa9A2cD97CF75C7A4F3a711d1e7a2` | `contracts/remix/ISettlementRouterFull.sol` |
| `MatchingEngine` | `0x7582db0900cA5d94B9fA16077EA8a6BbA7388E46` | `contracts/remix/IMatchingEngineFull.sol` |
| `SteamRevenueAnalytics` | `0x1a25Df0157A8dA2f82B2b0B35Be07D7D633D1b37` | `contracts/remix/ISteamRevenueAnalyticsFull.sol` |

## What To Compile In Owner-Led Full-Stack Mode

If you are using the current owner-led full-stack deployment path, the
recommended approach is:

1. upload the whole `contracts/remix/` folder to Remix
2. compile only the 12 attach-target interface files listed below
3. use `At Address` with the already deployed full-stack addresses

Compile these interface files for the owner-led full-stack:

- `ISteamRevenueTokenFull.sol`
- `IPrimaryIssuancePoolFull.sol`
- `IRevenueDistributorFull.sol`
- `IBuybackVaultFull.sol`
- `ITransferVenueRegistryFull.sol`
- `ISecondaryTradingVenueFull.sol`
- `ISystemEmergencyControllerFull.sol`
- `ISignedOrderBookFull.sol`
- `IMarketRiskControlsFull.sol`
- `ISettlementRouterFull.sol`
- `IMatchingEngineFull.sol`
- `ISteamRevenueAnalyticsFull.sol`

These are the interfaces that match the 12 deployed modules in the owner-led
full-stack rollout.

## When The Other Remix Files Should Be Compiled

The remaining files in `contracts/remix/` exist for shared imports or for the
governed rollout path. They do not need to be compiled as standalone attach
targets during an owner-led full-stack demo.

Shared helper files:

- `IRemixCommon.sol`
- `IRemixSharedTypes.sol`

These should normally be uploaded because the main interface files import them,
but they are not contracts you attach to with `At Address`.

If the governed rollout is used later, the additional infrastructure mapping is:

| Deployment address label | Module | Remix file |
| --- | --- | --- |
| `TIMELOCK_ADDRESS` | `CoreTimelock` | `contracts/remix/ICoreTimelockFull.sol` |
| `ROLE_MANAGER_ADDRESS` | `RoleManager` | `contracts/remix/IRoleManagerFull.sol` |
| `MIGRATION_COORDINATOR_ADDRESS` | `MigrationCoordinator` | `contracts/remix/IMigrationCoordinatorFull.sol` |

Governed-only interface files to compile when those addresses exist:

- `ICoreTimelockFull.sol`
- `IRoleManagerFull.sol`
- `IMigrationCoordinatorFull.sol`

Compile those governed files only when:

- you deployed through the governed full-stack path, or
- you need to inspect timelock ownership, role assignments, or migration state
  in a later governed demonstration

## Coverage Note

This layer was derived from the current maintained source files in
`contracts/`, not from generated artefacts or an older manually reduced list.
It is intended to expose the latest externally relevant surface across:

- token and issuance actions,
- revenue reporting and deposit flows,
- holder claims and liquidation claims,
- buyback and redemption flows,
- distress, liquidation, and closure state,
- market, venue, and orderbook controls,
- governance, migration, and analytics visibility.
