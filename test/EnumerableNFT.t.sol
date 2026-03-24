// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import {EnumerableNFT} from "../src/EnumerableNFT.sol";
import {IERC721Receiver} from "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";

// Malicious receiver that attempts reentrancy on safeTransferFrom
contract ReentrantReceiver is IERC721Receiver {
    EnumerableNFT public nft;
    address public attacker;
    uint256 public attackCount;
    uint256 public maxAttacks;
    bool public shouldAttack;

    constructor(address _nft) {
        nft = EnumerableNFT(_nft);
        attacker = msg.sender;
        maxAttacks = 3;
        shouldAttack = true;
    }

    function setAttack(bool _shouldAttack) external {
        shouldAttack = _shouldAttack;
    }

    function onERC721Received(address, address from, uint256 tokenId, bytes calldata)
        external
        override
        returns (bytes4)
    {
        if (shouldAttack && attackCount < maxAttacks) {
            attackCount++;
            // Try to transfer the token again during callback
            try nft.safeTransferFrom(address(this), attacker, tokenId) {
            // If this succeeds, reentrancy is possible
            }
                catch {
                // Expected to fail - token already transferred
            }
        }
        return IERC721Receiver.onERC721Received.selector;
    }
}

// Receiver that tries to mint during callback
contract MintingReceiver is IERC721Receiver {
    EnumerableNFT public nft;
    bool public attemptedMint;

    constructor(address _nft) {
        nft = EnumerableNFT(_nft);
    }

    function onERC721Received(address, address, uint256, bytes calldata) external override returns (bytes4) {
        // Try to mint during transfer callback (should fail - not owner)
        attemptedMint = true;
        try nft.safeMint(address(this), "malicious-uri") {
        // Should not succeed
        }
            catch {
            // Expected
        }
        return IERC721Receiver.onERC721Received.selector;
    }
}

// Receiver that reverts
contract RevertingReceiver is IERC721Receiver {
    function onERC721Received(address, address, uint256, bytes calldata) external pure override returns (bytes4) {
        revert("I don't want your NFT");
    }
}

// Receiver that returns wrong selector
contract WrongSelectorReceiver is IERC721Receiver {
    function onERC721Received(address, address, uint256, bytes calldata) external pure override returns (bytes4) {
        return bytes4(keccak256("wrong"));
    }
}

// Valid receiver for comparison
contract ValidReceiver is IERC721Receiver {
    uint256 public receivedCount;

    function onERC721Received(address, address, uint256, bytes calldata) external override returns (bytes4) {
        receivedCount++;
        return IERC721Receiver.onERC721Received.selector;
    }
}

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
            // forge-lint: disable-next-line(unsafe-typecast)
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
            // forge-lint: disable-next-line(unsafe-typecast)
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
            // forge-lint: disable-next-line(unsafe-typecast)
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

    // Transfer Tests

    function testTransferFrom() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.transferFrom(user1, user2, tokenId);

        assertEq(nft.ownerOf(tokenId), user2);
        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(user2), 1);
    }

    function testSafeTransferFrom() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.safeTransferFrom(user1, user2, tokenId);

        assertEq(nft.ownerOf(tokenId), user2);
        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(user2), 1);
    }

    function testTransferUpdatesEnumeration() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user1, "uri-2");

        assertEq(nft.balanceOf(user1), 3);
        assertEq(nft.tokenOfOwnerByIndex(user1, 0), 0);
        assertEq(nft.tokenOfOwnerByIndex(user1, 1), 1);
        assertEq(nft.tokenOfOwnerByIndex(user1, 2), 2);

        // Transfer middle token to user2
        vm.prank(user1);
        nft.transferFrom(user1, user2, 1);

        // Verify user1 now has 2 tokens
        assertEq(nft.balanceOf(user1), 2);
        // Verify user2 has 1 token
        assertEq(nft.balanceOf(user2), 1);
        assertEq(nft.tokenOfOwnerByIndex(user2, 0), 1);

        // Verify total supply unchanged
        assertEq(nft.tokenSupply(), 3);
    }

    function testRevertTransferFromNonOwner() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user2);
        vm.expectRevert();
        nft.transferFrom(user1, user2, tokenId);
    }

    function testRevertTransferToZeroAddress() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        vm.expectRevert();
        nft.transferFrom(user1, address(0), tokenId);
    }

    // Approval Tests

    function testApprove() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.approve(user2, tokenId);

        assertEq(nft.getApproved(tokenId), user2);
    }

    function testApprovedCanTransfer() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.approve(user2, tokenId);

        vm.prank(user2);
        nft.transferFrom(user1, user2, tokenId);

        assertEq(nft.ownerOf(tokenId), user2);
    }

    function testApprovalClearedAfterTransfer() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.approve(user2, tokenId);
        assertEq(nft.getApproved(tokenId), user2);

        vm.prank(user2);
        nft.transferFrom(user1, user2, tokenId);

        // Approval should be cleared after transfer
        assertEq(nft.getApproved(tokenId), address(0));
    }

    function testRevertApproveFromNonOwner() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user2);
        vm.expectRevert();
        nft.approve(user2, tokenId);
    }

    function testSetApprovalForAll() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");

        vm.prank(user1);
        nft.setApprovalForAll(user2, true);

        assertTrue(nft.isApprovedForAll(user1, user2));
    }

    function testOperatorCanTransferAll() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");

        vm.prank(user1);
        nft.setApprovalForAll(user2, true);

        // Operator can transfer any token
        vm.startPrank(user2);
        nft.transferFrom(user1, user2, 0);
        nft.transferFrom(user1, user2, 1);
        vm.stopPrank();

        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(user2), 2);
    }

    function testRevokeApprovalForAll() public {
        nft.safeMint(user1, "uri");

        vm.startPrank(user1);
        nft.setApprovalForAll(user2, true);
        assertTrue(nft.isApprovedForAll(user1, user2));

        nft.setApprovalForAll(user2, false);
        assertFalse(nft.isApprovedForAll(user1, user2));
        vm.stopPrank();

        // User2 can no longer transfer
        vm.prank(user2);
        vm.expectRevert();
        nft.transferFrom(user1, user2, 0);
    }

    // Fuzz Tests for Transfers

    function testFuzz_TransferUpdatesBalances(uint8 numTokens) public {
        numTokens = uint8(bound(numTokens, 1, 20));

        for (uint256 i = 0; i < numTokens; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        assertEq(nft.balanceOf(user1), numTokens);

        // Transfer half to user2
        uint256 toTransfer = numTokens / 2;
        vm.startPrank(user1);
        for (uint256 i = 0; i < toTransfer; i++) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        assertEq(nft.balanceOf(user1), numTokens - toTransfer);
        assertEq(nft.balanceOf(user2), toTransfer);
        assertEq(nft.tokenSupply(), numTokens);
    }

    function testFuzz_TransferPreservesEnumeration(uint8 numTokens) public {
        numTokens = uint8(bound(numTokens, 2, 30));

        for (uint256 i = 0; i < numTokens; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Transfer every other token to user2
        vm.startPrank(user1);
        for (uint256 i = 0; i < numTokens; i += 2) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        // Verify all tokens for user2 can still be enumerated
        uint256 user2Balance = nft.balanceOf(user2);
        for (uint256 i = 0; i < user2Balance; i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(user2, i);
            assertEq(nft.ownerOf(tokenId), user2);
        }

        // Verify all tokens for user1 can still be enumerated
        uint256 user1Balance = nft.balanceOf(user1);
        for (uint256 i = 0; i < user1Balance; i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(user1, i);
            assertEq(nft.ownerOf(tokenId), user1);
        }

        // Verify total supply unchanged
        assertEq(nft.tokenSupply(), numTokens);
    }

    function testFuzz_ApproveAndTransfer(address operator) public {
        vm.assume(operator != address(0));
        vm.assume(operator != user1);
        vm.assume(operator.code.length == 0);

        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.approve(operator, tokenId);

        assertEq(nft.getApproved(tokenId), operator);

        vm.prank(operator);
        nft.transferFrom(user1, operator, tokenId);

        assertEq(nft.ownerOf(tokenId), operator);
    }

    function testFuzz_OperatorTransferMultiple(uint8 numTokens, address operator) public {
        vm.assume(operator != address(0));
        vm.assume(operator != user1);
        vm.assume(operator.code.length == 0);

        numTokens = uint8(bound(numTokens, 1, 20));

        for (uint256 i = 0; i < numTokens; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        vm.prank(user1);
        nft.setApprovalForAll(operator, true);

        vm.startPrank(operator);
        for (uint256 i = 0; i < numTokens; i++) {
            nft.transferFrom(user1, operator, i);
        }
        vm.stopPrank();

        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(operator), numTokens);
    }

    // Access Control Tests

    function testOnlyOwnerCanMint() public {
        // Contract deployer (this) is the owner
        uint256 tokenId = nft.safeMint(user1, "uri");
        assertEq(nft.ownerOf(tokenId), user1);
    }

    function testRevertMintFromNonOwner() public {
        vm.prank(user1);
        vm.expectRevert();
        nft.safeMint(user1, "uri");
    }

    function testRevertMintFromNonOwnerToSelf() public {
        vm.prank(user2);
        vm.expectRevert();
        nft.safeMint(user2, "uri");
    }

    function testFuzz_RevertMintFromRandomAddress(address caller) public {
        vm.assume(caller != address(this)); // Not the owner
        vm.assume(caller != address(0));

        vm.prank(caller);
        vm.expectRevert();
        nft.safeMint(user1, "uri");
    }

    // Edge Case Tests

    function testMintToEOA() public {
        // Owner mints to an EOA
        address recipient = makeAddr("recipient");
        uint256 tokenId = nft.safeMint(recipient, "uri");
        assertEq(nft.ownerOf(tokenId), recipient);
        assertEq(nft.balanceOf(recipient), 1);
    }

    function testTransferToSelf() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.transferFrom(user1, user1, tokenId);

        // Ownership unchanged
        assertEq(nft.ownerOf(tokenId), user1);
        assertEq(nft.balanceOf(user1), 1);
    }

    function testApproveToSelfClearsApproval() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        // First approve user2
        vm.prank(user1);
        nft.approve(user2, tokenId);
        assertEq(nft.getApproved(tokenId), user2);

        // Approving self effectively clears the approval in OZ implementation
        // Actually in OZ 5.x, owner can approve themselves but it's a no-op
        vm.prank(user1);
        nft.approve(user1, tokenId);
        // The approval is set to user1 (owner)
        assertEq(nft.getApproved(tokenId), user1);
    }

    function testSetApprovalForAllToSelf() public {
        // In OZ 5.x, setApprovalForAll to self is allowed (though unusual)
        vm.prank(user1);
        nft.setApprovalForAll(user1, true);
        assertTrue(nft.isApprovedForAll(user1, user1));
    }

    function testRevertQueryOwnerOfNonexistentToken() public {
        vm.expectRevert();
        nft.ownerOf(999);
    }

    function testRevertQueryTokenURIOfNonexistentToken() public {
        vm.expectRevert();
        nft.tokenURI(999);
    }

    function testRevertApproveNonexistentToken() public {
        vm.expectRevert();
        nft.approve(user1, 999);
    }

    function testRevertTransferNonexistentToken() public {
        vm.prank(user1);
        vm.expectRevert();
        nft.transferFrom(user1, user2, 999);
    }

    function testEmptyURIAllowed() public {
        uint256 tokenId = nft.safeMint(user1, "");
        assertEq(nft.tokenURI(tokenId), "");
    }

    function testLongURIStorage() public {
        string memory longUri = "ipfs://QmYwAPJzv5CZsnAzt8auVZRn5WN6JJwQRniNmKkJLqW8Md"
            "/this/is/a/very/long/path/that/should/still/work/correctly/token.json";
        uint256 tokenId = nft.safeMint(user1, longUri);
        assertEq(nft.tokenURI(tokenId), longUri);
    }

    function testConsecutiveMintIds() public {
        uint256 id0 = nft.safeMint(user1, "uri-0");
        uint256 id1 = nft.safeMint(user1, "uri-1");
        uint256 id2 = nft.safeMint(user1, "uri-2");

        assertEq(id0, 0);
        assertEq(id1, 1);
        assertEq(id2, 2);
    }

    function testZeroBalanceEnumeration() public {
        // User with no tokens
        assertEq(nft.balanceOf(user1), 0);

        vm.expectRevert();
        nft.tokenOfOwnerByIndex(user1, 0);
    }

    function testEnumerationAfterAllTokensTransferred() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");

        // Transfer all tokens away
        vm.startPrank(user1);
        nft.transferFrom(user1, user2, 0);
        nft.transferFrom(user1, user2, 1);
        vm.stopPrank();

        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(user2), 2);

        // user1 enumeration should revert
        vm.expectRevert();
        nft.tokenOfOwnerByIndex(user1, 0);

        // user2 enumeration should work
        assertEq(nft.tokenOfOwnerByIndex(user2, 0), 0);
        assertEq(nft.tokenOfOwnerByIndex(user2, 1), 1);
    }

    function testDoubleApproval() public {
        uint256 tokenId = nft.safeMint(user1, "uri");
        address user3 = makeAddr("user3");

        vm.startPrank(user1);
        nft.approve(user2, tokenId);
        assertEq(nft.getApproved(tokenId), user2);

        // Approve different address, should overwrite
        nft.approve(user3, tokenId);
        assertEq(nft.getApproved(tokenId), user3);
        vm.stopPrank();

        // user2 can no longer transfer
        vm.prank(user2);
        vm.expectRevert();
        nft.transferFrom(user1, user2, tokenId);

        // user3 can transfer
        vm.prank(user3);
        nft.transferFrom(user1, user3, tokenId);
        assertEq(nft.ownerOf(tokenId), user3);
    }

    function testClearApproval() public {
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.startPrank(user1);
        nft.approve(user2, tokenId);
        assertEq(nft.getApproved(tokenId), user2);

        // Clear approval by approving zero address
        nft.approve(address(0), tokenId);
        assertEq(nft.getApproved(tokenId), address(0));
        vm.stopPrank();

        // user2 can no longer transfer
        vm.prank(user2);
        vm.expectRevert();
        nft.transferFrom(user1, user2, tokenId);
    }

    // supportsInterface Compliance Tests

    function testSupportsERC721Interface() public view {
        // ERC721 interface ID: 0x80ac58cd
        bytes4 erc721InterfaceId = 0x80ac58cd;
        assertTrue(nft.supportsInterface(erc721InterfaceId));
    }

    function testSupportsERC721MetadataInterface() public view {
        // ERC721Metadata interface ID: 0x5b5e139f
        bytes4 erc721MetadataInterfaceId = 0x5b5e139f;
        assertTrue(nft.supportsInterface(erc721MetadataInterfaceId));
    }

    function testSupportsERC721EnumerableInterface() public view {
        // ERC721Enumerable interface ID: 0x780e9d63
        bytes4 erc721EnumerableInterfaceId = 0x780e9d63;
        assertTrue(nft.supportsInterface(erc721EnumerableInterfaceId));
    }

    function testSupportsERC165Interface() public view {
        // ERC165 interface ID: 0x01ffc9a7
        bytes4 erc165InterfaceId = 0x01ffc9a7;
        assertTrue(nft.supportsInterface(erc165InterfaceId));
    }

    function testDoesNotSupportRandomInterface() public view {
        // Random interface ID that should not be supported
        bytes4 randomInterfaceId = 0xdeadbeef;
        assertFalse(nft.supportsInterface(randomInterfaceId));
    }

    function testDoesNotSupportERC1155Interface() public view {
        // ERC1155 interface ID: 0xd9b67a26
        bytes4 erc1155InterfaceId = 0xd9b67a26;
        assertFalse(nft.supportsInterface(erc1155InterfaceId));
    }

    function testFuzz_SupportsInterfaceConsistency(bytes4 interfaceId) public view {
        // Just verify the function doesn't revert for any input
        nft.supportsInterface(interfaceId);
    }

    // Combined interface check
    function testAllRequiredInterfaces() public view {
        // ERC165
        assertTrue(nft.supportsInterface(0x01ffc9a7));
        // ERC721
        assertTrue(nft.supportsInterface(0x80ac58cd));
        // ERC721Metadata
        assertTrue(nft.supportsInterface(0x5b5e139f));
        // ERC721Enumerable
        assertTrue(nft.supportsInterface(0x780e9d63));
    }

    // Reentrancy Tests

    function testReentrancyOnSafeTransfer() public {
        ReentrantReceiver malicious = new ReentrantReceiver(address(nft));
        uint256 tokenId = nft.safeMint(user1, "uri");

        // Transfer to malicious contract
        vm.prank(user1);
        nft.safeTransferFrom(user1, address(malicious), tokenId);

        // Token should be owned by malicious contract
        assertEq(nft.ownerOf(tokenId), address(malicious));
        // Attack count shows reentrancy was attempted
        assertGt(malicious.attackCount(), 0);
        // But the token is still safely with the malicious contract
        assertEq(nft.balanceOf(address(malicious)), 1);
    }

    function testReentrancyDoesNotCorruptState() public {
        ReentrantReceiver malicious = new ReentrantReceiver(address(nft));

        // Mint multiple tokens
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user1, "uri-2");

        uint256 supplyBefore = nft.tokenSupply();

        // Transfer one to malicious contract
        vm.prank(user1);
        nft.safeTransferFrom(user1, address(malicious), 1);

        // Supply should be unchanged
        assertEq(nft.tokenSupply(), supplyBefore);
        // Balances should be correct
        assertEq(nft.balanceOf(user1), 2);
        assertEq(nft.balanceOf(address(malicious)), 1);
    }

    function testMintingReceiverCannotMint() public {
        MintingReceiver malicious = new MintingReceiver(address(nft));
        uint256 tokenId = nft.safeMint(user1, "uri");

        uint256 supplyBefore = nft.tokenSupply();

        vm.prank(user1);
        nft.safeTransferFrom(user1, address(malicious), tokenId);

        // Mint attempt was made
        assertTrue(malicious.attemptedMint());
        // But supply didn't increase
        assertEq(nft.tokenSupply(), supplyBefore);
    }

    function testRevertingReceiverRevertsTransfer() public {
        RevertingReceiver malicious = new RevertingReceiver();
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        vm.expectRevert("I don't want your NFT");
        nft.safeTransferFrom(user1, address(malicious), tokenId);

        // Token still belongs to user1
        assertEq(nft.ownerOf(tokenId), user1);
    }

    function testWrongSelectorReceiverRevertsTransfer() public {
        WrongSelectorReceiver malicious = new WrongSelectorReceiver();
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        vm.expectRevert();
        nft.safeTransferFrom(user1, address(malicious), tokenId);

        // Token still belongs to user1
        assertEq(nft.ownerOf(tokenId), user1);
    }

    function testValidReceiverAcceptsTransfer() public {
        ValidReceiver receiver = new ValidReceiver();
        uint256 tokenId = nft.safeMint(user1, "uri");

        vm.prank(user1);
        nft.safeTransferFrom(user1, address(receiver), tokenId);

        assertEq(nft.ownerOf(tokenId), address(receiver));
        assertEq(receiver.receivedCount(), 1);
    }

    function testFuzz_ReentrancyWithMultipleTokens(uint8 numTokens) public {
        numTokens = uint8(bound(numTokens, 1, 10));
        ReentrantReceiver malicious = new ReentrantReceiver(address(nft));

        for (uint256 i = 0; i < numTokens; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        uint256 supplyBefore = nft.tokenSupply();

        // Transfer all to malicious contract
        vm.startPrank(user1);
        for (uint256 i = 0; i < numTokens; i++) {
            nft.safeTransferFrom(user1, address(malicious), i);
        }
        vm.stopPrank();

        // Invariants maintained
        assertEq(nft.tokenSupply(), supplyBefore);
        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(address(malicious)), numTokens);
    }

    // Invariant Tests

    function testInvariant_TotalSupplyEqualsTokenCount() public {
        // Mint some tokens
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user2, "uri-2");

        uint256 totalSupply = nft.tokenSupply();

        // Count tokens by iterating through tokenByIndex
        uint256 count = 0;
        for (uint256 i = 0; i < totalSupply; i++) {
            nft.tokenByIndex(i); // Should not revert
            count++;
        }

        assertEq(count, totalSupply);
    }

    function testInvariant_BalanceSumEqualsTotalSupply() public {
        // Mint to multiple users
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user2, "uri-2");
        address user3 = makeAddr("user3");
        nft.safeMint(user3, "uri-3");

        uint256 totalSupply = nft.tokenSupply();
        uint256 sumOfBalances = nft.balanceOf(user1) + nft.balanceOf(user2) + nft.balanceOf(user3);

        assertEq(sumOfBalances, totalSupply);
    }

    function testInvariant_OwnerEnumerationConsistent() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user1, "uri-2");

        uint256 balance = nft.balanceOf(user1);

        // All enumerated tokens should be owned by user1
        for (uint256 i = 0; i < balance; i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(user1, i);
            assertEq(nft.ownerOf(tokenId), user1);
        }
    }

    function testInvariant_TransferMaintainsSupply() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user2, "uri-2");

        uint256 supplyBefore = nft.tokenSupply();

        // Transfer tokens around
        vm.prank(user1);
        nft.transferFrom(user1, user2, 0);

        vm.prank(user2);
        nft.transferFrom(user2, user1, 2);

        // Supply unchanged
        assertEq(nft.tokenSupply(), supplyBefore);
    }

    function testFuzz_Invariant_SupplyAfterMints(uint8 numMints) public {
        numMints = uint8(bound(numMints, 1, 100));

        for (uint256 i = 0; i < numMints; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Invariant: totalSupply equals number of mints
        assertEq(nft.tokenSupply(), numMints);

        // Invariant: all tokens accessible by index
        for (uint256 i = 0; i < numMints; i++) {
            uint256 tokenId = nft.tokenByIndex(i);
            assertTrue(nft.ownerOf(tokenId) != address(0));
        }
    }

    function testFuzz_Invariant_SupplyAfterTransfers(uint8 numMints, uint8 numTransfers) public {
        numMints = uint8(bound(numMints, 2, 50));
        numTransfers = uint8(bound(numTransfers, 1, numMints));

        for (uint256 i = 0; i < numMints; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        uint256 supplyBefore = nft.tokenSupply();

        // Transfer some tokens
        vm.startPrank(user1);
        for (uint256 i = 0; i < numTransfers; i++) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        // Invariant: supply unchanged after transfers
        assertEq(nft.tokenSupply(), supplyBefore);

        // Invariant: balance sum equals supply
        assertEq(nft.balanceOf(user1) + nft.balanceOf(user2), supplyBefore);
    }

    function testInvariant_TokenIdUniqueness() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user2, "uri-2");

        uint256 totalSupply = nft.tokenSupply();

        // Collect all token IDs
        uint256[] memory tokenIds = new uint256[](totalSupply);
        for (uint256 i = 0; i < totalSupply; i++) {
            tokenIds[i] = nft.tokenByIndex(i);
        }

        // Check uniqueness
        for (uint256 i = 0; i < totalSupply; i++) {
            for (uint256 j = i + 1; j < totalSupply; j++) {
                assertTrue(tokenIds[i] != tokenIds[j], "Duplicate token ID found");
            }
        }
    }

    // Batch Operation Tests
    // Note: EnumerableNFT doesn't have batch functions, but we test
    // batch-like operations and their consistency

    function testBatchMint() public {
        uint256 batchSize = 10;
        uint256[] memory tokenIds = new uint256[](batchSize);

        for (uint256 i = 0; i < batchSize; i++) {
            tokenIds[i] = nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        assertEq(nft.tokenSupply(), batchSize);
        assertEq(nft.balanceOf(user1), batchSize);

        // Verify all token IDs are sequential
        for (uint256 i = 0; i < batchSize; i++) {
            assertEq(tokenIds[i], i);
        }
    }

    function testBatchTransfer() public {
        uint256 batchSize = 10;

        // Mint batch to user1
        for (uint256 i = 0; i < batchSize; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Transfer batch to user2
        vm.startPrank(user1);
        for (uint256 i = 0; i < batchSize; i++) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(user2), batchSize);
        assertEq(nft.tokenSupply(), batchSize);
    }

    function testBatchApproveAndTransfer() public {
        uint256 batchSize = 5;
        address operator = makeAddr("operator");

        // Mint batch to user1
        for (uint256 i = 0; i < batchSize; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Approve operator for all
        vm.prank(user1);
        nft.setApprovalForAll(operator, true);

        // Operator transfers all
        vm.startPrank(operator);
        for (uint256 i = 0; i < batchSize; i++) {
            nft.transferFrom(user1, operator, i);
        }
        vm.stopPrank();

        assertEq(nft.balanceOf(user1), 0);
        assertEq(nft.balanceOf(operator), batchSize);
    }

    function testBatchSafeTransferToContract() public {
        ValidReceiver receiver = new ValidReceiver();
        uint256 batchSize = 5;

        // Mint batch
        for (uint256 i = 0; i < batchSize; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Safe transfer batch
        vm.startPrank(user1);
        for (uint256 i = 0; i < batchSize; i++) {
            nft.safeTransferFrom(user1, address(receiver), i);
        }
        vm.stopPrank();

        assertEq(nft.balanceOf(address(receiver)), batchSize);
        assertEq(receiver.receivedCount(), batchSize);
    }

    function testFuzz_BatchOperations(uint8 batchSize) public {
        batchSize = uint8(bound(batchSize, 1, 30));

        // Batch mint
        for (uint256 i = 0; i < batchSize; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        assertEq(nft.tokenSupply(), batchSize);
        assertEq(nft.balanceOf(user1), batchSize);

        // Batch transfer half
        uint256 halfBatch = batchSize / 2;
        vm.startPrank(user1);
        for (uint256 i = 0; i < halfBatch; i++) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        // Verify state
        assertEq(nft.tokenSupply(), batchSize);
        assertEq(nft.balanceOf(user1), batchSize - halfBatch);
        assertEq(nft.balanceOf(user2), halfBatch);

        // Verify enumeration consistency
        for (uint256 i = 0; i < nft.balanceOf(user2); i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(user2, i);
            assertEq(nft.ownerOf(tokenId), user2);
        }
    }

    function testBatchMintToMultipleRecipients() public {
        address[] memory recipients = new address[](5);
        recipients[0] = makeAddr("r0");
        recipients[1] = makeAddr("r1");
        recipients[2] = makeAddr("r2");
        recipients[3] = makeAddr("r3");
        recipients[4] = makeAddr("r4");

        // Mint 2 tokens to each recipient
        for (uint256 i = 0; i < recipients.length; i++) {
            nft.safeMint(recipients[i], string(abi.encodePacked("uri-", vm.toString(i * 2))));
            nft.safeMint(recipients[i], string(abi.encodePacked("uri-", vm.toString(i * 2 + 1))));
        }

        // Verify
        assertEq(nft.tokenSupply(), 10);
        for (uint256 i = 0; i < recipients.length; i++) {
            assertEq(nft.balanceOf(recipients[i]), 2);
        }
    }

    function testBatchEnumerationAfterComplexOperations() public {
        // Mint 10 tokens to user1
        for (uint256 i = 0; i < 10; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        // Transfer tokens 0, 2, 4, 6, 8 to user2
        vm.startPrank(user1);
        for (uint256 i = 0; i < 10; i += 2) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        // Transfer tokens 1, 3 from user1 to user2
        vm.startPrank(user1);
        nft.transferFrom(user1, user2, 1);
        nft.transferFrom(user1, user2, 3);
        vm.stopPrank();

        // Now user1 has: 5, 7, 9 (3 tokens)
        // user2 has: 0, 2, 4, 6, 8, 1, 3 (7 tokens)

        assertEq(nft.balanceOf(user1), 3);
        assertEq(nft.balanceOf(user2), 7);
        assertEq(nft.tokenSupply(), 10);

        // Verify all user1 tokens are enumerable
        for (uint256 i = 0; i < nft.balanceOf(user1); i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(user1, i);
            assertEq(nft.ownerOf(tokenId), user1);
        }

        // Verify all user2 tokens are enumerable
        for (uint256 i = 0; i < nft.balanceOf(user2); i++) {
            uint256 tokenId = nft.tokenOfOwnerByIndex(user2, i);
            assertEq(nft.ownerOf(tokenId), user2);
        }
    }
}
