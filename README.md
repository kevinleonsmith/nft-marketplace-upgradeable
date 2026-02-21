# NFT Marketplace Upgradeable – Foundry reference contracts

This repo packages three ERC‑721 building blocks you can mix and match while building a marketplace or minting backend: a simple metadata minter, an enumerable collection, and a royalty-enabled drop. Each contract is intentionally small, audited with Aderyn, and fully covered by Forge fuzz/unit tests, so you can use it as a starting point before adding proxies, marketplace hooks, or upgrade logic.

## Why this repo?
- **Upgradeable-ready architecture** – Contracts only depend on OpenZeppelin storage layouts, making them easy to wire into OZ upgradeable proxies or custom marketplace logic.
- **Three focused variants** – `SimpleNFT`, `EnumerableNFT`, and `RoyaltyNFT` demonstrate progressively more featureful ERC‑721 behavior (URI storage, enumeration, ERC‑2981 royalties).
- **QA artifacts included** – Gas snapshots, automated tests, and a generated Aderyn static-analysis report (`report.md`) make reviews faster.
- **Pure Foundry workflow** – Uses `forge-std`, bundled OpenZeppelin contracts, and ready-to-run tests so you can fork and iterate quickly.

## Repository layout

| Path | Purpose |
| --- | --- |
| `src/SimpleNFT.sol` | Minimal ERC‑721 with URI storage and owner-only minting. |
| `src/EnumerableNFT.sol` | Adds `ERC721Enumerable` for marketplaces that need token and owner indexing. |
| `src/RoyaltyNFT.sol` | Extends with ERC‑2981 royalties (default 5%) for marketplace fee distribution. |
| `test/*.t.sol` | Forge tests + fuzz cases that lock in minting, transfers, enumeration, and royalty behavior. |
| `.gas-snapshot` | Latest gas profile from `forge snapshot`. |
| `report.md` | Aderyn static-analysis summary (0 high severity findings). |
| `.github/workflows/test.yml` | CI job that runs `forge test` on push/PR. |

## Quick start

```bash
# 1. Install Foundry if you haven't
curl -L https://foundry.paradigm.xyz | bash
foundryup

# 2. Install dependencies and run the suite
forge install
forge test

# 3. Review gas costs or update snapshots
forge snapshot
```

Need deterministic wallets or RPC URLs? export `FOUNDRY_PROFILE`, `ETH_RPC_URL`, or other env vars as usual—this repo sticks to vanilla Foundry conventions.

## Contract variants

- **SimpleNFT** – clean ERC‑721 + `ERC721URIStorage`. Ideal for custodial minting or as the logic contract behind an upgradeable proxy.
- **EnumerableNFT** – adds `ERC721Enumerable` so off-chain services can page through owners and global indices.
- **RoyaltyNFT** – inherits `ERC2981` and sets a default 5% royalty to the deployer. Suitable when marketplaces honor on-chain royalty info.

All three expose a single `safeMint(address to, string memory uri)` function gated by `Ownable`. Swap in your access control, hooks, or upgrade pattern depending on your marketplace design.

## Testing & QA

```bash
forge test -vv
```

- `test/SimpleNFT.t.sol` exercises ownership checks, transfers, approvals, and fuzzes recipients/URIs.
- `test/EnumerableNFT.t.sol` includes bounded fuzz tests for token/owner enumeration consistency.
- `test/RoyaltyNFT.t.sol` validates ERC‑2981 royalty math.
- Static analysis: run `aderyn analyze .` (latest output saved in `report.md`).

## Deployment tips

These contracts are logic-only. If you plan to deploy them behind proxies:

1. Replace constructors with `initialize` functions following OZ upgradeable patterns.
2. Use `SimpleNFT` or `RoyaltyNFT` as logic contracts for beacon/proxy setups, depending on whether you need royalties.
3. For marketplaces that require total supply stats, swap in `EnumerableNFT` or extend `SimpleNFT` with ERC‑721A style supply tracking.

## Roadmap ideas

- Wire the contracts into a marketplace front-end or orderbook.
- Add role-based minting (`AccessControl`) or signatures for trustless creator drops.
- Extend `RoyaltyNFT` with per-token royalty overrides for multi-artist collections.

Pull requests are welcome—feel free to open an issue describing your use case or improvements!
