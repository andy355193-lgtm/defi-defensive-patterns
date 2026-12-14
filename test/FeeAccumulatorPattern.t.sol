// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {TestBase} from "./TestBase.sol";
import {VulnerableFeeAccumulator, DefensiveFeeAccumulator} from "../src/accounting/FeeAccumulator.sol";

contract FeeAccumulatorPatternTest is TestBase {
    address internal constant USER_A = address(0xA1);
    address internal constant USER_B1 = address(0xB1);
    address internal constant USER_B2 = address(0xB2);

    function setUp() public {
        vm.deal(address(this), 100 ether);
    }

    function test_Vulnerable_SubOneScaleExactDivision_CreatesSolvencyDeficit() public {
        VulnerableFeeAccumulator acc = new VulnerableFeeAccumulator();

        acc.depositStake(USER_A, 2e16);
        acc.distributeFee{value: 100_000_000_015_050}(2_000_000_000_301, 98_000_000_014_749);

        // Both B1 and B2 enter with 0.01 scale; mulDivDown floors debt by 0.5 wei each.
        acc.depositStake(USER_B1, 1e16);
        acc.depositStake(USER_B2, 1e16);

        acc.distributeFee{value: 2_000_000_000_202}(2_000_000_000_202, 0);

        uint256 totalLiabilities =
            acc.protocolAccrued() + acc.claimable(USER_A) + acc.claimable(USER_B1) + acc.claimable(USER_B2);

        // Demonstrates 1 wei solvency deficit in the vulnerable implementation.
        assertTrue(totalLiabilities > address(acc).balance, "vulnerable accumulator should exhibit deficit");
    }

    function test_Defensive_UpwardDebtRounding_PreservesZeroDeficitSolvency() public {
        DefensiveFeeAccumulator acc = new DefensiveFeeAccumulator();

        acc.depositStake(USER_A, 2e16);
        acc.distributeFee{value: 100_000_000_015_050}(2_000_000_000_301, 98_000_000_014_749);

        acc.depositStake(USER_B1, 1e16);
        acc.depositStake(USER_B2, 1e16);

        acc.distributeFee{value: 2_000_000_000_202}(2_000_000_000_202, 0);

        uint256 totalLiabilities =
            acc.protocolAccrued() + acc.claimable(USER_A) + acc.claimable(USER_B1) + acc.claimable(USER_B2);

        assertTrue(totalLiabilities <= address(acc).balance, "defensive accumulator must remain solvent");
    }

    function testFuzz_Defensive_NeverInsolventAcrossSubOneStakes(
        uint256 rawStakeA,
        uint256 rawStakeB,
        uint256 rawFee1,
        uint256 rawFee2
    ) public {
        uint256 stakeA = bound(rawStakeA, 1e15, 5e17);
        uint256 stakeB = bound(rawStakeB, 1e15, 5e17);
        uint256 fee1 = bound(rawFee1, 1, 1 ether);
        uint256 fee2 = bound(rawFee2, 1, 1 ether);

        DefensiveFeeAccumulator acc = new DefensiveFeeAccumulator();
        acc.depositStake(USER_A, stakeA);
        acc.distributeFee{value: fee1}(fee1, 0);

        acc.depositStake(USER_B1, stakeB);
        acc.depositStake(USER_B2, stakeB);
        acc.distributeFee{value: fee2}(fee2, 0);

        uint256 totalLiabilities =
            acc.protocolAccrued() + acc.claimable(USER_A) + acc.claimable(USER_B1) + acc.claimable(USER_B2);

        assertTrue(totalLiabilities <= address(acc).balance, "solvency invariant must hold for all fuzz inputs");
    }
}
