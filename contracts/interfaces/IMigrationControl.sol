// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IRevenueDistributorMigrationControl {
    function setMigrationFreeze(bool depositsFrozen, bool claimsFrozen) external;
}

interface IRevenueDistributorMigrationState {
    function depositsFrozenForMigration() external view returns (bool);

    function claimsFrozenForMigration() external view returns (bool);
}

interface IBuybackVaultMigrationControl {
    function setMigrationFreeze(bool fundingFrozen, bool redemptionFrozen) external;
}

interface IBuybackVaultMigrationState {
    function fundingFrozenForMigration() external view returns (bool);

    function redemptionFrozenForMigration() external view returns (bool);
}

interface IPrimaryIssuancePoolMigrationControl {
    function setMigrationSaleClosed(bool closed) external;
}

interface IPrimaryIssuancePoolMigrationState {
    function saleClosed() external view returns (bool);

    function migrationSaleCloseLocked() external view returns (bool);
}

interface ISecondaryTradingVenueMigrationControl {
    function setMigrationMarketClosed(bool closed) external;
}

interface ISecondaryTradingVenueMigrationState {
    function marketClosed() external view returns (bool);

    function migrationMarketCloseLocked() external view returns (bool);
}

interface IMatchingEngineMigrationControl {
    function setMigrationMarketClosed(bool closed) external;
}

interface IMatchingEngineMigrationState {
    function marketClosed() external view returns (bool);

    function migrationMarketCloseLocked() external view returns (bool);
}
