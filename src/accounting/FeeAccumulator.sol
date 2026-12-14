// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title FeeMath
/// @notice Minimal floor/ceil WAD scaling helpers for defensive accumulator accounting.
library FeeMath {
    uint256 internal constant SCALE = 1e18;

    function mulDivDown(uint256 a, uint256 b, uint256 d) internal pure returns (uint256) {
        return (a * b) / d;
    }

    function mulDivUp(uint256 a, uint256 b, uint256 d) internal pure returns (uint256) {
        uint256 prod = a * b;
        return prod == 0 ? 0 : ((prod - 1) / d) + 1;
    }
}

/// @title VulnerableFeeAccumulator
/// @notice Sanitized anti-pattern: uses downward rounding (`mulDivDown`) when recording
///         `rewardDebt` for newly entered positions, which can cause aggregate liabilities
///         (`protocolAccrued + sum(claimable)`) to exceed held balance when `totalStake < 1e18`
///         divides `1e18` evenly (leaving 0 wei division remainder).
contract VulnerableFeeAccumulator {
    uint256 public totalStake;
    uint256 public accFeePerShare;
    uint256 public protocolAccrued;

    mapping(address => uint256) public stakeOf;
    mapping(address => uint256) public rewardDebt;
    mapping(address => uint256) public settled;

    function depositStake(address user, uint256 amount) external {
        _settle(user);
        stakeOf[user] += amount;
        totalStake += amount;
        // ANTI-PATTERN: floor rounding under-records debt for the new stake.
        rewardDebt[user] = FeeMath.mulDivDown(stakeOf[user], accFeePerShare, FeeMath.SCALE);
    }

    function distributeFee(uint256 userSlice, uint256 protocolSlice) external payable {
        require(msg.value == userSlice + protocolSlice, "VALUE_MISMATCH");
        require(totalStake > 0, "NO_STAKE");
        protocolAccrued += protocolSlice;
        accFeePerShare += FeeMath.mulDivDown(userSlice, FeeMath.SCALE, totalStake);
    }

    function claimable(address user) public view returns (uint256) {
        uint256 acc = FeeMath.mulDivDown(stakeOf[user], accFeePerShare, FeeMath.SCALE);
        uint256 pending = acc > rewardDebt[user] ? acc - rewardDebt[user] : 0;
        return settled[user] + pending;
    }

    function _settle(address user) internal {
        uint256 acc = FeeMath.mulDivDown(stakeOf[user], accFeePerShare, FeeMath.SCALE);
        if (acc > rewardDebt[user]) {
            settled[user] += acc - rewardDebt[user];
        }
        rewardDebt[user] = acc;
    }
}

/// @title DefensiveFeeAccumulator
/// @notice Defensive reference implementation: rounds `rewardDebt` UP (`mulDivUp`) on entry
///         and updates `rewardDebt` during settlement only when `acc > rewardDebt`, preserving
///         exact zero-deficit solvency across all sub-1e18 stake scales.
contract DefensiveFeeAccumulator {
    uint256 public totalStake;
    uint256 public accFeePerShare;
    uint256 public protocolAccrued;

    mapping(address => uint256) public stakeOf;
    mapping(address => uint256) public rewardDebt;
    mapping(address => uint256) public settled;

    function depositStake(address user, uint256 amount) external {
        _settle(user);
        stakeOf[user] += amount;
        totalStake += amount;
        // DEFENSIVE FIX: ceil rounding guarantees new stake never accrues unearned wei.
        rewardDebt[user] = FeeMath.mulDivUp(stakeOf[user], accFeePerShare, FeeMath.SCALE);
    }

    function distributeFee(uint256 userSlice, uint256 protocolSlice) external payable {
        require(msg.value == userSlice + protocolSlice, "VALUE_MISMATCH");
        require(totalStake > 0, "NO_STAKE");
        protocolAccrued += protocolSlice;
        accFeePerShare += FeeMath.mulDivDown(userSlice, FeeMath.SCALE, totalStake);
    }

    function claimable(address user) public view returns (uint256) {
        uint256 acc = FeeMath.mulDivDown(stakeOf[user], accFeePerShare, FeeMath.SCALE);
        uint256 pending = acc > rewardDebt[user] ? acc - rewardDebt[user] : 0;
        return settled[user] + pending;
    }

    function _settle(address user) internal {
        uint256 acc = FeeMath.mulDivDown(stakeOf[user], accFeePerShare, FeeMath.SCALE);
        if (acc > rewardDebt[user]) {
            settled[user] += acc - rewardDebt[user];
            rewardDebt[user] = acc;
        }
    }
}
