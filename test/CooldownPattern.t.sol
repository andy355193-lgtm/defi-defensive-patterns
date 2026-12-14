// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {TestBase} from "./TestBase.sol";
import {SingleRequestHandler} from "../src/cooldown/AsyncUnstakeHandlers.sol";
import {VulnerableCooldownRouter, DefensiveCooldownRouter} from "../src/cooldown/CooldownRouters.sol";

contract CooldownPatternTest is TestBase {
    address internal constant ALICE = address(0xA11CE);
    address internal constant BOB = address(0xB0B);

    function setUp() public {
        vm.warp(1_770_000_000);
    }

    function test_Vulnerable_SameBlockSingleRequestHandler_Reverts() public {
        VulnerableCooldownRouter router = new VulnerableCooldownRouter(true);

        router.enqueueUnstake(BOB, ALICE, 10 ether);
        vm.expectRevert(SingleRequestHandler.HasActiveRequest.selector);
        router.enqueueUnstake(ALICE, ALICE, 1_000 ether);
    }

    function test_Defensive_SameBlockSingleRequestHandler_AllocatesDistinctHandlers() public {
        DefensiveCooldownRouter router = new DefensiveCooldownRouter(true);

        router.enqueueUnstake(BOB, ALICE, 10 ether);
        router.enqueueUnstake(ALICE, ALICE, 1_000 ether);

        assertEq(router.activeRequestCount(ALICE), 2, "expected 2 distinct active requests");
    }

    function test_Defensive_MergeableHandler_StillMergesSameBlock() public {
        DefensiveCooldownRouter router = new DefensiveCooldownRouter(false);

        router.enqueueUnstake(ALICE, ALICE, 100 ether);
        router.enqueueUnstake(ALICE, ALICE, 200 ether);

        assertEq(router.activeRequestCount(ALICE), 1, "mergeable handler should keep 1 slot");
    }

    function test_Defensive_MaxSlots70_RevertsWithExplicitCustomError() public {
        DefensiveCooldownRouter router = new DefensiveCooldownRouter(true);

        for (uint256 i = 0; i < 70; i++) {
            vm.warp(block.timestamp + 12);
            router.enqueueUnstake(ALICE, ALICE, 1 ether);
        }
        assertEq(router.activeRequestCount(ALICE), 70, "should reach MAX_ACTIVE_SLOTS");

        vm.warp(block.timestamp + 12);
        vm.expectRevert(
            abi.encodeWithSelector(DefensiveCooldownRouter.MaxActiveSlotsReached.selector, ALICE)
        );
        router.enqueueUnstake(ALICE, ALICE, 1 ether);
    }

    function testFuzz_Defensive_SameBlockBatch_NeverCollides(uint8 batchSize) public {
        uint256 count = bound(batchSize, 2, 20);
        DefensiveCooldownRouter router = new DefensiveCooldownRouter(true);

        for (uint256 i = 0; i < count; i++) {
            router.enqueueUnstake(ALICE, ALICE, 1 ether + i);
        }
        assertEq(router.activeRequestCount(ALICE), count, "all same-block requests should allocate cleanly");
    }
}
