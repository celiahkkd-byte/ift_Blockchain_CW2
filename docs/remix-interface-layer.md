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

## How to Use in Remix

1. Import or open the relevant file from `contracts/remix/`.
2. Compile that interface file in Remix. The files only depend on
   `contracts/remix/IRemixCommon.sol` and `contracts/remix/IRemixSharedTypes.sol`.
3. In the Deploy & Run panel, use `At Address` / attach-to-address against the
   deployed contract you want to inspect.
4. Use the attached interface contract to read state or call the exposed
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
