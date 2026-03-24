// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {UpgradeableBeacon} from "@openzeppelin/contracts/proxy/beacon/UpgradeableBeacon.sol";
import {BeaconProxy} from "@openzeppelin/contracts/proxy/beacon/BeaconProxy.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {SimpleNFTUpgradeable} from "../src/upgradeable/SimpleNFTUpgradeable.sol";

contract SimpleNFTUpgradeableTest is Test {
    SimpleNFTUpgradeable public impl;
    SimpleNFTUpgradeable public nft; // proxy, cast to implementation type
    address public owner;
    address public user1;
    address public user2;

    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        // Deploy implementation + ERC1967Proxy
        impl = new SimpleNFTUpgradeable();
        bytes memory initData = abi.encodeCall(SimpleNFTUpgradeable.initialize, (owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = SimpleNFTUpgradeable(address(proxy));
    }

    // ── Initialization ──────────────────────────────────────────

    function testInitializeState() public view {
        assertEq(nft.name(), "SimpleNFT");
        assertEq(nft.symbol(), "SNFT");
        assertEq(nft.owner(), owner);
    }

    function testCannotInitializeTwice() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        nft.initialize(user1);
    }

    function testCannotInitializeImplementation() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        impl.initialize(user1);
    }

    // ── Minting ─────────────────────────────────────────────────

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

    // ── Transfers ───────────────────────────────────────────────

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

    // ── Fuzz ────────────────────────────────────────────────────

    function testFuzzMinting(address recipient, string memory uri) public {
        vm.assume(recipient != address(0));
        vm.assume(recipient.code.length == 0);
        uint256 tokenId = nft.safeMint(recipient, uri);
        assertEq(nft.ownerOf(tokenId), recipient);
        assertEq(nft.tokenURI(tokenId), uri);
    }

    // ── Beacon proxy ────────────────────────────────────────────

    function testBeaconProxyDeployment() public {
        SimpleNFTUpgradeable beaconImpl = new SimpleNFTUpgradeable();
        UpgradeableBeacon beacon = new UpgradeableBeacon(address(beaconImpl), owner);

        bytes memory initData = abi.encodeCall(SimpleNFTUpgradeable.initialize, (owner));
        BeaconProxy bp = new BeaconProxy(address(beacon), initData);

        SimpleNFTUpgradeable beaconNft = SimpleNFTUpgradeable(address(bp));
        assertEq(beaconNft.name(), "SimpleNFT");
        assertEq(beaconNft.owner(), owner);

        uint256 tokenId = beaconNft.safeMint(user1, "beacon-uri");
        assertEq(beaconNft.ownerOf(tokenId), user1);
    }

    function testMultipleBeaconProxiesShareImpl() public {
        SimpleNFTUpgradeable beaconImpl = new SimpleNFTUpgradeable();
        UpgradeableBeacon beacon = new UpgradeableBeacon(address(beaconImpl), owner);

        // Deploy two proxies from same beacon
        bytes memory initData = abi.encodeCall(SimpleNFTUpgradeable.initialize, (owner));
        BeaconProxy bp1 = new BeaconProxy(address(beacon), initData);
        BeaconProxy bp2 = new BeaconProxy(address(beacon), initData);

        SimpleNFTUpgradeable nft1 = SimpleNFTUpgradeable(address(bp1));
        SimpleNFTUpgradeable nft2 = SimpleNFTUpgradeable(address(bp2));

        // Each has independent state
        nft1.safeMint(user1, "uri-1");
        nft2.safeMint(user2, "uri-2");

        assertEq(nft1.balanceOf(user1), 1);
        assertEq(nft1.balanceOf(user2), 0);
        assertEq(nft2.balanceOf(user1), 0);
        assertEq(nft2.balanceOf(user2), 1);
    }

    // ── Interface ───────────────────────────────────────────────

    function testSupportsERC721Interface() public view {
        assertTrue(nft.supportsInterface(0x80ac58cd)); // ERC721
    }

    function testSupportsERC165Interface() public view {
        assertTrue(nft.supportsInterface(0x01ffc9a7)); // ERC165
    }
}
