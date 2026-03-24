// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {MultiArtistRoyaltyNFT} from "../src/upgradeable/MultiArtistRoyaltyNFT.sol";

contract MultiArtistRoyaltyNFTTest is Test {
    MultiArtistRoyaltyNFT public impl;
    MultiArtistRoyaltyNFT public nft;
    address public owner;
    address public defaultReceiver;
    address public user1;
    address public artist1;
    address public artist2;

    function setUp() public {
        owner = address(this);
        defaultReceiver = makeAddr("defaultReceiver");
        user1 = makeAddr("user1");
        artist1 = makeAddr("artist1");
        artist2 = makeAddr("artist2");

        impl = new MultiArtistRoyaltyNFT();
        bytes memory initData = abi.encodeCall(
            MultiArtistRoyaltyNFT.initialize,
            (owner, defaultReceiver, 500) // 5 %
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = MultiArtistRoyaltyNFT(address(proxy));
    }

    function testInitialization() public view {
        assertEq(nft.name(), "MultiArtistRoyaltyNFT");
        assertEq(nft.owner(), owner);
    }

    function testDefaultRoyalty() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://default");
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, defaultReceiver);
        assertEq(royalty, 0.05 ether);
    }

    function testMintWithRoyalty() public {
        uint256 tokenId = nft.mintWithRoyalty(user1, "ipfs://artist1", artist1, 1000); // 10 %
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, artist1);
        assertEq(royalty, 0.1 ether);
    }

    function testSetTokenRoyalty() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://default");
        nft.setTokenRoyalty(tokenId, artist2, 250); // 2.5 %
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, artist2);
        assertEq(royalty, 0.025 ether);
    }

    function testResetTokenRoyalty() public {
        uint256 tokenId = nft.mintWithRoyalty(user1, "ipfs://artist1", artist1, 1000);
        nft.resetTokenRoyalty(tokenId);
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, defaultReceiver);
        assertEq(royalty, 0.05 ether);
    }

    function testUpdateDefaultRoyalty() public {
        nft.setDefaultRoyalty(user1, 1000); // 10 %
        uint256 tokenId = nft.safeMint(artist1, "ipfs://test");
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, user1);
        assertEq(royalty, 0.1 ether);
    }

    function testDeleteDefaultRoyalty() public {
        nft.deleteDefaultRoyalty();
        uint256 tokenId = nft.safeMint(artist1, "ipfs://test");
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, address(0));
        assertEq(royalty, 0);
    }
}
