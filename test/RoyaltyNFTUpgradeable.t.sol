// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {UpgradeableBeacon} from "@openzeppelin/contracts/proxy/beacon/UpgradeableBeacon.sol";
import {BeaconProxy} from "@openzeppelin/contracts/proxy/beacon/BeaconProxy.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {RoyaltyNFTUpgradeable} from "../src/upgradeable/RoyaltyNFTUpgradeable.sol";

contract RoyaltyNFTUpgradeableTest is Test {
    RoyaltyNFTUpgradeable public impl;
    RoyaltyNFTUpgradeable public nft;
    address public owner;
    address public user1;

    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");

        impl = new RoyaltyNFTUpgradeable();
        bytes memory initData = abi.encodeCall(
            RoyaltyNFTUpgradeable.initialize,
            (owner, owner, 500) // 5 % royalty to owner
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = RoyaltyNFTUpgradeable(address(proxy));
    }

    // ── Initialization ──────────────────────────────────────────

    function testInitializeState() public view {
        assertEq(nft.name(), "RoyaltyNFT");
        assertEq(nft.symbol(), "RNFT");
        assertEq(nft.owner(), owner);
    }

    function testCannotInitializeTwice() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        nft.initialize(user1, user1, 500);
    }

    function testCannotInitializeImplementation() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        impl.initialize(user1, user1, 500);
    }

    // ── Royalty math ────────────────────────────────────────────

    function testRoyaltyInfo() public {
        uint256 tokenId = nft.safeMint(user1, "ipfs://uri");
        uint256 salePrice = 1 ether;

        (address receiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, salePrice);
        assertEq(receiver, owner);
        assertEq(royaltyAmount, 0.05 ether); // 5 %
    }

    function testCustomRoyaltyRate() public {
        // Deploy a new proxy with 10 % royalty
        RoyaltyNFTUpgradeable impl2 = new RoyaltyNFTUpgradeable();
        bytes memory initData = abi.encodeCall(
            RoyaltyNFTUpgradeable.initialize,
            (owner, user1, 1000) // 10 % to user1
        );
        ERC1967Proxy proxy2 = new ERC1967Proxy(address(impl2), initData);
        RoyaltyNFTUpgradeable nft2 = RoyaltyNFTUpgradeable(address(proxy2));

        uint256 tokenId = nft2.safeMint(user1, "ipfs://uri");
        (address receiver, uint256 royaltyAmount) = nft2.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, user1);
        assertEq(royaltyAmount, 0.1 ether);
    }

    // ── Fuzz ────────────────────────────────────────────────────

    function testFuzzRoyaltyMath(uint96 bps, uint256 salePrice) public {
        bps = uint96(bound(bps, 1, 10_000));
        salePrice = bound(salePrice, 0, type(uint128).max);

        RoyaltyNFTUpgradeable impl2 = new RoyaltyNFTUpgradeable();
        bytes memory initData = abi.encodeCall(RoyaltyNFTUpgradeable.initialize, (owner, owner, bps));
        ERC1967Proxy proxy2 = new ERC1967Proxy(address(impl2), initData);
        RoyaltyNFTUpgradeable nft2 = RoyaltyNFTUpgradeable(address(proxy2));

        uint256 tokenId = nft2.safeMint(user1, "uri");
        (address receiver, uint256 royaltyAmount) = nft2.royaltyInfo(tokenId, salePrice);
        assertEq(receiver, owner);
        assertEq(royaltyAmount, (salePrice * bps) / 10_000);
    }

    // ── Beacon proxy ────────────────────────────────────────────

    function testBeaconProxyDeployment() public {
        RoyaltyNFTUpgradeable bImpl = new RoyaltyNFTUpgradeable();
        UpgradeableBeacon beacon = new UpgradeableBeacon(address(bImpl), owner);

        bytes memory initData = abi.encodeCall(RoyaltyNFTUpgradeable.initialize, (owner, owner, 500));
        BeaconProxy bp = new BeaconProxy(address(beacon), initData);
        RoyaltyNFTUpgradeable beaconNft = RoyaltyNFTUpgradeable(address(bp));

        assertEq(beaconNft.name(), "RoyaltyNFT");

        uint256 tokenId = beaconNft.safeMint(user1, "beacon-uri");
        (address receiver, uint256 royaltyAmount) = beaconNft.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, owner);
        assertEq(royaltyAmount, 0.05 ether);
    }

    // ── Interface ───────────────────────────────────────────────

    function testSupportsERC2981Interface() public view {
        assertTrue(nft.supportsInterface(0x2a55205a)); // ERC2981
    }

    function testSupportsERC721Interface() public view {
        assertTrue(nft.supportsInterface(0x80ac58cd)); // ERC721
    }
}
