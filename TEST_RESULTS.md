# NFT Marketplace Upgradeable — Test Results

## Summary

**Date**: 2026-03-22
**Compiler**: Solc 0.8.24
**EVM Version**: Cancun
**Test Framework**: Forge (Foundry)
**Aderyn Static Analysis**: 0 High, 0 Low

---

## Overall Results

| Test Suite | Tests | Passed | Failed | Skipped |
| ---------- | ----- | ------ | ------ | ------- |
| EnumerableNFT | 72 | 72 | 0 | 0 |
| EnumerableNFTUpgradeable | 14 | 14 | 0 | 0 |
| SimpleNFT | 6 | 6 | 0 | 0 |
| SimpleNFTUpgradeable | 13 | 13 | 0 | 0 |
| RoyaltyNFT | 1 | 1 | 0 | 0 |
| RoyaltyNFTUpgradeable | 9 | 9 | 0 | 0 |
| MultiArtistRoyaltyNFT | 7 | 7 | 0 | 0 |
| NFTMarketplace | 5 | 5 | 0 | 0 |
| CreatorDropNFT | 6 | 6 | 0 | 0 |
| FuzzMarketplace | 16 | 16 | 0 | 0 |
| FuzzMultiArtistRoyaltyNFT | 7 | 7 | 0 | 0 |
| FuzzCreatorDropNFT | 3 | 3 | 0 | 0 |
| **Total** | **159** | **159** | **0** | **0** |

---

## Suite Breakdown

### EnumerableNFT (72 tests)

The most comprehensive suite in the project. Covers the full ERC-721
enumerable lifecycle across 9 test categories.

| Category | Unit | Fuzz | Total |
| -------- | ---- | ---- | ----- |
| Enumeration | 2 | 6 | 8 |
| Transfers | 5 | 2 | 7 |
| Approvals | 9 | 2 | 11 |
| Access Control | 4 | 1 | 5 |
| Edge Cases | 12 | 0 | 12 |
| Interface Compliance | 7 | 1 | 8 |
| Reentrancy | 6 | 1 | 7 |
| Invariants | 5 | 2 | 7 |
| Batch Operations | 6 | 1 | 7 |
| **Total** | **55** | **17** | **72** |

**Fuzz runs**: 4,352 (256 per fuzz test x 17 tests)

Notable tests:

- `testReentrancyOnSafeTransfer` — confirms state update-before-callback
  pattern holds under attack
- `testInvariant_BalanceSumEqualsTotalSupply` — verifies global
  supply consistency
- `testBatchEnumerationAfterComplexOperations` — validates enumeration
  after non-sequential transfer patterns
- `testFuzz_EnumerationConsistency` — 256 runs across multi-user,
  multi-token scenarios

---

### EnumerableNFTUpgradeable (14 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testInitializeState | 30,934 | PASS |
| testCannotInitializeTwice | 18,693 | PASS |
| testCannotInitializeImplementation | 13,650 | PASS |
| testBeaconProxyDeployment | 3,387,792 | PASS |
| testMultipleBeaconProxiesIndependentState | 3,898,957 | PASS |
| testOnlyOwnerCanMint | 20,196 | PASS |
| testMintIncrementsTokenId | 445,957 | PASS |
| testEnumeration | 156,100 | PASS |
| testTransferUpdatesEnumeration | 463,172 | PASS |
| testAllRequiredInterfaces | 18,692 | PASS |
| testSupportsERC721Interface | 11,591 | PASS |
| testSupportsERC721EnumerableInterface | 11,484 | PASS |
| testFuzzMintToRandomAddresses | ~2,232,491 | PASS |
| testFuzzSupplyAfterTransfers | ~2,140,569 | PASS |

**Key coverage**: Proxy initialization guards, beacon proxy deployment,
independent state between multiple proxy instances, enumeration parity
with standalone variant.

---

### SimpleNFT (6 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testMintBasic | 117,361 | PASS |
| testMintIncrementsTokenId | 186,674 | PASS |
| testOnlyOwnerCanMint | 15,176 | PASS |
| testApproveAndTransfer | 133,988 | PASS |
| testTransferOwnership | 125,136 | PASS |
| testFuzzMinting (257 runs) | ~136,667 | PASS |

---

### SimpleNFTUpgradeable (13 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testInitializeState | 30,868 | PASS |
| testCannotInitializeTwice | 18,671 | PASS |
| testCannotInitializeImplementation | 13,650 | PASS |
| testBeaconProxyDeployment | 2,983,687 | PASS |
| testMultipleBeaconProxiesShareImpl | 3,329,773 | PASS |
| testMintBasic | 123,619 | PASS |
| testMintIncrementsTokenId | 192,529 | PASS |
| testOnlyOwnerCanMint | 20,129 | PASS |
| testApproveAndTransfer | 139,778 | PASS |
| testTransferOwnership | 131,327 | PASS |
| testSupportsERC165Interface | 11,557 | PASS |
| testSupportsERC721Interface | 11,481 | PASS |
| testFuzzMinting (256 runs) | ~142,172 | PASS |

**Key coverage**: Beacon proxy sharing a single implementation, double
initialization protection, interface compliance post-proxy.

---

### RoyaltyNFT (1 test)

| Test | Gas | Status |
| ---- | --- | ------ |
| testRoyaltyInfo | 117,315 | PASS |

Verifies EIP-2981 royalty receiver and 5% (500 bps) payout calculation
against a 1 ETH sale price.

---

### RoyaltyNFTUpgradeable (9 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testInitializeState | 30,912 | PASS |
| testCannotInitializeTwice | 19,564 | PASS |
| testCannotInitializeImplementation | 14,534 | PASS |
| testBeaconProxyDeployment | 3,289,128 | PASS |
| testRoyaltyInfo | 123,008 | PASS |
| testCustomRoyaltyRate | 2,904,086 | PASS |
| testSupportsERC721Interface | 11,635 | PASS |
| testSupportsERC2981Interface | 11,414 | PASS |
| testFuzzRoyaltyMath (256 runs) | ~2,906,571 | PASS |

**Key coverage**: Custom royalty rates, EIP-2981 interface compliance
post-proxy, fuzz testing royalty math across random basis points and
sale prices.

---

### MultiArtistRoyaltyNFT (7 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testInitialization | 24,359 | PASS |
| testMintWithRoyalty | 144,482 | PASS |
| testDefaultRoyalty | 123,056 | PASS |
| testUpdateDefaultRoyalty | 130,870 | PASS |
| testSetTokenRoyalty | 146,809 | PASS |
| testResetTokenRoyalty | 133,094 | PASS |
| testDeleteDefaultRoyalty | 121,072 | PASS |

**Key coverage**: Per-token royalty overrides, default royalty updates,
royalty deletion, and the full EIP-2981 royalty management lifecycle.

---

### NFTMarketplace (5 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testListAndBuy | 287,765 | PASS |
| testListAndBuyNonRoyalty | 246,892 | PASS |
| testMakeAndAcceptOffer | 292,122 | PASS |
| testOfferRefundOnOutbid | 210,656 | PASS |
| testWithdrawFees | 323,913 | PASS |

**Key coverage**: Full marketplace lifecycle — listing, buying,
offers, outbid refunds, and fee withdrawal. Tests both royalty-enabled
and non-royalty token paths.

---

### CreatorDropNFT (6 tests)

| Test | Gas | Status |
| ---- | --- | ------ |
| testDirectMintByAdmin | 163,650 | PASS |
| testSignatureMinting | 208,740 | PASS |
| testCannotMintWithoutRole | 20,437 | PASS |
| testCannotReplaySignature | 205,600 | PASS |
| testBatchMint | 460,682 | PASS |
| testMaxSupply | 1,484,016 | PASS |

**Key coverage**: Role-based access control, EIP-712 signature minting,
signature replay protection, max supply enforcement, and batch minting.

---

## Dedicated Fuzz Suite (`test/Fuzz.t.sol`)

Added 2026-03-22. Three standalone fuzz contracts covering the marketplace
and NFT contracts end-to-end, with 26 property-based tests and ~6,600
total randomized runs.

### FuzzMarketplace (16 tests)

| Test | Runs | Avg Gas | Status |
| ---- | ---- | ------- | ------ |
| testFuzz_listItem_anyPrice | 256 | 210,957 | PASS |
| testFuzz_listItem_zeroPrice_reverts | 256 | 158,467 | PASS |
| testFuzz_buyItem_feeInvariant_royaltyNft | 256 | 308,815 | PASS |
| testFuzz_buyItem_feeInvariant_simpleNft | 256 | 270,303 | PASS |
| testFuzz_buyItem_excessRefund | 256 | 292,616 | PASS |
| testFuzz_buyItem_insufficientPayment_reverts | 256 | 244,318 | PASS |
| testFuzz_makeOffer_storesCorrectly | 256 | 216,213 | PASS |
| testFuzz_makeOffer_zeroAmount_reverts | 256 | 133,562 | PASS |
| testFuzz_makeOffer_replacesPreviousOffer | 256 | 264,253 | PASS |
| testFuzz_cancelOffer_refunds | 256 | 217,538 | PASS |
| testFuzz_acceptOffer_feeInvariant | 256 | 329,371 | PASS |
| testFuzz_acceptOffer_expired_reverts | 256 | 269,371 | PASS |
| testFuzz_setPlatformFee_valid | 256 | 23,031 | PASS |
| testFuzz_setPlatformFee_tooHigh_reverts | 256 | 16,804 | PASS |
| testFuzz_withdrawFees_correctAmount | 257 | 303,077 | PASS |
| testFuzz_accumulatedFees_multipleListings | 256 | 464,750 | PASS |

**Properties verified**:

- `royalty + platformFee <= salePrice` holds across all fuzz inputs for
  both royalty-enabled and non-royalty NFTs
- Seller receives exactly `price - royalty - platformFee` on every sale
- Buyer is refunded exactly `msg.value - price` when overpaying
- Any `msg.value < price` reverts with `InsufficientPayment`
- `accumulatedFees` tracks the exact sum of platform fees across multiple
  independent sales
- Replacing an open offer always refunds the previous escrowed ETH in full
- Offers past their `expiresAt` always revert on `acceptOffer`
- `platformFeeBps` accepts 0–1000 and rejects anything above

---

### FuzzMultiArtistRoyaltyNFT (7 tests)

| Test | Runs | Avg Gas | Status |
| ---- | ---- | ------- | ------ |
| testFuzz_mintWithRoyalty_validBps | 256 | 149,226 | PASS |
| testFuzz_mintWithRoyalty_invalidBps_reverts | 256 | 18,999 | PASS |
| testFuzz_setTokenRoyalty_validBps | 256 | 144,654 | PASS |
| testFuzz_setTokenRoyalty_invalidBps_reverts | 256 | 114,706 | PASS |
| testFuzz_setDefaultRoyalty_validBps | 256 | 128,667 | PASS |
| testFuzz_setDefaultRoyalty_invalidBps_reverts | 256 | 17,504 | PASS |
| testFuzz_resetTokenRoyalty_fallsBackToDefault | 256 | 140,463 | PASS |

**Properties verified**:

- Any `royaltyBps` in 0–10,000 is stored and returned correctly by
  `royaltyInfo` for both per-token and default royalty paths
- Any `royaltyBps` above 10,000 reverts with `InvalidRoyaltyBps` on
  `mintWithRoyalty`, `setTokenRoyalty`, and `setDefaultRoyalty`
- After `resetTokenRoyalty`, `royaltyInfo` always falls back to the
  current default receiver and rate

---

### FuzzCreatorDropNFT (3 tests)

| Test | Runs | Avg Gas | Status |
| ---- | ---- | ------- | ------ |
| testFuzz_mintWithSignature_nonceReplay_reverts | 257 | 204,554 | PASS |
| testFuzz_mint_invalidSignature_reverts | 256 | 66,872 | PASS |
| testFuzz_mint_maxSupplyCap | 256 | 5,892,160 | PASS |

**Properties verified**:

- Any nonce used once always reverts with `NonceAlreadyUsed` on reuse,
  regardless of the `to` address or nonce value
- A signature produced by any key that does not hold `SIGNER_ROLE` always
  reverts with `InvalidSignature`
- `totalSupply` never exceeds `maxSupply` regardless of mint count or cap
  value; the first mint past the cap always reverts with `MaxSupplyReached`

---

## Fuzz Testing Summary

| Suite | Fuzz Tests | Runs Each | Total Runs |
| ----- | ---------- | --------- | ---------- |
| EnumerableNFT | 17 | 256 | 4,352 |
| EnumerableNFTUpgradeable | 2 | 256 | 512 |
| SimpleNFT | 1 | 257 | 257 |
| SimpleNFTUpgradeable | 1 | 256 | 256 |
| RoyaltyNFTUpgradeable | 1 | 256 | 256 |
| FuzzMarketplace | 16 | 256–257 | 4,097 |
| FuzzMultiArtistRoyaltyNFT | 7 | 256 | 1,792 |
| FuzzCreatorDropNFT | 3 | 256–257 | 769 |
| **Total** | **48** | — | **12,291** |

---

## Interface Compliance

| Interface | ID | Tested In |
| --------- | -- | --------- |
| ERC165 | 0x01ffc9a7 | EnumerableNFT, SimpleNFTUpgradeable |
| ERC721 | 0x80ac58cd | All NFT suites |
| ERC721Metadata | 0x5b5e139f | EnumerableNFT |
| ERC721Enumerable | 0x780e9d63 | EnumerableNFT, EnumerableNFTUpgradeable |
| ERC2981 | 0x2a55205a | RoyaltyNFTUpgradeable |

---

## Security Analysis

### Aderyn Static Analysis

- **High Issues**: 0
- **Low Issues**: 0
- **Files Scanned**: 3 source contracts (121 nSLOC)
- **Detectors Run**: 88

### Reentrancy Coverage (EnumerableNFT)

Five malicious receiver contracts were deployed to test
`safeTransferFrom` under attack conditions:

| Contract | Attack Vector | Result |
| -------- | ------------- | ------ |
| ReentrantReceiver | Re-transfer during callback | State preserved |
| MintingReceiver | Unauthorized mint during callback | Blocked by ACL |
| RevertingReceiver | Reverts in callback | Transfer reverted |
| WrongSelectorReceiver | Returns invalid selector | Transfer reverted |
| ValidReceiver | Correct implementation | Transfer succeeded |

---

## Configuration

```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
evm_version = "cancun"
solc_version = "0.8.24"
```

**Dependencies**: OpenZeppelin Contracts v5.5.0,
OpenZeppelin Contracts Upgradeable, forge-std
