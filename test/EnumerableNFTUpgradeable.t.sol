// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {UpgradeableBeacon} from "@openzeppelin/contracts/proxy/beacon/UpgradeableBeacon.sol";
import {BeaconProxy} from "@openzeppelin/contracts/proxy/beacon/BeaconProxy.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {EnumerableNFTUpgradeable} from "../src/upgradeable/EnumerableNFTUpgradeable.sol";

contract EnumerableNFTUpgradeableTest is Test {
    EnumerableNFTUpgradeable public impl;
    EnumerableNFTUpgradeable public nft;
    address public owner;
    address public user1;
    address public user2;

    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        impl = new EnumerableNFTUpgradeable();
        bytes memory initData = abi.encodeCall(EnumerableNFTUpgradeable.initialize, (owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = EnumerableNFTUpgradeable(address(proxy));
    }

    // ── Initialization ──────────────────────────────────────────

    function testInitializeState() public view {
        assertEq(nft.name(), "EnumerableNFT");
        assertEq(nft.symbol(), "ENFT");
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

    // ── Minting & enumeration ───────────────────────────────────

    function testEnumeration() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://test-uri");
        assertEq(nft.ownerOf(tokenId), user1);
        assertEq(nft.tokenURI(tokenId), "ipfs://test-uri");
    }

    function testMintIncrementsTokenId() public {
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user1, "uri-2");
        nft.safeMint(user2, "uri-3");

        assertEq(nft.tokenSupply(), 3);
        assertEq(nft.balanceOf(user1), 2);
        assertEq(nft.tokenOfOwnerByIndex(user1, 0), 0);
    }

    function testOnlyOwnerCanMint() public {
        vm.prank(user1);
        vm.expectRevert();
        nft.safeMint(user1, "uri");
    }

    // ── Transfers ───────────────────────────────────────────────

    function testTransferUpdatesEnumeration() public {
        nft.safeMint(user1, "uri-0");
        nft.safeMint(user1, "uri-1");
        nft.safeMint(user1, "uri-2");

        vm.prank(user1);
        nft.transferFrom(user1, user2, 1);

        assertEq(nft.balanceOf(user1), 2);
        assertEq(nft.balanceOf(user2), 1);
        assertEq(nft.tokenOfOwnerByIndex(user2, 0), 1);
        assertEq(nft.tokenSupply(), 3);
    }

    // ── Fuzz ────────────────────────────────────────────────────

    function testFuzzMintToRandomAddresses(uint8 numMints) public {
        numMints = uint8(bound(numMints, 1, 50));

        for (uint256 i = 0; i < numMints; i++) {
            // forge-lint: disable-next-line(unsafe-typecast)
            address recipient = address(uint160(i + 1));
            nft.safeMint(recipient, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        assertEq(nft.tokenSupply(), numMints);

        for (uint256 i = 0; i < numMints; i++) {
            uint256 tokenId = nft.tokenByIndex(i);
            assertEq(tokenId, i);
        }
    }

    function testFuzzSupplyAfterTransfers(uint8 numMints, uint8 numTransfers) public {
        numMints = uint8(bound(numMints, 2, 50));
        numTransfers = uint8(bound(numTransfers, 1, numMints));

        for (uint256 i = 0; i < numMints; i++) {
            nft.safeMint(user1, string(abi.encodePacked("uri-", vm.toString(i))));
        }

        uint256 supplyBefore = nft.tokenSupply();

        vm.startPrank(user1);
        for (uint256 i = 0; i < numTransfers; i++) {
            nft.transferFrom(user1, user2, i);
        }
        vm.stopPrank();

        assertEq(nft.tokenSupply(), supplyBefore);
        assertEq(nft.balanceOf(user1) + nft.balanceOf(user2), supplyBefore);
    }

    // ── Beacon proxy ────────────────────────────────────────────

    function testBeaconProxyDeployment() public {
        EnumerableNFTUpgradeable bImpl = new EnumerableNFTUpgradeable();
        UpgradeableBeacon beacon = new UpgradeableBeacon(address(bImpl), owner);

        bytes memory initData = abi.encodeCall(EnumerableNFTUpgradeable.initialize, (owner));
        BeaconProxy bp = new BeaconProxy(address(beacon), initData);

        EnumerableNFTUpgradeable beaconNft = EnumerableNFTUpgradeable(address(bp));
        assertEq(beaconNft.name(), "EnumerableNFT");

        beaconNft.safeMint(user1, "beacon-uri");
        assertEq(beaconNft.tokenSupply(), 1);
        assertEq(beaconNft.tokenByIndex(0), 0);
    }

    function testMultipleBeaconProxiesIndependentState() public {
        EnumerableNFTUpgradeable bImpl = new EnumerableNFTUpgradeable();
        UpgradeableBeacon beacon = new UpgradeableBeacon(address(bImpl), owner);

        bytes memory initData = abi.encodeCall(EnumerableNFTUpgradeable.initialize, (owner));

        BeaconProxy bp1 = new BeaconProxy(address(beacon), initData);
        BeaconProxy bp2 = new BeaconProxy(address(beacon), initData);

        EnumerableNFTUpgradeable nft1 = EnumerableNFTUpgradeable(address(bp1));
        EnumerableNFTUpgradeable nft2 = EnumerableNFTUpgradeable(address(bp2));

        nft1.safeMint(user1, "uri-1");
        nft1.safeMint(user1, "uri-2");
        nft2.safeMint(user2, "uri-3");

        assertEq(nft1.tokenSupply(), 2);
        assertEq(nft2.tokenSupply(), 1);
    }

    // ── Interface ───────────────────────────────────────────────

    function testSupportsERC721EnumerableInterface() public view {
        assertTrue(nft.supportsInterface(0x780e9d63)); // ERC721Enumerable
    }

    function testSupportsERC721Interface() public view {
        assertTrue(nft.supportsInterface(0x80ac58cd)); // ERC721
    }

    function testAllRequiredInterfaces() public view {
        assertTrue(nft.supportsInterface(0x01ffc9a7)); // ERC165
        assertTrue(nft.supportsInterface(0x80ac58cd)); // ERC721
        assertTrue(nft.supportsInterface(0x5b5e139f)); // ERC721Metadata
        assertTrue(nft.supportsInterface(0x780e9d63)); // ERC721Enumerable
    }
}
