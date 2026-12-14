// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {TestBase} from "./TestBase.sol";
import {
    LinearGasOracle,
    OverheadTokenBridge,
    VulnerableBridgeDispatcher,
    DefensiveBridgeDispatcher
} from "../src/bridge/BridgeDispatchers.sol";

contract BridgeDispatcherPatternTest is TestBase {
    uint32 internal constant DEST_DOMAIN = 1001;
    address internal constant CALLER = address(0xCAFE);
    bytes32 internal constant RECIPIENT = bytes32(uint256(uint160(address(0xBEEF))));

    LinearGasOracle internal oracle;
    OverheadTokenBridge internal bridge;

    function setUp() public {
        oracle = new LinearGasOracle();
        bridge = new OverheadTokenBridge(address(oracle));
        vm.deal(CALLER, 100 ether);
    }

    function test_Vulnerable_GasCostBelowOverhead_RevertsEvenWithExcessMsgValue() public {
        VulnerableBridgeDispatcher dispatcher = new VulnerableBridgeDispatcher(address(bridge), DEST_DOMAIN, 50_000);

        uint256 paid = oracle.quoteGasPayment(DEST_DOMAIN, 150_000);
        uint256 required = oracle.quoteGasPayment(DEST_DOMAIN, 200_000);

        vm.prank(CALLER);
        vm.expectRevert(
            abi.encodeWithSelector(OverheadTokenBridge.InsufficientBridgeGasPayment.selector, paid, required)
        );
        dispatcher.dispatch{value: 5 ether}(RECIPIENT, 1_000 ether);
    }

    function test_Vulnerable_ConfiguredGasCostIgnoredByHardcodedConstant() public {
        VulnerableBridgeDispatcher dispatcher = new VulnerableBridgeDispatcher(address(bridge), DEST_DOMAIN, 250_000);

        uint256 quote = oracle.quoteGasPayment(DEST_DOMAIN, 350_000);
        vm.prank(CALLER);
        dispatcher.dispatch{value: quote}(RECIPIENT, 1_000 ether);

        // Hardcoded BASE_GAS_OVERHEAD (100,000) forwarded instead of 250,000; overpays 150,000 gas units.
        assertEq(bridge.lastForwardedGasLimit(), 100_000, "anti-pattern pins forwarded gas at 100k");
        assertEq(
            bridge.lastFeePaid() - bridge.lastRequiredFee(),
            oracle.quoteGasPayment(DEST_DOMAIN, 150_000),
            "expected fee/limit mismatch"
        );
    }

    function test_Defensive_LowAndHighGasConfig_ExactFeeParity() public {
        DefensiveBridgeDispatcher dispatcher = new DefensiveBridgeDispatcher(address(bridge), DEST_DOMAIN, 50_000);

        uint256 quote50k = oracle.quoteGasPayment(DEST_DOMAIN, 150_000);
        vm.prank(CALLER);
        dispatcher.dispatch{value: quote50k}(RECIPIENT, 1_000 ether);

        assertEq(bridge.lastForwardedGasLimit(), 50_000, "50k gas limit should be forwarded");
        assertEq(bridge.lastFeePaid(), bridge.lastRequiredFee(), "fee must match required 1-for-1");

        dispatcher.setConfiguredGasCost(250_000);
        uint256 quote250k = oracle.quoteGasPayment(DEST_DOMAIN, 350_000);
        vm.prank(CALLER);
        dispatcher.dispatch{value: quote250k}(RECIPIENT, 1_000 ether);

        assertEq(bridge.lastForwardedGasLimit(), 250_000, "250k gas limit should be forwarded");
        assertEq(bridge.lastFeePaid(), bridge.lastRequiredFee(), "fee must match required 1-for-1");
    }

    function testFuzz_Defensive_GasPaymentAlwaysMatchesRequired(uint256 rawGasCost) public {
        uint256 gasCost = bound(rawGasCost, 1, 2_000_000);
        DefensiveBridgeDispatcher dispatcher = new DefensiveBridgeDispatcher(address(bridge), DEST_DOMAIN, gasCost);

        uint256 quote = oracle.quoteGasPayment(DEST_DOMAIN, dispatcher.BASE_GAS_OVERHEAD() + gasCost);
        vm.prank(CALLER);
        dispatcher.dispatch{value: quote + 1 ether}(RECIPIENT, 100 ether);

        assertEq(bridge.lastForwardedGasLimit(), gasCost, "forwarded gas must equal configured gas");
        assertEq(bridge.lastFeePaid(), bridge.lastRequiredFee(), "zero fee/limit divergence");
    }
}
