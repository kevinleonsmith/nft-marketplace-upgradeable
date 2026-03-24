// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NFTMarketplace} from "../src/upgradeable/NFTMarketplace.sol";
import {RoyaltyNFTUpgradeable} from "../src/upgradeable/RoyaltyNFTUpgradeable.sol";
import {SimpleNFTUpgradeable} from "../src/upgradeable/SimpleNFTUpgradeable.sol";
import {MultiArtistRoyaltyNFT} from "../src/upgradeable/MultiArtistRoyaltyNFT.sol";
import {CreatorDropNFT} from "../src/upgradeable/CreatorDropNFT.sol";

contract FuzzMarketplace is Test {
    NFTMarketplace public marketplace;
    RoyaltyNFTUpgradeable public royaltyNft;
    SimpleNFTUpgradeable public simpleNft;

    address public owner;
    address public feeRecipient;
    address public royaltyReceiver;
    address public seller;
    address public buyer;

    uint96 constant ROYALTY_BPS = 500;
    uint256 constant PLATFORM_BPS = 250;

    function setUp() public {
        owner = address(this);
        feeRecipient = makeAddr("feeRecipient");
        royaltyReceiver = makeAddr("royaltyReceiver");
        seller = makeAddr("seller");
        buyer = makeAddr("buyer");

        NFTMarketplace mLogic = new NFTMarketplace();
        bytes memory mInit = abi.encodeCall(NFTMarketplace.initialize, (owner, feeRecipient, PLATFORM_BPS));
        marketplace = NFTMarketplace(address(new ERC1967Proxy(address(mLogic), mInit)));

        RoyaltyNFTUpgradeable rLogic = new RoyaltyNFTUpgradeable();
        bytes memory rInit = abi.encodeCall(RoyaltyNFTUpgradeable.initialize, (owner, royaltyReceiver, ROYALTY_BPS));
        royaltyNft = RoyaltyNFTUpgradeable(address(new ERC1967Proxy(address(rLogic), rInit)));

        SimpleNFTUpgradeable sLogic = new SimpleNFTUpgradeable();
        bytes memory sInit = abi.encodeCall(SimpleNFTUpgradeable.initialize, (owner));
        simpleNft = SimpleNFTUpgradeable(address(new ERC1967Proxy(address(sLogic), sInit)));
    }

    // ── listItem ────────────────────────────────────────────────────

    function testFuzz_listItem_anyPrice(uint256 price) public {
        vm.assume(price > 0);
        vm.assume(price < type(uint128).max);

        uint256 tokenId = royaltyNft.safeMint(seller, "ipfs://a");

        vm.startPrank(seller);
        royaltyNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(royaltyNft), tokenId, price);
        vm.stopPrank();

        (address lSeller, uint256 lPrice) = marketplace.listings(address(royaltyNft), tokenId);
        assertEq(lSeller, seller);
        assertEq(lPrice, price);
    }

    function testFuzz_listItem_zeroPrice_reverts(uint256 tokenSeed) public {
        uint256 tokenId = royaltyNft.safeMint(seller, "ipfs://a");
        vm.assume(tokenSeed == tokenId || tokenSeed == 0);

        vm.startPrank(seller);
        royaltyNft.approve(address(marketplace), tokenId);
        vm.expectRevert(NFTMarketplace.PriceZero.selector);
        marketplace.listItem(address(royaltyNft), tokenId, 0);
        vm.stopPrank();
    }

    // ── buyItem fee math invariant ──────────────────────────────────

    function testFuzz_buyItem_feeInvariant_royaltyNft(uint256 price) public {
        price = bound(price, 1, 1_000_000 ether);

        uint256 tokenId = royaltyNft.safeMint(seller, "ipfs://a");

        vm.startPrank(seller);
        royaltyNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(royaltyNft), tokenId, price);
        vm.stopPrank();

        uint256 platformFee = (price * PLATFORM_BPS) / 10_000;
        uint256 royalty = (price * ROYALTY_BPS) / 10_000;
        uint256 sellerProceeds = price - platformFee - royalty;

        assertLe(platformFee + royalty, price, "fees exceed price");
        assertGe(sellerProceeds, 0, "sellerProceeds underflow");

        vm.deal(buyer, price);
        uint256 sellerBefore = seller.balance;
        uint256 royaltyBefore = royaltyReceiver.balance;
        uint256 feeBefore = marketplace.accumulatedFees();

        vm.prank(buyer);
        marketplace.buyItem{value: price}(address(royaltyNft), tokenId);

        assertEq(seller.balance - sellerBefore, sellerProceeds);
        assertEq(royaltyReceiver.balance - royaltyBefore, royalty);
        assertEq(marketplace.accumulatedFees() - feeBefore, platformFee);
        assertEq(royaltyNft.ownerOf(tokenId), buyer);
    }

    function testFuzz_buyItem_feeInvariant_simpleNft(uint256 price) public {
        price = bound(price, 1, 1_000_000 ether);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://b");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();

        uint256 platformFee = (price * PLATFORM_BPS) / 10_000;
        uint256 sellerProceeds = price - platformFee;

        vm.deal(buyer, price);
        uint256 sellerBefore = seller.balance;
        uint256 feeBefore = marketplace.accumulatedFees();

        vm.prank(buyer);
        marketplace.buyItem{value: price}(address(simpleNft), tokenId);

        assertEq(seller.balance - sellerBefore, sellerProceeds);
        assertEq(marketplace.accumulatedFees() - feeBefore, platformFee);
        assertEq(simpleNft.ownerOf(tokenId), buyer);
    }

    function testFuzz_buyItem_excessRefund(uint256 price, uint256 overpay) public {
        price = bound(price, 1, 100 ether);
        overpay = bound(overpay, 0, 100 ether);
        uint256 payment = price + overpay;

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://c");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();

        vm.deal(buyer, payment);
        uint256 buyerBefore = buyer.balance;

        vm.prank(buyer);
        marketplace.buyItem{value: payment}(address(simpleNft), tokenId);

        uint256 platformFee = (price * PLATFORM_BPS) / 10_000;
        uint256 sellerProceeds = price - platformFee;
        assertEq(buyer.balance, buyerBefore - price, "buyer should only spend listing price");
        assertEq(seller.balance, sellerProceeds);
    }

    function testFuzz_buyItem_insufficientPayment_reverts(uint256 price, uint256 payment) public {
        price = bound(price, 2, 100 ether);
        payment = bound(payment, 0, price - 1);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://d");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();

        vm.deal(buyer, payment);
        vm.prank(buyer);
        vm.expectRevert(NFTMarketplace.InsufficientPayment.selector);
        marketplace.buyItem{value: payment}(address(simpleNft), tokenId);
    }

    // ── offers ──────────────────────────────────────────────────────

    function testFuzz_makeOffer_storesCorrectly(uint256 amount, uint256 duration) public {
        amount = bound(amount, 1, 100 ether);
        duration = bound(duration, 1, 365 days);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://e");

        vm.deal(buyer, amount);
        vm.prank(buyer);
        marketplace.makeOffer{value: amount}(address(simpleNft), tokenId, duration);

        (, uint256 storedAmount, uint256 expiresAt) = marketplace.offers(address(simpleNft), tokenId, buyer);
        assertEq(storedAmount, amount);
        assertEq(expiresAt, block.timestamp + duration);
    }

    function testFuzz_makeOffer_zeroAmount_reverts(uint256 duration) public {
        duration = bound(duration, 1, 365 days);
        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://e");

        vm.prank(buyer);
        vm.expectRevert(NFTMarketplace.OfferAmountZero.selector);
        marketplace.makeOffer{value: 0}(address(simpleNft), tokenId, duration);
    }

    function testFuzz_cancelOffer_refunds(uint256 amount, uint256 duration) public {
        amount = bound(amount, 1, 100 ether);
        duration = bound(duration, 1, 365 days);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://f");

        vm.deal(buyer, amount);
        vm.startPrank(buyer);
        marketplace.makeOffer{value: amount}(address(simpleNft), tokenId, duration);

        uint256 before = buyer.balance;
        marketplace.cancelOffer(address(simpleNft), tokenId);
        vm.stopPrank();

        assertEq(buyer.balance - before, amount);
        (, uint256 storedAmount,) = marketplace.offers(address(simpleNft), tokenId, buyer);
        assertEq(storedAmount, 0);
    }

    function testFuzz_makeOffer_replacesPreviousOffer(uint256 amount1, uint256 amount2, uint256 duration) public {
        amount1 = bound(amount1, 1, 50 ether);
        amount2 = bound(amount2, 1, 50 ether);
        duration = bound(duration, 1, 365 days);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://g");

        vm.deal(buyer, amount1 + amount2);
        uint256 balBefore = buyer.balance;

        vm.startPrank(buyer);
        marketplace.makeOffer{value: amount1}(address(simpleNft), tokenId, duration);
        marketplace.makeOffer{value: amount2}(address(simpleNft), tokenId, duration);
        vm.stopPrank();

        (, uint256 storedAmount,) = marketplace.offers(address(simpleNft), tokenId, buyer);
        assertEq(storedAmount, amount2);
        assertEq(buyer.balance, balBefore - amount2, "first offer ETH should be refunded");
    }

    function testFuzz_acceptOffer_feeInvariant(uint256 offerAmount, uint256 duration) public {
        offerAmount = bound(offerAmount, 1, 1_000_000 ether);
        duration = bound(duration, 1, 365 days);

        uint256 tokenId = royaltyNft.safeMint(seller, "ipfs://h");

        vm.deal(buyer, offerAmount);
        vm.prank(buyer);
        marketplace.makeOffer{value: offerAmount}(address(royaltyNft), tokenId, duration);

        uint256 platformFee = (offerAmount * PLATFORM_BPS) / 10_000;
        uint256 royalty = (offerAmount * ROYALTY_BPS) / 10_000;
        uint256 sellerProceeds = offerAmount - platformFee - royalty;

        assertLe(platformFee + royalty, offerAmount, "fees exceed offer");

        vm.startPrank(seller);
        royaltyNft.approve(address(marketplace), tokenId);
        uint256 sellerBefore = seller.balance;
        uint256 royaltyBefore = royaltyReceiver.balance;
        uint256 feeBefore = marketplace.accumulatedFees();

        marketplace.acceptOffer(address(royaltyNft), tokenId, buyer);
        vm.stopPrank();

        assertEq(seller.balance - sellerBefore, sellerProceeds);
        assertEq(royaltyReceiver.balance - royaltyBefore, royalty);
        assertEq(marketplace.accumulatedFees() - feeBefore, platformFee);
        assertEq(royaltyNft.ownerOf(tokenId), buyer);
    }

    function testFuzz_acceptOffer_expired_reverts(uint256 offerAmount, uint256 duration) public {
        offerAmount = bound(offerAmount, 1, 10 ether);
        duration = bound(duration, 1, 365 days);

        uint256 tokenId = royaltyNft.safeMint(seller, "ipfs://i");

        vm.deal(buyer, offerAmount);
        vm.prank(buyer);
        marketplace.makeOffer{value: offerAmount}(address(royaltyNft), tokenId, duration);

        vm.warp(block.timestamp + duration + 1);

        vm.startPrank(seller);
        royaltyNft.approve(address(marketplace), tokenId);
        vm.expectRevert(NFTMarketplace.OfferExpired.selector);
        marketplace.acceptOffer(address(royaltyNft), tokenId, buyer);
        vm.stopPrank();
    }

    // ── setPlatformFee ──────────────────────────────────────────────

    function testFuzz_setPlatformFee_valid(uint256 newBps) public {
        newBps = bound(newBps, 0, 1_000);
        marketplace.setPlatformFee(newBps);
        assertEq(marketplace.platformFeeBps(), newBps);
    }

    function testFuzz_setPlatformFee_tooHigh_reverts(uint256 newBps) public {
        newBps = bound(newBps, 1_001, type(uint256).max);
        vm.expectRevert(NFTMarketplace.FeeTooHigh.selector);
        marketplace.setPlatformFee(newBps);
    }

    // ── withdrawFees ────────────────────────────────────────────────

    function testFuzz_withdrawFees_correctAmount(uint256 price) public {
        price = bound(price, 10_000 / PLATFORM_BPS + 1, 100 ether);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://j");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();

        vm.deal(buyer, price);
        vm.prank(buyer);
        marketplace.buyItem{value: price}(address(simpleNft), tokenId);

        uint256 expectedFee = (price * PLATFORM_BPS) / 10_000;
        uint256 feeRecipientBefore = feeRecipient.balance;

        marketplace.withdrawFees();

        assertEq(feeRecipient.balance - feeRecipientBefore, expectedFee);
        assertEq(marketplace.accumulatedFees(), 0);
    }

    // ── cancelListing ────────────────────────────────────────────────

    function testFuzz_cancelListing_clearsState(uint256 price) public {
        price = bound(price, 1, 100 ether);
        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://cl");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        marketplace.cancelListing(address(simpleNft), tokenId);
        vm.stopPrank();

        (address lSeller, uint256 lPrice) = marketplace.listings(address(simpleNft), tokenId);
        assertEq(lSeller, address(0));
        assertEq(lPrice, 0);
    }

    function testFuzz_cancelListing_nonSeller_reverts(uint256 price, address caller) public {
        vm.assume(caller != seller);
        vm.assume(caller != address(0));
        price = bound(price, 1, 100 ether);
        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://cn");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();

        vm.prank(caller);
        vm.expectRevert(NFTMarketplace.NotSeller.selector);
        marketplace.cancelListing(address(simpleNft), tokenId);
    }

    // ── buyItem edge cases ───────────────────────────────────────────

    function testFuzz_buyItem_notListed_reverts(uint256 tokenId) public {
        vm.deal(buyer, 1 ether);
        vm.prank(buyer);
        vm.expectRevert(NFTMarketplace.NotListed.selector);
        marketplace.buyItem{value: 1 ether}(address(simpleNft), tokenId);
    }

    // ── offer edge cases ─────────────────────────────────────────────

    function testFuzz_cancelOffer_noOffer_reverts(address nobody) public {
        vm.assume(nobody != address(0));
        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://no");

        vm.prank(nobody);
        vm.expectRevert(NFTMarketplace.NoActiveOffer.selector);
        marketplace.cancelOffer(address(simpleNft), tokenId);
    }

    function testFuzz_acceptOffer_notOwner_reverts(uint256 offerAmount, uint256 duration, address notOwner) public {
        offerAmount = bound(offerAmount, 1, 10 ether);
        duration = bound(duration, 1, 365 days);
        vm.assume(notOwner != seller);
        vm.assume(notOwner != address(0));

        uint256 tokenId = royaltyNft.safeMint(seller, "ipfs://ao");

        vm.deal(buyer, offerAmount);
        vm.prank(buyer);
        marketplace.makeOffer{value: offerAmount}(address(royaltyNft), tokenId, duration);

        vm.prank(notOwner);
        vm.expectRevert(NFTMarketplace.NotTokenOwner.selector);
        marketplace.acceptOffer(address(royaltyNft), tokenId, buyer);
    }

    function testFuzz_acceptOffer_simpleNft_feeInvariant(uint256 offerAmount, uint256 duration) public {
        offerAmount = bound(offerAmount, 1, 1_000_000 ether);
        duration = bound(duration, 1, 365 days);

        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://as");

        vm.deal(buyer, offerAmount);
        vm.prank(buyer);
        marketplace.makeOffer{value: offerAmount}(address(simpleNft), tokenId, duration);

        uint256 platformFee = (offerAmount * PLATFORM_BPS) / 10_000;
        uint256 sellerProceeds = offerAmount - platformFee;

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        uint256 sellerBefore = seller.balance;
        uint256 feeBefore = marketplace.accumulatedFees();
        marketplace.acceptOffer(address(simpleNft), tokenId, buyer);
        vm.stopPrank();

        assertEq(seller.balance - sellerBefore, sellerProceeds);
        assertEq(marketplace.accumulatedFees() - feeBefore, platformFee);
        assertEq(simpleNft.ownerOf(tokenId), buyer);
    }

    // ── setFeeRecipient ──────────────────────────────────────────────

    function testFuzz_setFeeRecipient_valid(address newRecipient) public {
        vm.assume(newRecipient != address(0));
        marketplace.setFeeRecipient(newRecipient);
        assertEq(marketplace.feeRecipient(), newRecipient);
    }

    function testFuzz_setFeeRecipient_zeroAddress_reverts() public {
        vm.expectRevert(NFTMarketplace.ZeroAddress.selector);
        marketplace.setFeeRecipient(address(0));
    }

    // ── pause ────────────────────────────────────────────────────────

    function testFuzz_pause_blocksListing(uint256 price) public {
        price = bound(price, 1, 100 ether);
        marketplace.pause();
        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://pause");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        vm.expectRevert();
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();
    }

    function testFuzz_pause_blocksBuyItem(uint256 price) public {
        price = bound(price, 1, 100 ether);
        uint256 tokenId = simpleNft.safeMint(seller, "ipfs://pauseb");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(simpleNft), tokenId, price);
        vm.stopPrank();

        marketplace.pause();

        vm.deal(buyer, price);
        vm.prank(buyer);
        vm.expectRevert();
        marketplace.buyItem{value: price}(address(simpleNft), tokenId);
    }

    // ── accumulatedFees accounting invariant ────────────────────────

    function testFuzz_accumulatedFees_multipleListings(uint256 price1, uint256 price2) public {
        price1 = bound(price1, 1, 100 ether);
        price2 = bound(price2, 1, 100 ether);

        address seller2 = makeAddr("seller2");
        address buyer2 = makeAddr("buyer2");

        uint256 tokenId1 = simpleNft.safeMint(seller, "ipfs://k1");
        uint256 tokenId2 = simpleNft.safeMint(seller2, "ipfs://k2");

        vm.startPrank(seller);
        simpleNft.approve(address(marketplace), tokenId1);
        marketplace.listItem(address(simpleNft), tokenId1, price1);
        vm.stopPrank();

        vm.startPrank(seller2);
        simpleNft.approve(address(marketplace), tokenId2);
        marketplace.listItem(address(simpleNft), tokenId2, price2);
        vm.stopPrank();

        vm.deal(buyer, price1);
        vm.prank(buyer);
        marketplace.buyItem{value: price1}(address(simpleNft), tokenId1);

        vm.deal(buyer2, price2);
        vm.prank(buyer2);
        marketplace.buyItem{value: price2}(address(simpleNft), tokenId2);

        uint256 expectedFees = (price1 * PLATFORM_BPS) / 10_000 + (price2 * PLATFORM_BPS) / 10_000;
        assertEq(marketplace.accumulatedFees(), expectedFees);
    }
}

contract FuzzMultiArtistRoyaltyNFT is Test {
    MultiArtistRoyaltyNFT public nft;

    address public owner;
    address public defaultReceiver;

    function setUp() public {
        owner = address(this);
        defaultReceiver = makeAddr("defaultReceiver");

        MultiArtistRoyaltyNFT logic = new MultiArtistRoyaltyNFT();
        bytes memory init = abi.encodeCall(MultiArtistRoyaltyNFT.initialize, (owner, defaultReceiver, 500));
        nft = MultiArtistRoyaltyNFT(address(new ERC1967Proxy(address(logic), init)));
    }

    function testFuzz_mintWithRoyalty_validBps(uint96 royaltyBps, address artist, address recipient) public {
        vm.assume(artist != address(0));
        vm.assume(recipient != address(0));
        vm.assume(artist.code.length == 0);
        vm.assume(recipient.code.length == 0);
        royaltyBps = uint96(bound(royaltyBps, 0, 10_000));

        uint256 tokenId = nft.mintWithRoyalty(recipient, "ipfs://x", artist, royaltyBps);

        (address receiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, 10_000);
        assertEq(receiver, artist);
        assertEq(royaltyAmount, royaltyBps);
    }

    function testFuzz_mintWithRoyalty_invalidBps_reverts(uint96 royaltyBps) public {
        royaltyBps = uint96(bound(royaltyBps, 10_001, type(uint96).max));
        vm.expectRevert(MultiArtistRoyaltyNFT.InvalidRoyaltyBps.selector);
        nft.mintWithRoyalty(address(1), "ipfs://x", address(2), royaltyBps);
    }

    function testFuzz_setTokenRoyalty_validBps(uint96 feeBps, address receiver) public {
        vm.assume(receiver != address(0));
        feeBps = uint96(bound(feeBps, 0, 10_000));

        uint256 tokenId = nft.safeMint(address(1), "ipfs://y");
        nft.setTokenRoyalty(tokenId, receiver, feeBps);

        (address storedReceiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, 10_000);
        assertEq(storedReceiver, receiver);
        assertEq(royaltyAmount, feeBps);
    }

    function testFuzz_setTokenRoyalty_invalidBps_reverts(uint96 feeBps) public {
        feeBps = uint96(bound(feeBps, 10_001, type(uint96).max));
        uint256 tokenId = nft.safeMint(address(1), "ipfs://y");
        vm.expectRevert(MultiArtistRoyaltyNFT.InvalidRoyaltyBps.selector);
        nft.setTokenRoyalty(tokenId, address(2), feeBps);
    }

    function testFuzz_resetTokenRoyalty_fallsBackToDefault(uint96 tokenBps) public {
        address defaultRec = makeAddr("defaultRec");
        uint96 defaultBps = 300;
        nft.setDefaultRoyalty(defaultRec, defaultBps);

        tokenBps = uint96(bound(tokenBps, 0, 10_000));
        uint256 tokenId = nft.safeMint(address(1), "ipfs://z");
        nft.setTokenRoyalty(tokenId, address(2), tokenBps);
        nft.resetTokenRoyalty(tokenId);

        (address receiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, 10_000);
        assertEq(receiver, defaultRec);
        assertEq(royaltyAmount, defaultBps);
    }

    function testFuzz_setDefaultRoyalty_validBps(uint96 feeBps, address receiver) public {
        vm.assume(receiver != address(0));
        feeBps = uint96(bound(feeBps, 0, 10_000));

        nft.setDefaultRoyalty(receiver, feeBps);

        uint256 tokenId = nft.safeMint(address(1), "ipfs://d");
        (address storedReceiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, 10_000);
        assertEq(storedReceiver, receiver);
        assertEq(royaltyAmount, feeBps);
    }

    function testFuzz_setDefaultRoyalty_invalidBps_reverts(uint96 feeBps) public {
        feeBps = uint96(bound(feeBps, 10_001, type(uint96).max));
        vm.expectRevert(MultiArtistRoyaltyNFT.InvalidRoyaltyBps.selector);
        nft.setDefaultRoyalty(address(2), feeBps);
    }

    function testFuzz_deleteDefaultRoyalty_clearsRoyalty(uint256 salePrice) public {
        salePrice = bound(salePrice, 1, 100 ether);
        uint256 tokenId = nft.safeMint(address(1), "ipfs://del");
        nft.deleteDefaultRoyalty();

        (address receiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, salePrice);
        assertEq(receiver, address(0));
        assertEq(royaltyAmount, 0);
    }
}

contract FuzzCreatorDropNFT is Test {
    CreatorDropNFT public drop;

    address public admin;
    uint256 public signerKey;
    address public signer;

    function setUp() public {
        admin = address(this);
        signerKey = 0xA11CE;
        signer = vm.addr(signerKey);

        CreatorDropNFT logic = new CreatorDropNFT();
        bytes memory init = abi.encodeCall(CreatorDropNFT.initialize, (admin, "DropNFT", "DROP", 0));
        drop = CreatorDropNFT(address(new ERC1967Proxy(address(logic), init)));
        drop.grantRole(drop.SIGNER_ROLE(), signer);
    }

    function testFuzz_mintWithSignature_nonceReplay_reverts(address to, uint256 nonce) public {
        vm.assume(to != address(0));
        string memory uri = "ipfs://fuzz";

        bytes32 structHash = keccak256(abi.encode(drop.MINT_VOUCHER_TYPEHASH(), to, keccak256(bytes(uri)), nonce));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", drop.domainSeparatorV4(), structHash));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        drop.mintWithSignature(to, uri, nonce, sig);

        vm.expectRevert(CreatorDropNFT.NonceAlreadyUsed.selector);
        drop.mintWithSignature(to, uri, nonce, sig);
    }

    function testFuzz_mint_maxSupplyCap(uint256 maxSupply, uint256 mintCount) public {
        maxSupply = bound(maxSupply, 1, 20);
        mintCount = bound(mintCount, 1, maxSupply);

        CreatorDropNFT logic = new CreatorDropNFT();
        bytes memory init = abi.encodeCall(CreatorDropNFT.initialize, (admin, "CappedDrop", "CDROP", maxSupply));
        CreatorDropNFT capped = CreatorDropNFT(address(new ERC1967Proxy(address(logic), init)));

        for (uint256 i = 0; i < mintCount; i++) {
            // forge-lint: disable-next-line(unsafe-typecast)
            capped.mint(address(uint160(i + 1)), "ipfs://cap");
        }
        assertEq(capped.totalSupply(), mintCount);

        for (uint256 i = mintCount; i < maxSupply; i++) {
            // forge-lint: disable-next-line(unsafe-typecast)
            capped.mint(address(uint160(i + 1)), "ipfs://cap");
        }
        assertEq(capped.totalSupply(), maxSupply);

        vm.expectRevert(CreatorDropNFT.MaxSupplyReached.selector);
        // forge-lint: disable-next-line(unsafe-typecast)
        capped.mint(address(uint160(maxSupply + 1)), "ipfs://cap");
    }

    function testFuzz_mint_invalidSignature_reverts(address to, uint256 nonce, uint256 badKey) public {
        vm.assume(to != address(0));
        vm.assume(badKey != 0 && badKey != signerKey);
        badKey = bound(badKey, 1, type(uint128).max);

        string memory uri = "ipfs://fuzz";
        bytes32 structHash = keccak256(abi.encode(drop.MINT_VOUCHER_TYPEHASH(), to, keccak256(bytes(uri)), nonce));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", drop.domainSeparatorV4(), structHash));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(badKey, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.expectRevert(CreatorDropNFT.InvalidSignature.selector);
        drop.mintWithSignature(to, uri, nonce, sig);
    }

    function testFuzz_mintWithSignature_wrongRecipient_reverts(address to, address wrongTo, uint256 nonce) public {
        vm.assume(to != address(0));
        vm.assume(wrongTo != address(0));
        vm.assume(wrongTo != to);

        string memory uri = "ipfs://fuzz-wr";
        bytes32 structHash = keccak256(abi.encode(drop.MINT_VOUCHER_TYPEHASH(), to, keccak256(bytes(uri)), nonce));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", drop.domainSeparatorV4(), structHash));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.expectRevert(CreatorDropNFT.InvalidSignature.selector);
        drop.mintWithSignature(wrongTo, uri, nonce, sig);
    }
}
