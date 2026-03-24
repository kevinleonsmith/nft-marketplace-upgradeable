# NFT Marketplace Upgradeable – Foundry reference contracts

This repo packages three ERC‑721 building blocks you can mix and match while building a marketplace or minting
backend: a simple metadata minter, an enumerable collection, and a royalty-enabled drop. Each contract ships in
**two flavours** — a standalone version and a proxy-ready **upgradeable** version that follows OpenZeppelin's
`Initializable` pattern — and is fully covered by Forge fuzz/unit tests.

## Why this repo?

- **Upgradeable-ready architecture** – Every contract has a matching `*Upgradeable` variant in
  `src/upgradeable/` that uses OZ `Initializable`, `_disableInitializers()`, and storage-compatible base
  contracts. Wire them into ERC‑1967 proxies, beacon proxies, or your own custom upgrade scheme.
- **Three focused variants** – `SimpleNFT`, `EnumerableNFT`, and `RoyaltyNFT` demonstrate progressively more
  featureful ERC‑721 behavior (URI storage, enumeration, ERC‑2981 royalties).
- **Proxy deployment examples** – `script/DeployUpgradeable.s.sol` demonstrates ERC‑1967 transparent proxy and
  beacon proxy deployments out of the box.
- **QA artifacts included** – Gas snapshots, automated tests, and a generated Aderyn static-analysis report
  (`report.md`) make reviews faster.
- **Pure Foundry workflow** – Uses `forge-std`, bundled OpenZeppelin contracts + OpenZeppelin Contracts
  Upgradeable, and ready-to-run tests so you can fork and iterate quickly.

## Repository layout

| Path | Purpose |
| --- | --- |
| `src/SimpleNFT.sol` | Minimal ERC‑721 with URI storage and owner-only minting. |
| `src/EnumerableNFT.sol` | Adds `ERC721Enumerable` for marketplaces that need token and owner indexing. |
| `src/RoyaltyNFT.sol` | Extends with ERC‑2981 royalties (default 5%) for marketplace fee distribution. |
| `src/upgradeable/SimpleNFTUpgradeable.sol` | Proxy-ready `SimpleNFT` — `initialize()` replaces the constructor. |
| `src/upgradeable/EnumerableNFTUpgradeable.sol` | Proxy-ready `EnumerableNFT` with supply tracking for marketplace indexing. |
| `src/upgradeable/RoyaltyNFTUpgradeable.sol` | Proxy-ready `RoyaltyNFT` — royalty receiver & bps are init params. |
| `src/upgradeable/NFTMarketplace.sol` | On-chain orderbook with `ReentrancyGuard`, ERC-2981 royalty payout, and offers. |
| `src/upgradeable/CreatorDropNFT.sol` | AccessControl role-based minting and EIP-712 signature trustless drop. |
| `src/upgradeable/MultiArtistRoyaltyNFT.sol` | Per-token royalty overrides for multi-artist collections. |
| `script/DeployUpgradeable.s.sol` | Forge script deploying all three behind ERC-1967 / beacon proxies. |
| `test/*.t.sol` | Forge tests + fuzz cases for both standalone and upgradeable contracts. |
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

Need deterministic wallets or RPC URLs? export `FOUNDRY_PROFILE`, `ETH_RPC_URL`, or other env vars as usual—
this repo sticks to vanilla Foundry conventions.

## Contract variants

### Standalone (constructor-based)

- **SimpleNFT** – clean ERC‑721 + `ERC721URIStorage`. Ideal for custodial minting or testing.
- **EnumerableNFT** – adds `ERC721Enumerable` so off-chain services can page through owners and global indices.
- **RoyaltyNFT** – inherits `ERC2981` and sets a default 5% royalty to the deployer.

### Upgradeable (initializer-based)

Each upgradeable variant:

1. Inherits from OZ `*Upgradeable` base contracts (storage-compatible).
2. Calls `_disableInitializers()` in the constructor to prevent implementation-level init.
3. Exposes an `initialize(...)` function (guarded by the `initializer` modifier) that replaces the constructor.

| Contract | `initialize` signature | Notes |
| --- | --- | --- |
| `SimpleNFTUpgradeable` | `initialize(address initialOwner)` | Drop-in logic contract for ERC‑1967 or beacon proxies. |
| `EnumerableNFTUpgradeable` | `initialize(address initialOwner)` | Use when your marketplace needs `totalSupply()` / `tokenByIndex()`. |
| `RoyaltyNFTUpgradeable` | `initialize(address initialOwner, address royaltyReceiver, uint96 royaltyBps)` | Royalty config is now a deploy-time parameter instead of hardcoded. |
| `CreatorDropNFT` | `initialize(address admin, string name, string symbol, uint256 maxSupply)` | Supports `AccessControl` and EIP-712 trustless signature minting. |
| `MultiArtistRoyaltyNFT` | `initialize(address initialOwner, address defaultReceiver, uint96 defaultBps)` | Allows per-token custom ERC-2981 royalty overrides. |
| `NFTMarketplace` | `initialize(address owner, address feeRecipient, uint256 feeBps)` | Feature-rich listing/bidding marketplace handling fee math internally. |

All expose a single `safeMint(address to, string memory uri)` function gated by `Ownable`. Swap in your access
control, hooks, or upgrade pattern depending on your marketplace design.

## Deployment

### Option A — ERC‑1967 Transparent Proxy (one-off instance)

```solidity
SimpleNFTUpgradeable impl = new SimpleNFTUpgradeable();
ERC1967Proxy proxy = new ERC1967Proxy(
    address(impl),
    abi.encodeCall(SimpleNFTUpgradeable.initialize, (deployer))
);
SimpleNFTUpgradeable nft = SimpleNFTUpgradeable(address(proxy));
```

### Option B — Beacon Proxy (many instances, single upgrade point)

```solidity
RoyaltyNFTUpgradeable impl = new RoyaltyNFTUpgradeable();
UpgradeableBeacon beacon = new UpgradeableBeacon(address(impl), deployer);
BeaconProxy proxy = new BeaconProxy(
    address(beacon),
    abi.encodeCall(RoyaltyNFTUpgradeable.initialize, (deployer, deployer, 500))
);
```

Upgrade all beacon proxies at once by calling `beacon.upgradeTo(newImpl)`.

See `script/DeployUpgradeable.s.sol` for the full deployment script.

## Testing & QA

```bash
forge test -vv
```

- `test/SimpleNFT.t.sol` – ownership, transfers, approvals, fuzz recipients/URIs.
- `test/EnumerableNFT.t.sol` – enumeration consistency, reentrancy, batch ops, invariants.
- `test/RoyaltyNFT.t.sol` – ERC‑2981 royalty math.
- `test/SimpleNFTUpgradeable.t.sol` – initialization guards, proxy/beacon deployment, fuzz minting.
- `test/EnumerableNFTUpgradeable.t.sol` – enumeration behind a proxy, independent beacon state.
- `test/RoyaltyNFTUpgradeable.t.sol` – royalty math with configurable rates, beacon deployment.
- Static analysis: run `aderyn analyze .` (latest output saved in `report.md`).

## Choosing the right variant

| Scenario | Contract |
| --- | --- |
| Quick custodial mint / testing | `SimpleNFT` |
| Single proxy, no royalties | `SimpleNFTUpgradeable` via ERC‑1967 |
| Multi-collection marketplace (shared upgrade) | `SimpleNFTUpgradeable` or `RoyaltyNFTUpgradeable` via beacon |
| Marketplace needs `totalSupply` / token indexing | `EnumerableNFTUpgradeable` |
| On-chain royalty enforcement (ERC‑2981) | `RoyaltyNFTUpgradeable` |
| Multi-artist collections with split/varying fees | `MultiArtistRoyaltyNFT` |
| Trustless user minting via off-chain signatures | `CreatorDropNFT` |
| Decentralized trading / on-chain orderbook | `NFTMarketplace` |

## Roadmap ideas

- Add UUPS upgrade support with `UUPSUpgradeable` for gas-efficient upgrades.
- Wire the contracts into a frontend application.

Pull requests are welcome—feel free to open an issue describing your use case or improvements!
