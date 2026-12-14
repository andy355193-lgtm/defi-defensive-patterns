// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Minimal zero-dependency Foundry Vm interface so `forge test` runs
///         out-of-the-box without requiring git submodules.
interface Vm {
    function warp(uint256 newTimestamp) external;
    function deal(address who, uint256 newBalance) external;
    function prank(address msgSender) external;
    function expectRevert(bytes4 revertData) external;
    function expectRevert(bytes calldata revertData) external;
}

abstract contract TestBase {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    error AssertionFailed(string message);

    function assertEq(uint256 a, uint256 b, string memory message) internal pure {
        if (a != b) revert AssertionFailed(message);
    }

    function assertTrue(bool condition, string memory message) internal pure {
        if (!condition) revert AssertionFailed(message);
    }

    function bound(uint256 x, uint256 minVal, uint256 maxVal) internal pure returns (uint256) {
        if (maxVal <= minVal) return minVal;
        return minVal + (x % (maxVal - minVal + 1));
    }
}
