# Responsible Disclosure & Sanitization Policy

This repository exists strictly for **defensive smart-contract education, regression testing, and invariant verification**.

## Core Principles

1. **No Uncoordinated Disclosure of Live Vulnerabilities**:
   - No live protocol names, proprietary source excerpts, deployed mainnet/testnet addresses, or actionable exploits targeting active systems are published in this repository.
   - Any security issue identified in a live open-source or deployed protocol during independent research is reported privately through official coordinated disclosure channels (e.g., GitHub Private Vulnerability Reporting, official bug bounty platforms, or designated security contacts) and withheld from public discussion until remediated.

2. **Clean-Room Abstraction**:
   - All `Vulnerable*` and `Defensive*` contracts under `src/` are minimal, clean-room MIT-licensed reference implementations created solely to demonstrate abstract vulnerability classes and verify defensive engineering patterns locally.

3. **Defensive Focus Only**:
   - Pull requests containing offensive exploit tooling, live RPC attack scripts, front-running bots, or unpatched third-party vulnerability details will be rejected immediately.
