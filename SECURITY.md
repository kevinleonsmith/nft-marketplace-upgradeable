# Security Policy

## Supported Versions

This project is currently in active development. Security updates will be provided for:

| Version | Supported          |
| ------- | ------------------ |
| main    | :white_check_mark: |

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues.**

Instead, please report security vulnerabilities by emailing the maintainers. Include:

1. **Description** of the vulnerability
2. **Steps to reproduce** the issue
3. **Potential impact** of the vulnerability
4. **Suggested fix** (if you have one)

### What to Expect

- **Acknowledgment** within 48 hours
- **Regular updates** on the progress of fixing the vulnerability
- **Credit** in the security advisory (if desired) once the issue is resolved

## Security Considerations

### Smart Contract Security

This project implements several security measures:

- **Reentrancy Protection**: `ReentrancyGuard` on marketplace functions
- **Access Control**: Owner-only minting, role-based access where appropriate
- **Initialization Guards**: `_disableInitializers()` in upgradeable implementations
- **Input Validation**: Checks for zero addresses, valid price ranges, etc.
- **ERC Standards Compliance**: Follows ERC-721, ERC-2981, EIP-712 specifications

### Known Limitations

1. **Upgradeable Contracts**: Storage layout must be maintained across upgrades
2. **Centralization**: Some functions require owner/admin privileges
3. **Oracle Dependence**: Signature-based minting relies on off-chain signers

### Best Practices for Deployers

1. **Test thoroughly** on testnets before mainnet deployment
2. **Audit contracts** before deploying significant value
3. **Use multi-sig wallets** for owner/admin roles
4. **Monitor contract events** for suspicious activity
5. **Have an emergency pause** mechanism ready
6. **Keep private keys secure** and never commit them to version control

### Testing & Auditing

- **171 tests** covering unit tests, fuzz tests, and integration tests
- **Static analysis** with Aderyn (see `report.md`)
- **Gas optimization** tracked via `.gas-snapshot`
- **Continuous Integration** via GitHub Actions

## Security Tools Used

- **Foundry**: For testing and development
- **Aderyn**: Static analysis (88 detectors, 0 high/low issues found)
- **Fuzz Testing**: 12,291+ randomized test runs across 48 fuzz tests

## Disclosure Policy

Once a vulnerability is fixed:

1. A security advisory will be published
2. Affected versions will be clearly documented
3. Upgrade paths will be provided
4. Credit will be given to the reporter (if desired)

## Additional Resources

- [OpenZeppelin Security Best Practices](https://docs.openzeppelin.com/contracts/)
- [Consensys Smart Contract Best Practices](https://consensys.github.io/smart-contract-best-practices/)
- [Trail of Bits Building Secure Contracts](https://github.com/crytic/building-secure-contracts)

---

Thank you for helping keep this project and its users safe!
