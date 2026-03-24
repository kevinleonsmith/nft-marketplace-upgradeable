// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {CreatorDropNFT} from "../src/upgradeable/CreatorDropNFT.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

contract CreatorDropNFTTest is Test {
    CreatorDropNFT public impl;
    CreatorDropNFT public nft;
    address public owner;
    address public user1;
    address public user2;

    uint256 public signerPrivateKey;
    address public signer;

    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        signerPrivateKey = 0x1234;
        signer = vm.addr(signerPrivateKey);

        impl = new CreatorDropNFT();
        bytes memory initData = abi.encodeCall(
            CreatorDropNFT.initialize,
            (owner, "CreatorDrop", "CDROP", 10) // admin, name, symbol, maxSupply=10
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = CreatorDropNFT(address(proxy));

        // Grant SIGNER_ROLE to `signer`
        nft.grantRole(nft.SIGNER_ROLE(), signer);
    }

    // ── Direct Minting ──────────────────────────────────────────

    function testDirectMintByAdmin() public {
        uint256 id = nft.mint(user1, "ipfs://meta1");
        assertEq(nft.ownerOf(id), user1);
        assertEq(nft.tokenURI(id), "ipfs://meta1");
        assertEq(nft.totalSupply(), 1);
    }

    function testCannotMintWithoutRole() public {
        vm.prank(user1);
        vm.expectRevert();
        nft.mint(user1, "ipfs://meta");
    }

    function testBatchMint() public {
        address[] memory recipients = new address[](3);
        recipients[0] = user1;
        recipients[1] = user2;
        recipients[2] = user1;

        string[] memory uris = new string[](3);
        uris[0] = "uri1";
        uris[1] = "uri2";
        uris[2] = "uri3";

        nft.mintBatch(recipients, uris);
        assertEq(nft.totalSupply(), 3);
        assertEq(nft.balanceOf(user1), 2);
        assertEq(nft.balanceOf(user2), 1);
    }

    // ── Signature Minting ───────────────────────────────────────

    function testSignatureMinting() public {
        uint256 nonce = 123;
        string memory uri = "ipfs://trustless";

        // Construct the struct hash
        bytes32 structHash = keccak256(abi.encode(nft.MINT_VOUCHER_TYPEHASH(), user2, keccak256(bytes(uri)), nonce));

        // Sign it with EIP-712 typing
        bytes32 digest = MessageHashUtils.toTypedDataHash(nft.domainSeparatorV4(), structHash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        // user2 calls it themselves with the signature
        vm.prank(user2);
        uint256 tokenId = nft.mintWithSignature(user2, uri, nonce, signature);

        assertEq(nft.ownerOf(tokenId), user2);
        assertEq(nft.tokenURI(tokenId), uri);
        assertTrue(nft.usedNonces(nonce));
    }

    function testCannotReplaySignature() public {
        uint256 nonce = 456;
        string memory uri = "ipfs://trustless";

        bytes32 structHash = keccak256(abi.encode(nft.MINT_VOUCHER_TYPEHASH(), user2, keccak256(bytes(uri)), nonce));
        bytes32 digest = MessageHashUtils.toTypedDataHash(nft.domainSeparatorV4(), structHash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        nft.mintWithSignature(user2, uri, nonce, signature);

        vm.expectRevert(CreatorDropNFT.NonceAlreadyUsed.selector);
        nft.mintWithSignature(user2, uri, nonce, signature);
    }

    function testMaxSupply() public {
        // Mint up to the max (10)
        for (uint256 i = 0; i < 10; i++) {
            nft.mint(user1, "uri");
        }
        vm.expectRevert(CreatorDropNFT.MaxSupplyReached.selector);
        nft.mint(user1, "uri-11");
    }
}
