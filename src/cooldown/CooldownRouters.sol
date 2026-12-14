// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IAsyncUnstakeHandler, SingleRequestHandler, MergeableHandler} from "./AsyncUnstakeHandlers.sol";

/// @title VulnerableCooldownRouter
/// @notice Sanitized anti-pattern: unconditionally reuses the latest handler on same-block
///         or max-slot requests without checking whether the handler supports request extension.
contract VulnerableCooldownRouter {
    uint256 public constant MAX_ACTIVE_SLOTS = 70;
    uint256 public constant PUBLIC_SLOTS_CAP = 40;

    struct RequestSlot {
        uint64 unlockAt;
        IAsyncUnstakeHandler handler;
    }

    bool public immutable useSingleRequestHandler;
    mapping(address receiver => RequestSlot[]) public activeRequests;

    error ExternalSlotCapReached(address sender, address receiver);

    constructor(bool useSingleRequestHandler_) {
        useSingleRequestHandler = useSingleRequestHandler_;
    }

    function enqueueUnstake(address initialFrom, address receiver, uint256 amount) external {
        RequestSlot[] storage requests = activeRequests[receiver];
        uint256 count = requests.length;

        if (initialFrom != receiver && count >= PUBLIC_SLOTS_CAP) {
            revert ExternalSlotCapReached(initialFrom, receiver);
        }

        bool shouldReuse = false;
        if (count > 0) {
            // ANTI-PATTERN: assumes every handler can extend an active request.
            shouldReuse = count >= MAX_ACTIVE_SLOTS
                || requests[count - 1].handler.requestedAt() == block.timestamp;
        }

        IAsyncUnstakeHandler handler;
        if (shouldReuse) {
            handler = requests[count - 1].handler;
        } else {
            handler = _deployHandler(receiver);
        }

        uint256 unlockAt = handler.request(amount);

        if (shouldReuse) {
            requests[count - 1].unlockAt = uint64(unlockAt);
            return;
        }
        requests.push(RequestSlot(uint64(unlockAt), handler));
    }

    function activeRequestCount(address receiver) external view returns (uint256) {
        return activeRequests[receiver].length;
    }

    function _deployHandler(address receiver) internal returns (IAsyncUnstakeHandler handler) {
        handler = useSingleRequestHandler
            ? IAsyncUnstakeHandler(address(new SingleRequestHandler()))
            : IAsyncUnstakeHandler(address(new MergeableHandler()));
        handler.initialize(address(this), receiver);
    }
}

/// @title DefensiveCooldownRouter
/// @notice Defensive reference implementation: queries `canExtendRequest()` before reusing
///         an active handler and surfaces an explicit custom error when a non-extendable
///         queue reaches `MAX_ACTIVE_SLOTS`.
contract DefensiveCooldownRouter {
    uint256 public constant MAX_ACTIVE_SLOTS = 70;
    uint256 public constant PUBLIC_SLOTS_CAP = 40;

    struct RequestSlot {
        uint64 unlockAt;
        IAsyncUnstakeHandler handler;
    }

    bool public immutable useSingleRequestHandler;
    mapping(address receiver => RequestSlot[]) public activeRequests;

    error ExternalSlotCapReached(address sender, address receiver);
    error MaxActiveSlotsReached(address receiver);

    constructor(bool useSingleRequestHandler_) {
        useSingleRequestHandler = useSingleRequestHandler_;
    }

    function enqueueUnstake(address initialFrom, address receiver, uint256 amount) external {
        RequestSlot[] storage requests = activeRequests[receiver];
        uint256 count = requests.length;

        if (initialFrom != receiver && count >= PUBLIC_SLOTS_CAP) {
            revert ExternalSlotCapReached(initialFrom, receiver);
        }

        bool shouldReuse = false;
        if (count > 0) {
            IAsyncUnstakeHandler lastHandler = requests[count - 1].handler;
            bool canExtend = lastHandler.canExtendRequest();
            if (count >= MAX_ACTIVE_SLOTS && !canExtend) {
                revert MaxActiveSlotsReached(receiver);
            }
            shouldReuse = canExtend && (
                count >= MAX_ACTIVE_SLOTS
                || lastHandler.requestedAt() == block.timestamp
            );
        }

        IAsyncUnstakeHandler handler;
        if (shouldReuse) {
            handler = requests[count - 1].handler;
        } else {
            handler = _deployHandler(receiver);
        }

        uint256 unlockAt = handler.request(amount);

        if (shouldReuse) {
            requests[count - 1].unlockAt = uint64(unlockAt);
            return;
        }
        requests.push(RequestSlot(uint64(unlockAt), handler));
    }

    function activeRequestCount(address receiver) external view returns (uint256) {
        return activeRequests[receiver].length;
    }

    function _deployHandler(address receiver) internal returns (IAsyncUnstakeHandler handler) {
        handler = useSingleRequestHandler
            ? IAsyncUnstakeHandler(address(new SingleRequestHandler()))
            : IAsyncUnstakeHandler(address(new MergeableHandler()));
        handler.initialize(address(this), receiver);
    }
}
