// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SettlementRouter} from "../contracts/SettlementRouter.sol";
import {MockStablecoin} from "../contracts/mocks/MockStablecoin.sol";
import {ERC20Base} from "../contracts/token/ERC20Base.sol";
import {Owned} from "../contracts/utils/Owned.sol";
import {TestBase} from "./utils/SystemTestBase.sol";

contract ShortTransferToken is ERC20Base, Owned {
    constructor(string memory tokenName, string memory tokenSymbol, uint8 tokenDecimals, address initialOwner)
        ERC20Base(tokenName, tokenSymbol, tokenDecimals)
        Owned(initialOwner)
    {}

    function mint(address recipient, uint256 amount) external onlyOwner {
        _mint(recipient, amount);
    }

    function transferFrom(address sender, address recipient, uint256 amount) public override returns (bool) {
        uint256 shortAmount = amount == 0 ? 0 : amount - 1;
        super.transferFrom(sender, recipient, shortAmount);
        return true;
    }
}

contract SettlementRouterTest is TestBase {
    address internal constant SELLER = address(0x3001);
    address internal constant BUYER = address(0x3002);
    address internal constant PRODUCT_RECIPIENT = address(0x3003);
    address internal constant SETTLEMENT_RECIPIENT = address(0x3004);
    address internal constant FEE_RECIPIENT = address(0x3005);
    address internal constant UNAUTHORISED = address(0x30FF);

    MockStablecoin internal productToken;
    MockStablecoin internal settlementToken;
    SettlementRouter internal router;

    function setUp() public {
        productToken = new MockStablecoin("Mock Product Token", "MPT", 18, address(this), 0);
        settlementToken = new MockStablecoin("Mock Settlement Token", "MST", 6, address(this), 0);
        router = new SettlementRouter(address(this));
        router.setMatchingEngine(address(this));

        productToken.mint(SELLER, 10_000 * 1e18);
        settlementToken.mint(BUYER, 1_000_000 * 1e6);

        VM.prank(SELLER);
        productToken.approve(address(router), type(uint256).max);
        VM.prank(BUYER);
        settlementToken.approve(address(router), type(uint256).max);
    }

    function testSettlementRouterMovesExactProductSettlementAndFeeAmounts() public {
        uint256 sellerSettlementBefore = settlementToken.balanceOf(SETTLEMENT_RECIPIENT);
        uint256 buyerSettlementBefore = settlementToken.balanceOf(BUYER);
        uint256 buyerProductBefore = productToken.balanceOf(PRODUCT_RECIPIENT);

        (uint256 sellerNetProceeds, uint256 buyerTotalOutflow) = router.settleMatchedOrder(
            SettlementRouter.SettlementInstruction({
                productTokenAddress: address(productToken),
                settlementTokenAddress: address(settlementToken),
                seller: SELLER,
                buyer: BUYER,
                productRecipient: PRODUCT_RECIPIENT,
                settlementRecipient: SETTLEMENT_RECIPIENT,
                feeRecipient: FEE_RECIPIENT,
                tokenAmount: 2_000 * 1e18,
                grossSettlementAmount: 3_600 * 1e6,
                sellerFeeAmount: 18 * 1e6,
                buyerFeeAmount: 36 * 1e6
            })
        );

        assertEq(sellerNetProceeds, 3_582 * 1e6, "seller net proceeds mismatch");
        assertEq(buyerTotalOutflow, 3_636 * 1e6, "buyer total outflow mismatch");
        assertEq(productToken.balanceOf(PRODUCT_RECIPIENT), buyerProductBefore + (2_000 * 1e18), "product routing mismatch");
        assertEq(
            settlementToken.balanceOf(SETTLEMENT_RECIPIENT),
            sellerSettlementBefore + (3_582 * 1e6),
            "settlement routing mismatch"
        );
        assertEq(settlementToken.balanceOf(FEE_RECIPIENT), 54 * 1e6, "fee routing mismatch");
        assertEq(settlementToken.balanceOf(BUYER), buyerSettlementBefore - (3_636 * 1e6), "buyer outflow mismatch");
    }

    function testOnlyMatchingEngineCanCallSettlementRouter() public {
        SettlementRouter.SettlementInstruction memory instruction = SettlementRouter.SettlementInstruction({
            productTokenAddress: address(productToken),
            settlementTokenAddress: address(settlementToken),
            seller: SELLER,
            buyer: BUYER,
            productRecipient: PRODUCT_RECIPIENT,
            settlementRecipient: SETTLEMENT_RECIPIENT,
            feeRecipient: FEE_RECIPIENT,
            tokenAmount: 100 * 1e18,
            grossSettlementAmount: 100 * 1e6,
            sellerFeeAmount: 0,
            buyerFeeAmount: 0
        });

        VM.prank(UNAUTHORISED);
        (bool success,) =
            address(router).call(abi.encodeWithSelector(router.settleMatchedOrder.selector, instruction));
        assertTrue(!success, "unauthorised caller should fail");
    }

    function testInsufficientApprovalsAndShortTransferTokensAreRejected() public {
        VM.prank(SELLER);
        productToken.approve(address(router), 0);

        SettlementRouter.SettlementInstruction memory instruction = SettlementRouter.SettlementInstruction({
            productTokenAddress: address(productToken),
            settlementTokenAddress: address(settlementToken),
            seller: SELLER,
            buyer: BUYER,
            productRecipient: PRODUCT_RECIPIENT,
            settlementRecipient: SETTLEMENT_RECIPIENT,
            feeRecipient: FEE_RECIPIENT,
            tokenAmount: 100 * 1e18,
            grossSettlementAmount: 100 * 1e6,
            sellerFeeAmount: 0,
            buyerFeeAmount: 0
        });

        (bool insufficientApprovalSuccess,) =
            address(router).call(abi.encodeWithSelector(router.settleMatchedOrder.selector, instruction));
        assertTrue(!insufficientApprovalSuccess, "insufficient approval should fail");

        ShortTransferToken shortSettlementToken = new ShortTransferToken("Short USD", "sUSD", 6, address(this));
        shortSettlementToken.mint(BUYER, 10_000 * 1e6);

        VM.prank(SELLER);
        productToken.approve(address(router), type(uint256).max);
        VM.prank(BUYER);
        shortSettlementToken.approve(address(router), type(uint256).max);

        SettlementRouter.SettlementInstruction memory shortTokenInstruction = SettlementRouter.SettlementInstruction({
            productTokenAddress: address(productToken),
            settlementTokenAddress: address(shortSettlementToken),
            seller: SELLER,
            buyer: BUYER,
            productRecipient: PRODUCT_RECIPIENT,
            settlementRecipient: SETTLEMENT_RECIPIENT,
            feeRecipient: FEE_RECIPIENT,
            tokenAmount: 100 * 1e18,
            grossSettlementAmount: 100 * 1e6,
            sellerFeeAmount: 0,
            buyerFeeAmount: 0
        });

        (bool shortTransferSuccess,) =
            address(router).call(abi.encodeWithSelector(router.settleMatchedOrder.selector, shortTokenInstruction));
        assertTrue(!shortTransferSuccess, "short transfer token should fail exact-settlement checks");
    }

    function testFeeRecipientMustBePresentWhenFeesAreCharged() public {
        SettlementRouter.SettlementInstruction memory instruction = SettlementRouter.SettlementInstruction({
            productTokenAddress: address(productToken),
            settlementTokenAddress: address(settlementToken),
            seller: SELLER,
            buyer: BUYER,
            productRecipient: PRODUCT_RECIPIENT,
            settlementRecipient: SETTLEMENT_RECIPIENT,
            feeRecipient: address(0),
            tokenAmount: 100 * 1e18,
            grossSettlementAmount: 100 * 1e6,
            sellerFeeAmount: 1 * 1e6,
            buyerFeeAmount: 1 * 1e6
        });

        (bool success,) = address(router).call(abi.encodeWithSelector(router.settleMatchedOrder.selector, instruction));
        assertTrue(!success, "missing fee recipient should fail");
    }
}
