// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {TestBase} from "./utils/SystemTestBase.sol";

contract TimelockTarget {
    uint256 public storedValue;
    uint256 public secondaryValue;

    function setValue(uint256 newValue) external payable {
        storedValue = newValue;
    }

    function setSecondaryValue(uint256 newValue) external payable {
        secondaryValue = newValue;
    }
}

contract CoreTimelockTest is TestBase {
    address internal constant PROPOSER = address(0xA001);
    address internal constant EXECUTOR = address(0xA002);
    address internal constant CANCELLER = address(0xA003);
    address internal constant UNAUTHORISED = address(0xA099);

    CoreTimelock internal timelock;
    TimelockTarget internal target;

    function setUp() public {
        timelock = new CoreTimelock(address(this), 1 hours, PROPOSER, EXECUTOR, CANCELLER);
        target = new TimelockTarget();
    }

    function testQueueCancelAndExecuteLifecycle() public {
        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 42);
        bytes32 salt = keccak256("set-value-42");

        VM.prank(PROPOSER);
        bytes32 operationId = timelock.schedule(address(target), 0, data, salt);

        assertTrue(timelock.isOperationPending(operationId), "operation should be pending");

        VM.prank(CANCELLER);
        timelock.cancel(address(target), 0, data, salt);

        assertTrue(!timelock.isOperationPending(operationId), "operation should be cancelled");

        VM.prank(PROPOSER);
        timelock.schedule(address(target), 0, data, salt);

        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.execute(address(target), 0, data, salt);

        assertEq(target.storedValue(), 42, "timelock execution mismatch");
        assertTrue(timelock.isOperationExecuted(operationId), "operation should be executed");
    }

    function testDuplicateOperationAndUnauthorisedActorsAreRejected() public {
        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 7);
        bytes32 salt = keccak256("set-value-7");

        VM.prank(PROPOSER);
        timelock.schedule(address(target), 0, data, salt);

        VM.prank(PROPOSER);
        (bool duplicateScheduleSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.schedule.selector, address(target), 0, data, salt));
        assertTrue(!duplicateScheduleSuccess, "duplicate schedule should fail");

        VM.prank(UNAUTHORISED);
        (bool scheduleSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.schedule.selector, address(target), 0, data, salt));
        assertTrue(!scheduleSuccess, "unauthorised schedule should fail");

        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(UNAUTHORISED);
        (bool executeSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.execute.selector, address(target), 0, data, salt));
        assertTrue(!executeSuccess, "unauthorised execute should fail");

        VM.prank(UNAUTHORISED);
        (bool cancelSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.cancel.selector, address(target), 0, data, salt));
        assertTrue(!cancelSuccess, "unauthorised cancel should fail");
    }

    function testExpiredOperationCannotExecute() public {
        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 9);
        bytes32 salt = keccak256("stale-operation");

        VM.prank(PROPOSER);
        bytes32 operationId = timelock.schedule(address(target), 0, data, salt);

        VM.warp(block.timestamp + timelock.minDelay() + timelock.OPERATION_GRACE_PERIOD() + 1);

        assertTrue(timelock.isOperationExpired(operationId), "operation should be expired");
        assertTrue(!timelock.isOperationReady(operationId), "expired operation should not be ready");

        VM.prank(EXECUTOR);
        (bool executeSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.execute.selector, address(target), 0, data, salt));
        assertTrue(!executeSuccess, "expired operation should not execute");
    }

    function testDelayCanOnlyBeUpdatedByTimelockSelfCall() public {
        (bool directUpdateSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.updateDelay.selector, 2 hours));
        assertTrue(!directUpdateSuccess, "direct delay update should fail");

        bytes memory data = abi.encodeWithSelector(timelock.updateDelay.selector, 2 hours);
        bytes32 salt = keccak256("update-delay");

        VM.prank(PROPOSER);
        timelock.schedule(address(timelock), 0, data, salt);

        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.execute(address(timelock), 0, data, salt);

        assertEq(timelock.minDelay(), 2 hours, "delay update mismatch");
    }

    function testBatchOperationsCanBeScheduledExecutedAndCancelled() public {
        address[] memory targets = new address[](2);
        uint256[] memory values = new uint256[](2);
        bytes[] memory data = new bytes[](2);

        targets[0] = address(target);
        targets[1] = address(target);
        data[0] = abi.encodeWithSelector(target.setValue.selector, 55);
        data[1] = abi.encodeWithSelector(target.setSecondaryValue.selector, 77);

        bytes32 salt = keccak256("batch-operation");

        VM.prank(PROPOSER);
        bytes32 operationId = timelock.scheduleBatch(targets, values, data, salt);
        assertTrue(timelock.isOperationPending(operationId), "batch should be pending");

        VM.prank(CANCELLER);
        timelock.cancelBatch(targets, values, data, salt);
        assertTrue(!timelock.isOperationPending(operationId), "batch should be cancelled");

        VM.prank(PROPOSER);
        timelock.scheduleBatch(targets, values, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.executeBatch(targets, values, data, salt);

        assertEq(target.storedValue(), 55, "batch first action mismatch");
        assertEq(target.secondaryValue(), 77, "batch second action mismatch");
        assertTrue(timelock.isOperationExecuted(operationId), "batch should be executed");
    }

    function testRequeuedOperationsRemainIndependentWhenParametersChangeWhileAnotherIsPending() public {
        bytes32 sharedSalt = keccak256("shared-config-salt");
        bytes memory firstUpdate = abi.encodeWithSelector(target.setValue.selector, 21);
        bytes memory secondUpdate = abi.encodeWithSelector(target.setValue.selector, 84);

        VM.prank(PROPOSER);
        bytes32 firstOperationId = timelock.schedule(address(target), 0, firstUpdate, sharedSalt);
        VM.prank(PROPOSER);
        bytes32 secondOperationId = timelock.schedule(address(target), 0, secondUpdate, sharedSalt);

        assertTrue(firstOperationId != secondOperationId, "distinct payloads should hash to distinct operations");
        assertTrue(timelock.isOperationPending(firstOperationId), "first operation should be pending");
        assertTrue(timelock.isOperationPending(secondOperationId), "second operation should be pending");

        VM.prank(CANCELLER);
        timelock.cancel(address(target), 0, firstUpdate, sharedSalt);

        assertTrue(!timelock.isOperationPending(firstOperationId), "cancel should clear first operation only");
        assertTrue(timelock.isOperationPending(secondOperationId), "second operation should remain pending");

        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.execute(address(target), 0, secondUpdate, sharedSalt);
        assertEq(target.storedValue(), 84, "latest queued parameter change should execute");

        VM.prank(EXECUTOR);
        (bool cancelledExecuteSuccess,) = address(timelock).call(
            abi.encodeWithSelector(timelock.execute.selector, address(target), 0, firstUpdate, sharedSalt)
        );
        assertTrue(!cancelledExecuteSuccess, "cancelled sibling operation should not execute");
    }

    function testCancelAndExecuteRaceResolveToSingleTerminalState() public {
        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 123);
        bytes32 salt = keccak256("cancel-execute-race");

        VM.prank(PROPOSER);
        bytes32 operationId = timelock.schedule(address(target), 0, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(CANCELLER);
        timelock.cancel(address(target), 0, data, salt);

        assertTrue(!timelock.isOperationPending(operationId), "cancel should remove pending operation");
        assertTrue(!timelock.isOperationExecuted(operationId), "cancelled operation should not be marked executed");

        VM.prank(EXECUTOR);
        (bool executeAfterCancelSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.execute.selector, address(target), 0, data, salt));
        assertTrue(!executeAfterCancelSuccess, "execute after cancel should fail");

        VM.prank(PROPOSER);
        operationId = timelock.schedule(address(target), 0, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.execute(address(target), 0, data, salt);
        assertTrue(timelock.isOperationExecuted(operationId), "executed operation should be terminal");

        VM.prank(CANCELLER);
        (bool cancelAfterExecuteSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.cancel.selector, address(target), 0, data, salt));
        assertTrue(!cancelAfterExecuteSuccess, "cancel after execute should fail");
    }

    function testOwnerBypassCanBePermanentlyDisabled() public {
        timelock.disableOwnerBypass();
        assertTrue(timelock.ownerBypassDisabled(), "owner bypass should be disabled");

        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 111);
        bytes32 salt = keccak256("owner-bypass-disabled");

        (bool ownerScheduleSuccess,) =
            address(timelock).call(abi.encodeWithSelector(timelock.schedule.selector, address(target), 0, data, salt));
        assertTrue(!ownerScheduleSuccess, "owner fallback should no longer schedule");

        timelock.setProposer(address(this), true);
        timelock.setExecutor(address(this), true);

        timelock.schedule(address(target), 0, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());
        timelock.execute(address(target), 0, data, salt);

        assertEq(target.storedValue(), 111, "role-based execution should still work");
    }

    function testOperationStateEnumCoversFullLifecycle() public {
        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 200);
        bytes32 salt = keccak256("state-lifecycle");

        bytes32 operationId = timelock.hashOperation(address(target), 0, data, salt);

        // Unknown before scheduling
        assertEq(
            uint256(timelock.operationState(operationId)),
            uint256(CoreTimelock.OperationState.Unknown),
            "unscheduled operation should be Unknown"
        );

        VM.prank(PROPOSER);
        timelock.schedule(address(target), 0, data, salt);

        // Pending immediately after scheduling (delay not elapsed)
        assertEq(
            uint256(timelock.operationState(operationId)),
            uint256(CoreTimelock.OperationState.Pending),
            "freshly scheduled operation should be Pending"
        );

        // operationScheduleInfo should reflect timing
        (uint256 executeAfter, uint256 expiresAfter, CoreTimelock.OperationState infoState) =
            timelock.operationScheduleInfo(operationId);
        assertEq(executeAfter, block.timestamp + timelock.minDelay(), "executeAfter mismatch");
        assertEq(expiresAfter, executeAfter + timelock.OPERATION_GRACE_PERIOD(), "expiresAfter mismatch");
        assertEq(uint256(infoState), uint256(CoreTimelock.OperationState.Pending), "info state should be Pending");

        // Ready after delay elapses
        VM.warp(block.timestamp + timelock.minDelay());
        assertEq(
            uint256(timelock.operationState(operationId)),
            uint256(CoreTimelock.OperationState.Ready),
            "operation should be Ready after delay"
        );

        // Expired after grace period
        VM.warp(block.timestamp + timelock.OPERATION_GRACE_PERIOD() + 1);
        assertEq(
            uint256(timelock.operationState(operationId)),
            uint256(CoreTimelock.OperationState.Expired),
            "operation should be Expired after grace period"
        );

        // Cancel the expired op, reschedule, and execute to reach Executed state
        VM.prank(CANCELLER);
        timelock.cancel(address(target), 0, data, salt);
        assertEq(
            uint256(timelock.operationState(operationId)),
            uint256(CoreTimelock.OperationState.Unknown),
            "cancelled operation should return to Unknown"
        );

        VM.prank(PROPOSER);
        timelock.schedule(address(target), 0, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.execute(address(target), 0, data, salt);
        assertEq(
            uint256(timelock.operationState(operationId)),
            uint256(CoreTimelock.OperationState.Executed),
            "executed operation should be Executed"
        );

        // scheduleInfo for executed operation should report zero timing
        (uint256 execAfter2,,) = timelock.operationScheduleInfo(operationId);
        assertEq(execAfter2, 0, "executed operation executeAfter should be zero");
    }

    function testScheduleWithLabelAttachesMetadataToOperation() public {
        bytes memory data = abi.encodeWithSelector(target.setValue.selector, 300);
        bytes32 salt = keccak256("labelled-op");
        string memory label = "SIP-042: Update oracle price feed threshold";

        VM.prank(PROPOSER);
        bytes32 operationId = timelock.scheduleWithLabel(address(target), 0, data, salt, label);

        assertTrue(timelock.isOperationPending(operationId), "labelled operation should be pending");
        assertEq(timelock.operationLabels(operationId), label, "label should be stored and retrievable");

        // Unlabelled schedule has empty label
        bytes32 salt2 = keccak256("unlabelled-op");
        VM.prank(PROPOSER);
        bytes32 opId2 = timelock.schedule(address(target), 0, data, salt2);
        assertEq(timelock.operationLabels(opId2), "", "unlabelled operation should have empty label");

        // scheduleBatchWithLabel
        address[] memory targets = new address[](1);
        uint256[] memory values = new uint256[](1);
        bytes[] memory datas = new bytes[](1);
        targets[0] = address(target);
        datas[0] = data;
        bytes32 batchSalt = keccak256("labelled-batch");
        string memory batchLabel = "SIP-043: Batch config update";

        VM.prank(PROPOSER);
        bytes32 batchOpId = timelock.scheduleBatchWithLabel(targets, values, datas, batchSalt, batchLabel);
        assertEq(timelock.operationLabels(batchOpId), batchLabel, "batch label should be stored");

        // Labelled operations execute normally through the standard execute path
        VM.warp(block.timestamp + timelock.minDelay());
        VM.prank(EXECUTOR);
        timelock.execute(address(target), 0, data, salt);
        assertEq(target.storedValue(), 300, "labelled operation should execute normally");
    }

    function testGovernanceGatedRoleRotationRequiresTimelockSelfCall() public {
        address newProposer = address(0xB001);
        address newExecutor = address(0xB002);
        address newCanceller = address(0xB003);

        // Direct calls to govUpdate* must fail (not self-call)
        (bool directProposerSuccess,) = address(timelock).call(
            abi.encodeWithSelector(timelock.govUpdateProposer.selector, newProposer, true)
        );
        assertTrue(!directProposerSuccess, "direct govUpdateProposer should fail");

        (bool directExecutorSuccess,) = address(timelock).call(
            abi.encodeWithSelector(timelock.govUpdateExecutor.selector, newExecutor, true)
        );
        assertTrue(!directExecutorSuccess, "direct govUpdateExecutor should fail");

        (bool directCancellerSuccess,) = address(timelock).call(
            abi.encodeWithSelector(timelock.govUpdateCanceller.selector, newCanceller, true)
        );
        assertTrue(!directCancellerSuccess, "direct govUpdateCanceller should fail");

        // Queue a govUpdateProposer call through the timelock itself
        bytes memory addProposerData = abi.encodeWithSelector(timelock.govUpdateProposer.selector, newProposer, true);
        bytes32 salt = keccak256("gov-role-rotation-proposer");

        VM.prank(PROPOSER);
        timelock.schedule(address(timelock), 0, addProposerData, salt);
        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.execute(address(timelock), 0, addProposerData, salt);

        assertTrue(timelock.proposers(newProposer), "new proposer should be enabled after governance rotation");

        // Queue govUpdateExecutor and govUpdateCanceller in a batch
        address[] memory targets = new address[](2);
        uint256[] memory values = new uint256[](2);
        bytes[] memory datas = new bytes[](2);
        targets[0] = address(timelock);
        targets[1] = address(timelock);
        datas[0] = abi.encodeWithSelector(timelock.govUpdateExecutor.selector, newExecutor, true);
        datas[1] = abi.encodeWithSelector(timelock.govUpdateCanceller.selector, newCanceller, true);
        bytes32 batchSalt = keccak256("gov-role-rotation-batch");

        VM.prank(PROPOSER);
        timelock.scheduleBatch(targets, values, datas, batchSalt);
        VM.warp(block.timestamp + timelock.minDelay());

        VM.prank(EXECUTOR);
        timelock.executeBatch(targets, values, datas, batchSalt);

        assertTrue(timelock.executors(newExecutor), "new executor should be enabled after batch governance rotation");
        assertTrue(timelock.cancellers(newCanceller), "new canceller should be enabled after batch governance rotation");

        // The new proposer can now schedule operations
        bytes memory testData = abi.encodeWithSelector(target.setValue.selector, 999);
        bytes32 testSalt = keccak256("new-proposer-test");
        VM.prank(newProposer);
        timelock.schedule(address(target), 0, testData, testSalt);
        assertTrue(
            timelock.isOperationPending(timelock.hashOperation(address(target), 0, testData, testSalt)),
            "new proposer should be able to schedule"
        );
    }
}
