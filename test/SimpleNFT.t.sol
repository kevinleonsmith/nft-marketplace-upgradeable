// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {SimpleNFT} from "../src/SimpleNFT.sol";

contract SimpleNFTTest is Test {
    SimpleNFT public nft;
    address public owner;
    address public user1;
    address public user2;

    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        nft = new SimpleNFT();
    }

    function testMintBasic() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://test-uri");
        assertEq(nft.ownerOf(tokenId), user1);
        assertEq(nft.tokenURI(tokenId), "ipfs://test-uri");
    }

    function testMintIncrementsTokenId() public {
        uint256 tokenId1 = nft.safeMint(user1, "ipfs://test-uri-1");
        uint256 tokenId2 = nft.safeMint(user2, "ipfs://test-uri-2");
        assertEq(tokenId1, 0);
        assertEq(tokenId2, 1);
    }

    function testOnlyOwnerCanMint() public {
        vm.prank(user1);
        vm.expectRevert();
        nft.safeMint(user1, "ipfs://test-uri");
    }

    function testTransferOwnership() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://test-uri");
        vm.prank(user1);
        nft.transferFrom(user1, user2, tokenId);

        assertEq(nft.ownerOf(tokenId), user2);
    }

    function testApproveAndTransfer() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://test-uri");

        vm.prank(user1);
        nft.approve(user2, tokenId);

        vm.prank(user2);
        nft.transferFrom(user1, user2, tokenId);

        assertEq(nft.ownerOf(tokenId), user2);
    }

    function testFuzzMinting(address recipient, string memory uri) public {
        vm.assume(recipient != address(0));
        vm.assume(recipient.code.length == 0);

        uint256 tokenId = nft.safeMint(recipient, uri);
        assertEq(nft.ownerOf(tokenId), recipient);
        assertEq(nft.tokenURI(tokenId), uri);
    }
}
