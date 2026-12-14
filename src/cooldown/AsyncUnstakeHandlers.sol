// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IAsyncUnstakeHandler
/// @notice Minimal defensive interface allowing a cooldown router to query whether
///         an active withdrawal handler supports extending/merging into an in-flight request.
interface IAsyncUnstakeHandler {
    function initialize(address router, address receiver) external;
    function request(uint256 amount) external returns (uint256 unlockAt);
    function finalize() external returns (uint256 settledAmount);
    function requestedAt() external view returns (uint256);
    function canExtendRequest() external view returns (bool);
}

/// @title SingleRequestHandler
/// @notice Reference handler modeling async withdrawal queues that track a single
///         active ticket per handler instance (cannot extend while `pending == true`).
contract SingleRequestHandler is IAsyncUnstakeHandler {
    address public router;
    address public receiver;
    bool public pending;
    uint256 public pendingAmount;
    uint256 public override requestedAt;
    uint256 public unlockTimestamp;

    uint256 public constant COOLDOWN_PERIOD = 3 days;

    error NotRouter();
    error AlreadyInitialized();
    error HasActiveRequest();
    error RequestStillLocked();

    function initialize(address router_, address receiver_) external override {
        if (router != address(0)) revert AlreadyInitialized();
        router = router_;
        receiver = receiver_;
    }

    function request(uint256 amount) external override returns (uint256 unlockAt) {
        if (msg.sender != router) revert NotRouter();
        if (pending) revert HasActiveRequest();

        pending = true;
        pendingAmount = amount;
        requestedAt = block.timestamp;
        unlockAt = block.timestamp + COOLDOWN_PERIOD;
        unlockTimestamp = unlockAt;
    }

    function finalize() external override returns (uint256 settledAmount) {
        if (msg.sender != router) revert NotRouter();
        if (!pending || block.timestamp < unlockTimestamp) revert RequestStillLocked();

        settledAmount = pendingAmount;
        pending = false;
        pendingAmount = 0;
    }

    /// @notice Explicitly signals to the router that an in-flight request cannot be extended.
    function canExtendRequest() external view override returns (bool) {
        return !pending;
    }
}

/// @title MergeableHandler
/// @notice Reference handler modeling cooldown queues that safely accumulate multiple
///         same-block or max-slot requests into a single handler instance.
contract MergeableHandler is IAsyncUnstakeHandler {
    address public router;
    address public receiver;
    uint256 public pendingAmount;
    uint256 public override requestedAt;
    uint256 public unlockTimestamp;

    uint256 public constant COOLDOWN_PERIOD = 7 days;

    error NotRouter();
    error AlreadyInitialized();
    error RequestStillLocked();

    function initialize(address router_, address receiver_) external override {
        if (router != address(0)) revert AlreadyInitialized();
        router = router_;
        receiver = receiver_;
    }

    function request(uint256 amount) external override returns (uint256 unlockAt) {
        if (msg.sender != router) revert NotRouter();

        pendingAmount += amount;
        requestedAt = block.timestamp;
        unlockAt = block.timestamp + COOLDOWN_PERIOD;
        unlockTimestamp = unlockAt;
    }

    function finalize() external override returns (uint256 settledAmount) {
        if (msg.sender != router) revert NotRouter();
        if (pendingAmount == 0 || block.timestamp < unlockTimestamp) revert RequestStillLocked();

        settledAmount = pendingAmount;
        pendingAmount = 0;
    }

    /// @notice Explicitly signals that merging additional requests is safe.
    function canExtendRequest() external pure override returns (bool) {
        return true;
    }
}
