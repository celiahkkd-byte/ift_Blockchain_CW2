// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IRemixSharedTypes {
    enum Side {
        SELL,
        BUY
    }

    struct MakerOrder {
        address maker;
        address authorizedTaker;
        address productToken;
        address settlementToken;
        uint256 totalTokenAmount;
        uint256 limitPrice;
        uint256 minFillAmount;
        uint256 expiry;
        uint256 nonce;
        uint256 maxFeeBps;
        Side side;
        bytes32 orderClass;
    }

    struct SettlementInstruction {
        address productTokenAddress;
        address settlementTokenAddress;
        address seller;
        address buyer;
        address productRecipient;
        address settlementRecipient;
        address feeRecipient;
        uint256 tokenAmount;
        uint256 grossSettlementAmount;
        uint256 sellerFeeAmount;
        uint256 buyerFeeAmount;
    }

    enum ReportHashAlgorithm {
        NONE,
        KECCAK256,
        SHA256
    }

    struct PeriodObligation {
        uint256 dueAt;
        uint256 minimumDepositAmount;
        bool transferComplianceRequired;
        bool venueComplianceRequired;
        bool reportFiled;
        bool depositSatisfied;
        bool transferComplianceAttested;
        bool venueComplianceAttested;
        uint256 reportedAt;
        uint256 depositedAmount;
        string periodLabel;
        string reportURI;
        bytes32 reportHash;
        ReportHashAlgorithm reportHashAlgorithm;
    }

    enum VenueKind {
        ORDERBOOK,
        AMM,
        OTHER
    }

    enum ProtocolState {
        Normal,
        Distress,
        Liquidation,
        Closed
    }

    enum DistressTrigger {
        None,
        ReserveCoverage,
        RevenueShortfall,
        ReportingDefault,
        CureFailure
    }

    enum OperationState {
        Unknown,
        Pending,
        Ready,
        Expired,
        Executed
    }

    enum ModuleLifecycleState {
        UNREGISTERED,
        REGISTERED_STANDBY,
        ACTIVE,
        DEPRECATED_PRE_CUTOFF,
        DEPRECATED_POST_CUTOFF,
        FINALIZED_LEGACY
    }

    enum ModuleOperationMode {
        NOT_AVAILABLE,
        LIVE,
        UNWIND_ONLY,
        RECONCILIATION_ONLY,
        HISTORICAL_ONLY
    }
}
