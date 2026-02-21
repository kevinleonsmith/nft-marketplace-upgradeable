// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import {EnumerableNFT} from "../src/EnumerableNFT.sol";

contract EnumerableNFTTest is Test {
    EnumerableNFT public nft;
    address public user1 = makeAddr("user1");
    address public user2 = makeAddr("user2");

    function setUp() public {
        nft = new EnumerableNFT();
    }

    function testEnumeration() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://test-uri");
        assertEq(nft.ownerOf(tokenId), user1);
        assertEq(nft.tokenURI(tokenId), "ipfs://test-uri");
    }

    function testMintIncrementsTokenId() public {
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user1, "iuri-2");
        nft.safeMint(user2, "uri-3");

        assertEq(nft.tokenSupply(), 3);
        assertEq(nft.balanceOf(user1), 2);

        // Enum index is zero-based for the owner's list
        assertEq(nft.tokenOfOwnerByIndex(user1, 0), 0);
    }

    // Fuzz Tests

    function testFuzz_MintToRandomAddresses(uint8 numMints) public {
        // Bound to reasonable number to avoid gas issues
        numMints = uint8(bound(numMints, 1, 50));

        for (uint256 i = 0; i < numMints; i++) {
            address recipient = address(uint160(i + 1));
            nft.safeMint(recipient, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Verify total supply matches mints
        assertEq(nft.tokenSupply(), numMints);

        // Verify each token can be enumerated by index
        for (uint256 i = 0; i < numMints; i++) {
            uint256 tokenId = nft.tokenByIndex(i);
            assertEq(tokenId, i);
        }
    }

    function testFuzz_MintMultipleToSameAddress(uint8 numMints, address recipient) public {
        vm.assume(recipient != address(0));
        vm.assume(recipient.code.length == 0); // Not a contract

        numMints = uint8(bound(numMints, 1, 50));

        for (uint256 i = 0; i < numMints; i++) {
            nft.safeMint(recipient, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Verify balance
        assertEq(nft.balanceOf(recipient), numMints);
        assertEq(nft.tokenSupply(), numMints);

        // Verify each token owned by recipient can be enumerated
        for (uint256 i = 0; i < numMints; i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(recipient, i);
            assertEq(nft.ownerOf(tokenId), recipient);
            assertEq(tokenId, i);
        }
    }

    function testFuzz_EnumerationConsistency(uint8 numUsers, uint8 tokensPerUser) public {
        numUsers = uint8(bound(numUsers, 1, 20));
        tokensPerUser = uint8(bound(tokensPerUser, 1, 10));

        uint256 totalMinted = 0;

        // Mint tokens to multiple users
        for (uint256 i = 0; i < numUsers; i++) {
            address user = address(uint160(i + 100));
            for (uint256 j = 0; j < tokensPerUser; j++) {
                nft.safeMint(user, string(abi.encodePacked("uri-", vm.toString(totalMinted))));
                totalMinted++;
            }
        }

        // Verify total supply
        assertEq(nft.tokenSupply(), totalMinted);
        assertEq(nft.tokenSupply(), uint256(numUsers) * uint256(tokensPerUser));

        // Verify each user's balance and enumeration
        for (uint256 i = 0; i < numUsers; i++) {
            address user = address(uint160(i + 100));
            assertEq(nft.balanceOf(user), tokensPerUser);

            // Verify all tokens for this user can be enumerated
            for (uint256 j = 0; j < tokensPerUser; j++) {
                uint256 tokenId = nft.tokenOfOwnerByIndex(user, j);
                assertEq(nft.ownerOf(tokenId), user);
            }
        }
    }

    function testFuzz_TokenByIndexMatchesTotalSupply(uint8 numMints) public {
        numMints = uint8(bound(numMints, 1, 100));

        // Mint tokens
        for (uint256 i = 0; i < numMints; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        uint256 supply = nft.tokenSupply();
        assertEq(supply, numMints);

        // Verify we can enumerate all tokens by global index
        for (uint256 i = 0; i < supply; i++) {
            uint256 tokenId = nft.tokenByIndex(i);
            // Token ID should be sequential
            assertEq(tokenId, i);
            // Token should exist and have an owner
            assertTrue(nft.ownerOf(tokenId) != address(0));
        }
    }

    function testFuzz_RevertOnInvalidOwnerIndex(address owner, uint256 invalidIndex) public {
        vm.assume(owner != address(0));
        vm.assume(owner.code.length == 0);

        // Mint a small number of tokens
        uint8 numTokens = 5;
        for (uint256 i = 0; i < numTokens; i++) {
            nft.safeMint(owner, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Bound invalidIndex to be >= balance
        invalidIndex = bound(invalidIndex, numTokens, type(uint256).max);

        // Should revert when accessing index >= balance
        vm.expectRevert();
        nft.tokenOfOwnerByIndex(owner, invalidIndex);
    }

    function testFuzz_RevertOnInvalidGlobalIndex(uint8 numMints, uint256 invalidIndex) public {
        numMints = uint8(bound(numMints, 1, 50));

        // Mint tokens
        for (uint256 i = 0; i < numMints; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Bound invalidIndex to be >= totalSupply
        invalidIndex = bound(invalidIndex, numMints, type(uint256).max);

        // Should revert when accessing index >= totalSupply
        vm.expectRevert();
        nft.tokenByIndex(invalidIndex);
    }
}