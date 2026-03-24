// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NFTMarketplace} from "../src/upgradeable/NFTMarketplace.sol";
import {RoyaltyNFTUpgradeable} from "../src/upgradeable/RoyaltyNFTUpgradeable.sol";
import {SimpleNFTUpgradeable} from "../src/upgradeable/SimpleNFTUpgradeable.sol";

contract NFTMarketplaceTest is Test {
    NFTMarketplace public marketplace;
    RoyaltyNFTUpgradeable public nft;
    SimpleNFTUpgradeable public nonRoyaltyNft;

    address public owner;
    address public feeRecipient;
    address public royaltyReceiver;

    address public seller;
    address public buyer;

    function setUp() public {
        owner = address(this);
        feeRecipient = makeAddr("feeRecipient");
        royaltyReceiver = makeAddr("royaltyReceiver");
        seller = makeAddr("seller");
        buyer = makeAddr("buyer");

        vm.deal(seller, 100 ether);
        vm.deal(buyer, 100 ether);

        // 1. Deploy Marketplace (250 BPS = 2.5 % platform fee)
        NFTMarketplace mLogic = new NFTMarketplace();
        bytes memory mInit = abi.encodeCall(NFTMarketplace.initialize, (owner, feeRecipient, 250));
        marketplace = NFTMarketplace(address(new ERC1967Proxy(address(mLogic), mInit)));

        // 2. Deploy Royalty NFT (500 BPS = 5 % royalty)
        RoyaltyNFTUpgradeable rLogic = new RoyaltyNFTUpgradeable();
        bytes memory rInit = abi.encodeCall(RoyaltyNFTUpgradeable.initialize, (owner, royaltyReceiver, 500));
        nft = RoyaltyNFTUpgradeable(address(new ERC1967Proxy(address(rLogic), rInit)));

        // 3. Deploy Non-Royalty NFT
        SimpleNFTUpgradeable sLogic = new SimpleNFTUpgradeable();
        bytes memory sInit = abi.encodeCall(SimpleNFTUpgradeable.initialize, (owner));
        nonRoyaltyNft = SimpleNFTUpgradeable(address(new ERC1967Proxy(address(sLogic), sInit)));
    }

    // ── Listing & Buying (Royalty NFT) ──────────────────────────

    function testListAndBuy() public {
        uint256 tokenId = nft.safeMint(seller, "ipfs://meta");

        // Seller lists it for 1 ETH
        vm.startPrank(seller);
        nft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(nft), tokenId, 1 ether);
        vm.stopPrank();

        // Check listing
        (address lSeller, uint256 lPrice) = marketplace.listings(address(nft), tokenId);
        assertEq(lSeller, seller);
        assertEq(lPrice, 1 ether);

        // Buyer buys it
        uint256 sellerBalBefore = seller.balance;
        uint256 royaltyBalBefore = royaltyReceiver.balance;

        vm.prank(buyer);
        marketplace.buyItem{value: 1 ether}(address(nft), tokenId);

        // Ownership transferred
        assertEq(nft.ownerOf(tokenId), buyer);

        // Expected payouts:
        // Price: 1 ETH
        // Platform fee: 2.5 % = 0.025 ETH
        // Royalty (ERC2981): 5 % = 0.05 ETH
        // Seller gets: 1 - 0.025 - 0.05 = 0.925 ETH

        assertEq(seller.balance - sellerBalBefore, 0.925 ether);
        assertEq(royaltyReceiver.balance - royaltyBalBefore, 0.05 ether);
        assertEq(marketplace.accumulatedFees(), 0.025 ether);
    }

    // ── Listing & Buying (Non-Royalty) ──────────────────────────

    function testListAndBuyNonRoyalty() public {
        uint256 tokenId = nonRoyaltyNft.safeMint(seller, "ipfs://meta");

        vm.startPrank(seller);
        nonRoyaltyNft.approve(address(marketplace), tokenId);
        marketplace.listItem(address(nonRoyaltyNft), tokenId, 1 ether);
        vm.stopPrank();

        uint256 sellerBalBefore = seller.balance;

        vm.prank(buyer);
        marketplace.buyItem{value: 1 ether}(address(nonRoyaltyNft), tokenId);

        // Platform fee: 2.5 %
        // Seller gets: 0.975 ETH
        assertEq(seller.balance - sellerBalBefore, 0.975 ether);
        assertEq(marketplace.accumulatedFees(), 0.025 ether);
    }

    // ── Offers (Trustless Bidding) ──────────────────────────────

    function testMakeAndAcceptOffer() public {
        uint256 tokenId = nft.safeMint(seller, "");

        // Buyer makes a 2 ETH offer (expires in 1 day)
        vm.startPrank(buyer);
        marketplace.makeOffer{value: 2 ether}(address(nft), tokenId, 1 days);
        vm.stopPrank();

        // Seller must approve marketplace first
        vm.startPrank(seller);
        nft.approve(address(marketplace), tokenId);

        uint256 sellerBalBefore = seller.balance;
        uint256 royaltyBalBefore = royaltyReceiver.balance;

        marketplace.acceptOffer(address(nft), tokenId, buyer);
        vm.stopPrank();

        // Payouts for 2 ETH:
        // Royalty: 5 % = 0.1 ETH
        // Platform fee: 2.5 % = 0.05 ETH
        // Seller gets: 2 - 0.1 - 0.05 = 1.85 ETH

        assertEq(nft.ownerOf(tokenId), buyer);
        assertEq(seller.balance - sellerBalBefore, 1.85 ether);
        assertEq(royaltyReceiver.balance - royaltyBalBefore, 0.1 ether);
        assertEq(marketplace.accumulatedFees(), 0.05 ether);
    }

    // ── Escrow refund on outbidding  ────────────────────────────

    function testOfferRefundOnOutbid() public {
        uint256 tokenId = nft.safeMint(seller, "");

        // Buyer makes 1 ETH offer
        vm.startPrank(buyer);
        marketplace.makeOffer{value: 1 ether}(address(nft), tokenId, 1 days);
        assertEq(buyer.balance, 99 ether);

        // Buyer overrides it with 2 ETH offer, should get 1 ETH refunded first
        marketplace.makeOffer{value: 2 ether}(address(nft), tokenId, 1 days);
        assertEq(buyer.balance, 98 ether); // 100 - 1 (refunded) - 2 (new offer)
        vm.stopPrank();
    }

    // ── Admin ───────────────────────────────────────────────────

    function testWithdrawFees() public {
        // Force an accumulated fee
        testListAndBuy();

        uint256 balBefore = feeRecipient.balance;
        marketplace.withdrawFees();
        assertEq(feeRecipient.balance - balBefore, 0.025 ether);
        assertEq(marketplace.accumulatedFees(), 0);
    }
}
