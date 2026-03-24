# NFT Marketplace Upgradeable — Claude Instructions

## Project context

Foundry-based Solidity repo. Three ERC-721 building blocks (SimpleNFT, EnumerableNFT, RoyaltyNFT) each with a
proxy-ready upgradeable variant, plus an on-chain NFT marketplace. Stack: Solidity, Foundry, OpenZeppelin
Contracts + Contracts Upgradeable.

- Build/test: `forge build` / `forge test` — never Hardhat or Truffle
- Gas tracking: `forge snapshot` — run before and after any change that affects execution cost
- Deployment: `forge script script/DeployUpgradeable.s.sol`

## Active ruleset

The full ruleset lives in `rules/MASTER_RULESET.md`. Read it before starting work. Summary of what matters most:

### Upgradeable contracts (src/upgradeable/)

1. Every upgradeable implementation constructor must call `_disableInitializers()`.
2. Always inherit from `*Upgradeable` OZ variants — never mix in non-upgradeable base contracts.
3. Storage layout must remain append-only across versions; never remove or reorder state variables.

### Security gates (run before every release)

```bash
# SBOM
syft packages . -o spdx-json=sbom.spdx.json

# Vulnerability scan — fails on HIGH/CRITICAL
trivy fs --severity HIGH,CRITICAL --exit-code 1 --no-ansi --progress=plain .
```

### Audit documentation

Generate `TESTING_AND_AUDIT.md` after any major contract change:

```bash
forge test -vvv > test_output.txt
# Then update TESTING_AND_AUDIT.md with test results and manual security review notes
```

### Shell scripts

All scripts under `scripts/` and `rules/checks/` must start with `set -euo pipefail` and print
`[[CLINE:DONE]] <step>` on success.

## Self-updating rules

When a fix is discovered after ≥2 failed attempts, follow the workflow in `rules/README.md`:
document in `rules/LESSONS_LEARNED.md`, promote to a rule in the correct `rules/sections/*.md`, and rebuild with `make rules:build`.
