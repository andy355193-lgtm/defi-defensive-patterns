# Security Policy

## Scope

This repository contains **sanitized educational anti-patterns (`Vulnerable*`)** alongside **defensive reference implementations (`Defensive*`)** under `src/`.

- Contracts prefixed with `Vulnerable*` are intentionally flawed minimal models used exclusively inside local Foundry regression tests to contrast against their `Defensive*` counterparts. **Do not deploy any contract from this repository directly to production without a full protocol-specific audit.**

## Reporting an Issue in a Defensive Reference Pattern

If you discover a flaw in any `Defensive*` reference implementation or test invariant:
1. Please open a GitHub issue (or private advisory if it relates to a broader ecosystem pattern) describing the broken invariant and a minimal local Foundry counterexample.
2. Do **not** include references to unpatched live protocols or mainnet addresses in public issues or pull requests.
