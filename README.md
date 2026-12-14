# DeFi Defensive Patterns & Invariant Verification Lab

An open-source, **strictly defensive** Solidity reference library and Foundry regression/fuzzing benchmark cataloguing recurring DeFi smart-contract failure modes alongside minimal, verified defensive patches.

> **Responsible Disclosure & Sanitization Notice**: Every contract in this repository is a **clean-room, abstract, MIT-licensed reference implementation**. No live protocol names, proprietary codebases, mainnet contract addresses, or unpatched vulnerability exploits are included. See [DISCLOSURE_POLICY.md](./DISCLOSURE_POLICY.md) and [SECURITY.md](./SECURITY.md).

---

## Mission & Defensive Scope

Modern DeFi protocols frequently combine modular withdrawal queues, cross-chain messaging dispatchers, and precision-sensitive reward accumulators. Subtle mismatches at component boundaries can break liveness, waste gas, or violate accounting solvency invariants even when each individual module passes unit tests with simplified mocks.

This repository provides:
1. **Minimal Anti-Pattern vs. Defensive Reference Pairs**: Side-by-side Solidity implementations illustrating the exact root cause and a minimal, auditable fix.
2. **Zero-Dependency Foundry Regression & Fuzz Suites**: Reproducible tests (including 256-run property fuzzing) verifying that each defensive patch eliminates the failure mode while preserving intended behavior.
3. **Reusable Benchmarks for AI-Assisted Defensive Code Review**: Structured, self-contained Solidity test cases designed for evaluating automated patch generation, invariant verification, and static/dynamic security review workflows.

---

## Included Defensive Patterns

| Pattern Module | Anti-Pattern (`Vulnerable*`) | Defensive Reference (`Defensive*`) | Core Property Verified |
| :--- | :--- | :--- | :--- |
| **`src/cooldown/`** | Unconditional same-block / max-slot proxy reuse colliding with single-ticket async unstake handlers (`HasActiveRequest`) | Capability-aware routing via `IAsyncUnstakeHandler.canExtendRequest()` and explicit `MaxActiveSlotsReached` error | Same-block batches allocate distinct handlers for non-extendable queues while preserving slot merging for mergeable queues (`CooldownPatternTest`, 5 tests incl. fuzz) |
| **`src/bridge/`** | Quoting `BASE_GAS_OVERHEAD + configuredGasCost` in wei while hardcoding `BASE_GAS_OVERHEAD` as the destination gas argument in `transferRemote` | Separating `gasPayment` (wei) from `destinationGasLimit` (gas units) so quote and execution limit match 1-for-1 | Dynamic gas updates propagate verbatim to the bridge with zero fee/limit divergence (`BridgeDispatcherPatternTest`, 4 tests incl. fuzz) |
| **`src/accounting/`** | Downward rounding (`mulDivDown`) of `rewardDebt` on entry under sub-`1e18` stakes with zero division remainder, causing a solvency deficit | Upward rounding (`mulDivUp`) of `rewardDebt` on entry and guarded settlement (`acc > rewardDebt`) | Exact zero-deficit solvency (`protocolAccrued + sum(claimable) <= balance`) holds across all sub-`1e18` fuzz states (`FeeAccumulatorPatternTest`, 3 tests incl. fuzz) |

---

## Repository Structure

```text
defi-defensive-patterns/
├── .github/workflows/ci.yml              # Automated Foundry build + test CI
├── src/
│   ├── cooldown/
│   │   ├── AsyncUnstakeHandlers.sol      # IAsyncUnstakeHandler, SingleRequestHandler, MergeableHandler
│   │   └── CooldownRouters.sol           # VulnerableCooldownRouter vs. DefensiveCooldownRouter
│   ├── bridge/
│   │   └── BridgeDispatchers.sol         # LinearGasOracle, OverheadTokenBridge, Vulnerable vs. Defensive dispatchers
│   └── accounting/
│       └── FeeAccumulator.sol            # FeeMath, VulnerableFeeAccumulator vs. DefensiveFeeAccumulator
├── test/
│   ├── TestBase.sol                      # Zero-dependency Foundry Vm & assertion base
│   ├── CooldownPattern.t.sol             # Unit + fuzz tests for Pattern 1
│   ├── BridgeDispatcherPattern.t.sol     # Unit + fuzz tests for Pattern 2
│   └── FeeAccumulatorPattern.t.sol       # Unit + fuzz tests for Pattern 3
├── DISCLOSURE_POLICY.md                  # Coordinated vulnerability disclosure & sanitization rules
├── SECURITY.md                           # Security reporting guidelines
├── CONTRIBUTING.md                       # Maintainer review & PR verification standards
├── foundry.toml
└── LICENSE                               # MIT License
```

---

## Quickstart (Zero External Dependencies)

Requires [Foundry](https://book.getfoundry.sh/) (`forge`). No git submodules or npm packages are required.

```bash
forge test -vv
```

### Verified Baseline Output
```text
Ran 4 tests for test/BridgeDispatcherPattern.t.sol:BridgeDispatcherPatternTest
[PASS] testFuzz_Defensive_GasPaymentAlwaysMatchesRequired(uint256) (runs: 256)
[PASS] test_Defensive_LowAndHighGasConfig_ExactFeeParity()
[PASS] test_Vulnerable_ConfiguredGasCostIgnoredByHardcodedConstant()
[PASS] test_Vulnerable_GasCostBelowOverhead_RevertsEvenWithExcessMsgValue()
Suite result: ok. 4 passed; 0 failed; 0 skipped

Ran 3 tests for test/FeeAccumulatorPattern.t.sol:FeeAccumulatorPatternTest
[PASS] testFuzz_Defensive_NeverInsolventAcrossSubOneStakes(uint256,uint256,uint256,uint256) (runs: 256)
[PASS] test_Defensive_UpwardDebtRounding_PreservesZeroDeficitSolvency()
[PASS] test_Vulnerable_SubOneScaleExactDivision_CreatesSolvencyDeficit()
Suite result: ok. 3 passed; 0 failed; 0 skipped

Ran 5 tests for test/CooldownPattern.t.sol:CooldownPatternTest
[PASS] testFuzz_Defensive_SameBlockBatch_NeverCollides(uint8) (runs: 256)
[PASS] test_Defensive_MaxSlots70_RevertsWithExplicitCustomError()
[PASS] test_Defensive_MergeableHandler_StillMergesSameBlock()
[PASS] test_Defensive_SameBlockSingleRequestHandler_AllocatesDistinctHandlers()
[PASS] test_Vulnerable_SameBlockSingleRequestHandler_Reverts()
Suite result: ok. 5 passed; 0 failed; 0 skipped

Ran 3 test suites: 12 tests passed, 0 failed, 0 skipped (12 total tests)
```

---

## Defensive Roadmap

- Expand the library with additional sanitized DeFi invariant patterns (e.g., ERC-4626 siloed-withdrawal coverage floors, discrete oracle pricing alignment, and compliance transfer-guard burn-path safety).
- Add stateful Foundry invariant handlers (`StdInvariant`-style sequences) and automated regression checks for AI-assisted defensive patch verification workflows.

## License

Released under the [MIT License](./LICENSE) to maximize public benefit for smart-contract developers, auditors, and open-source maintainers.
