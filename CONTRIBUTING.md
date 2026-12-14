# Contributing

Contributions of **sanitized, defensive** smart-contract patterns and property-based Foundry tests are welcome.

## Submission Checklist

1. **Sanitization**: Confirm your PR contains zero live protocol names, zero mainnet/testnet addresses, and zero proprietary code copied from third-party repositories.
2. **Paired Reference Code**: Include both a minimal `Vulnerable*` reference demonstrating the class of bug and a `Defensive*` implementation demonstrating the fix.
3. **Regression + Fuzz Coverage**: Add Foundry tests proving (a) the failure mode in the anti-pattern, (b) the fix in the defensive reference, and (c) at least one fuzz test verifying the core invariant across randomized inputs.
4. **Local Verification**: Run `forge test -vv` locally and ensure all test suites pass with zero failures before opening a pull request.
