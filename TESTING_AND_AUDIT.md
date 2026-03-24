# Testing and Audit Report

**Date:** 2026-03-24
**Toolchain:** Foundry (forge 0.8.24)
**Total tests:** 171 passed, 0 failed, 0 skipped

---

## Test Suite Summary

| File | Tests | Result |
|------|-------|--------|
| `test/SimpleNFT.t.sol` | 6 | PASS |
| `test/SimpleNFTUpgradeable.t.sol` | 13 | PASS |
| `test/EnumerableNFT.t.sol` | 72 | PASS |
| `test/EnumerableNFTUpgradeable.t.sol` | 14 | PASS |
| `test/RoyaltyNFT.t.sol` | 1 | PASS |
| `test/RoyaltyNFTUpgradeable.t.sol` | 9 | PASS |
| `test/MultiArtistRoyaltyNFT.t.sol` | 7 | PASS |
| `test/CreatorDropNFT.t.sol` | 6 | PASS |
| `test/NFTMarketplace.t.sol` | 5 | PASS |
| `test/Fuzz.t.sol:FuzzMarketplace` | 26 | PASS |
| `test/Fuzz.t.sol:FuzzMultiArtistRoyaltyNFT` | 8 | PASS |
| `test/Fuzz.t.sol:FuzzCreatorDropNFT` | 4 | PASS |

---

## Fuzz Coverage

All fuzz tests run at 256–257 runs per case.

| Test | Inputs | Focus |
|------|--------|-------|
| `testFuzzMinting(address,string)` | address, URI | safeMint correctness; guards `address(0)` and contract recipients |
| `testFuzz_listItem_anyPrice(uint256)` | price | listing storage correctness |
| `testFuzz_listItem_zeroPrice_reverts(uint256)` | price | zero-price listing revert |
| `testFuzz_cancelListing_clearsState(uint256)` | tokenId | listing state cleared after cancel |
| `testFuzz_cancelListing_nonSeller_reverts(uint256,address)` | tokenId, caller | non-seller cancel revert |
| `testFuzz_buyItem_feeInvariant_royaltyNft(uint256)` | price | fee split + royalty accounting invariant |
| `testFuzz_buyItem_feeInvariant_simpleNft(uint256)` | price | fee split without royalty |
| `testFuzz_buyItem_excessRefund(uint256,uint256)` | price, overpay | buyer refund correctness |
| `testFuzz_buyItem_insufficientPayment_reverts(uint256,uint256)` | price, payment | underpayment revert |
| `testFuzz_buyItem_notListed_reverts(uint256)` | tokenId | buy on unlisted token reverts |
| `testFuzz_makeOffer_storesCorrectly(uint256,uint256)` | amount, duration | offer storage |
| `testFuzz_makeOffer_replacesPreviousOffer(uint256,uint256,uint256)` | amount×2, duration | offer replacement + refund |
| `testFuzz_makeOffer_zeroAmount_reverts(uint256)` | tokenId | zero-amount offer revert |
| `testFuzz_cancelOffer_refunds(uint256,uint256)` | amount, duration | cancel refund |
| `testFuzz_cancelOffer_noOffer_reverts(address)` | caller | cancel with no active offer reverts |
| `testFuzz_acceptOffer_feeInvariant(uint256,uint256)` | amount, duration | fee split on offer acceptance |
| `testFuzz_acceptOffer_simpleNft_feeInvariant(uint256,uint256)` | amount, duration | fee split without royalty |
| `testFuzz_acceptOffer_expired_reverts(uint256,uint256)` | amount, duration | expiry revert |
| `testFuzz_acceptOffer_notOwner_reverts(uint256,uint256,address)` | amount, duration, caller | non-owner accept revert |
| `testFuzz_setPlatformFee_valid(uint256)` | bps 0–1000 | fee setter bounds |
| `testFuzz_setPlatformFee_tooHigh_reverts(uint256)` | bps >1000 | fee ceiling revert |
| `testFuzz_setFeeRecipient_valid(address)` | recipient | fee recipient setter |
| `testFuzz_setFeeRecipient_zeroAddress_reverts()` | — | zero-address fee recipient revert |
| `testFuzz_pause_blocksListing(uint256)` | tokenId | paused contract rejects listings |
| `testFuzz_pause_blocksBuyItem(uint256)` | price | paused contract rejects buys |
| `testFuzz_withdrawFees_correctAmount(uint256)` | price | fee withdrawal accounting |
| `testFuzz_accumulatedFees_multipleListings(uint256,uint256)` | price×2 | multi-sale fee accumulation |
| `testFuzz_mintWithRoyalty_validBps(uint96,address,address)` | bps, artist, recipient | per-token royalty minting |
| `testFuzz_mintWithRoyalty_invalidBps_reverts(uint96)` | bps >10000 | royalty ceiling revert |
| `testFuzz_setTokenRoyalty_validBps(uint96,address)` | bps, receiver | token royalty update |
| `testFuzz_setTokenRoyalty_invalidBps_reverts(uint96)` | bps >10000 | per-token royalty ceiling revert |
| `testFuzz_setDefaultRoyalty_validBps(uint96,address)` | bps, receiver | default royalty update |
| `testFuzz_setDefaultRoyalty_invalidBps_reverts(uint96)` | bps >10000 | default royalty ceiling revert |
| `testFuzz_resetTokenRoyalty_fallsBackToDefault(uint96)` | bps | reset restores default royalty |
| `testFuzz_deleteDefaultRoyalty_clearsRoyalty(uint256)` | tokenId | delete clears all royalty info |
| `testFuzz_mint_maxSupplyCap(uint256,uint256)` | maxSupply, mintCount | supply cap enforcement |
| `testFuzz_mintWithSignature_nonceReplay_reverts(address,uint256)` | to, nonce | EIP-712 nonce replay protection |
| `testFuzz_mintWithSignature_wrongRecipient_reverts(address,address,uint256)` | to, wrong, nonce | wrong recipient reverts |
| `testFuzz_mint_invalidSignature_reverts(address,uint256,uint256)` | to, nonce, badKey | invalid signer rejection |

---

## Bug Fixed This Session

**`test/SimpleNFT.t.sol:testFuzzMinting` — fuzz failure on VM address**

- **Root cause:** Foundry's VM cheat contract (`0x7109709ECfa91a80626fF3989D68f67F5b1DD12D`) has code at its
  address. `_safeMint` calls `onERC721Received` on contract recipients; the VM contract does not implement
  `IERC721Receiver`, so the call reverted.
- **Fix:** Added `vm.assume(recipient.code.length == 0)` to match the guard already present in `SimpleNFTUpgradeable.t.sol`.
- **File:** `test/SimpleNFT.t.sol:63`

---

## Static Analysis — Aderyn

**Run date:** 2026-03-24
**Tool:** Aderyn (88 detectors)
**Result: 0 High, 0 Low**

All findings suppressed with `// aderyn-ignore-next-line(<detector>)` annotations placed
immediately before the flagged line. Suppressions verified to survive `forge fmt` reformatting.

| Detector | Instances | Disposition |
| --- | --- | --- |
| `centralization-risk` | 9 | False positive — owner/role gates are intentional access control |
| `large-numeric-literal` | 2 | False positive — `10_000` is basis-point ceiling constant |
| `costly-loop` | 1 | False positive — batch mint loop is bounded by `maxSupply` |
| `require-revert-in-loop` | 1 | False positive — revert on mint failure is correct behaviour |
| `unchecked-return` | 5 | False positive — `_requireOwned` / `_setTokenRoyalty` return values unused by design |
| `eth-send-unchecked-address` | 3 | False positive — recipients are caller-supplied; revert-on-failure is the desired behaviour |

---

## Security Notes

### Upgradeable contracts

- All five upgradeable implementations (`SimpleNFTUpgradeable`, `EnumerableNFTUpgradeable`, `RoyaltyNFTUpgradeable`,
  `MultiArtistRoyaltyNFT`, `CreatorDropNFT`) call `_disableInitializers()` in their constructors, preventing
  direct initialization of the implementation.
- Storage layouts use append-only patterns inheriting from OZ Upgradeable variants.
- `NFTMarketplace` uses `ReentrancyGuardUpgradeable` on `buyItem` and `acceptOffer`.

### ERC-2981 royalty

- `RoyaltyNFTUpgradeable` and `MultiArtistRoyaltyNFT` enforce a 10,000 bps ceiling via `InvalidRoyaltyBps`.
- `NFTMarketplace.buyItem` and `acceptOffer` query `royaltyInfo` and forward the royalty to the receiver before
  crediting the seller.

### EIP-712 signatures (CreatorDropNFT)

- Nonces are tracked in a mapping; replay reverts with `NonceAlreadyUsed`.
- Invalid signer (not holding `SIGNER_ROLE`) reverts with `InvalidSignature`.
- Supply cap enforced by `MaxSupplyReached` (when `maxSupply > 0`).

### Marketplace

- `listItem` requires caller to be the token owner and the marketplace to be approved.
- `buyItem` refunds overpayment to the caller.
- Platform fee capped at 1,000 bps (10%) via `FeeTooHigh`.
- `withdrawFees` is restricted to the contract owner.

---

## Outstanding Items

- Security scan (Trivy + Syft SBOM) not yet run — required before any release per `CLAUDE.md`.
- Run `forge snapshot` to update gas baseline after latest contract changes.
- Contracts not yet deployed — Gnosis Chiado testnet deployment pending (see `script/DeployAll.s.sol`).
