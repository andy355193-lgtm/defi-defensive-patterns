// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IGasQuoteOracle
/// @notice Reference linear gas-quote oracle for cross-chain messaging tests.
interface IGasQuoteOracle {
    function quoteGasPayment(uint32 destinationDomain, uint256 gasLimit) external view returns (uint256);
}

/// @title IRemoteTokenBridge
/// @notice Reference cross-chain token bridge interface taking native fee in `msg.value`
///         and destination execution gas limit in `_gasLimit`.
interface IRemoteTokenBridge {
    function gasOracle() external view returns (address);
    function transferRemote(
        uint32 destinationDomain,
        bytes32 recipient,
        uint256 amount,
        uint256 destinationGasLimit
    ) external payable;
}

/// @title LinearGasOracle
/// @notice Linear per-gas oracle (10 gwei/gas) so gas-limit mismatches are never masked
///         by constant-return mocks.
contract LinearGasOracle is IGasQuoteOracle {
    uint256 public constant GAS_PRICE = 10 gwei;

    function quoteGasPayment(uint32, uint256 gasLimit) external pure override returns (uint256) {
        return gasLimit * GAS_PRICE;
    }
}

/// @title OverheadTokenBridge
/// @notice Reference bridge adding a fixed router gas overhead (`ROUTER_OVERHEAD = 100_000`)
///         to `_gasLimit` when validating the attached native gas fee.
contract OverheadTokenBridge is IRemoteTokenBridge {
    uint256 public constant ROUTER_OVERHEAD = 100_000;
    address public immutable override gasOracle;

    uint256 public lastForwardedGasLimit;
    uint256 public lastFeePaid;
    uint256 public lastRequiredFee;

    error InsufficientBridgeGasPayment(uint256 paid, uint256 required);

    constructor(address gasOracle_) {
        gasOracle = gasOracle_;
    }

    function transferRemote(
        uint32 destinationDomain,
        bytes32,
        uint256,
        uint256 destinationGasLimit
    ) external payable override {
        uint256 required = IGasQuoteOracle(gasOracle).quoteGasPayment(
            destinationDomain, ROUTER_OVERHEAD + destinationGasLimit
        );
        if (msg.value < required) {
            revert InsufficientBridgeGasPayment(msg.value, required);
        }

        lastForwardedGasLimit = destinationGasLimit;
        lastFeePaid = msg.value;
        lastRequiredFee = required;
    }
}

/// @title VulnerableBridgeDispatcher
/// @notice Sanitized anti-pattern: quotes `BASE_GAS_OVERHEAD + configuredGasCost` in wei,
///         confusingly names the wei variable `gasLimit`, refunds excess `msg.value`, and
///         hardcodes `BASE_GAS_OVERHEAD` as the destination gas argument in `transferRemote`.
contract VulnerableBridgeDispatcher {
    uint256 public constant BASE_GAS_OVERHEAD = 100_000;

    address public immutable bridge;
    uint32 public immutable destinationDomain;
    uint256 public configuredGasCost;

    error InsufficientGasPayment();
    error RefundFailed();

    constructor(address bridge_, uint32 destinationDomain_, uint256 initialGasCost_) {
        bridge = bridge_;
        destinationDomain = destinationDomain_;
        configuredGasCost = initialGasCost_;
    }

    function setConfiguredGasCost(uint256 newGasCost) external {
        configuredGasCost = newGasCost;
    }

    function dispatch(bytes32 recipient, uint256 amount) external payable {
        IGasQuoteOracle oracle = IGasQuoteOracle(IRemoteTokenBridge(bridge).gasOracle());
        uint256 gasLimit = oracle.quoteGasPayment(destinationDomain, BASE_GAS_OVERHEAD + configuredGasCost);
        if (msg.value < gasLimit) revert InsufficientGasPayment();

        // ANTI-PATTERN: passes wei fee as msg.value but hardcodes BASE_GAS_OVERHEAD as gas units.
        IRemoteTokenBridge(bridge).transferRemote{value: gasLimit}(
            destinationDomain, recipient, amount, BASE_GAS_OVERHEAD
        );

        if (msg.value > gasLimit) {
            (bool ok,) = payable(msg.sender).call{value: msg.value - gasLimit}("");
            if (!ok) revert RefundFailed();
        }
    }
}

/// @title DefensiveBridgeDispatcher
/// @notice Defensive reference implementation: separates `gasPayment` (wei) from
///         `destinationGasLimit` (gas units) so quote and bridge execution remain 1-for-1 aligned.
contract DefensiveBridgeDispatcher {
    uint256 public constant BASE_GAS_OVERHEAD = 100_000;

    address public immutable bridge;
    uint32 public immutable destinationDomain;
    uint256 public configuredGasCost;

    error InsufficientGasPayment();
    error RefundFailed();

    constructor(address bridge_, uint32 destinationDomain_, uint256 initialGasCost_) {
        bridge = bridge_;
        destinationDomain = destinationDomain_;
        configuredGasCost = initialGasCost_;
    }

    function setConfiguredGasCost(uint256 newGasCost) external {
        configuredGasCost = newGasCost;
    }

    function dispatch(bytes32 recipient, uint256 amount) external payable {
        IGasQuoteOracle oracle = IGasQuoteOracle(IRemoteTokenBridge(bridge).gasOracle());
        uint256 destinationGasLimit = configuredGasCost;
        uint256 gasPayment = oracle.quoteGasPayment(destinationDomain, BASE_GAS_OVERHEAD + destinationGasLimit);
        if (msg.value < gasPayment) revert InsufficientGasPayment();

        IRemoteTokenBridge(bridge).transferRemote{value: gasPayment}(
            destinationDomain, recipient, amount, destinationGasLimit
        );

        if (msg.value > gasPayment) {
            (bool ok,) = payable(msg.sender).call{value: msg.value - gasPayment}("");
            if (!ok) revert RefundFailed();
        }
    }
}
