// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {UpgradeableBeacon} from "@openzeppelin/contracts/proxy/beacon/UpgradeableBeacon.sol";
import {BeaconProxy} from "@openzeppelin/contracts/proxy/beacon/BeaconProxy.sol";

import {SimpleNFTUpgradeable} from "../src/upgradeable/SimpleNFTUpgradeable.sol";
import {RoyaltyNFTUpgradeable} from "../src/upgradeable/RoyaltyNFTUpgradeable.sol";
import {EnumerableNFTUpgradeable} from "../src/upgradeable/EnumerableNFTUpgradeable.sol";

/// @title DeployUpgradeable
/// @notice Forge script demonstrating three proxy deployment patterns:
///         1. ERC-1967 transparent proxy (one-off instance)
///         2. Beacon proxy (many instances, single upgrade point)
///         3. Beacon proxy with EnumerableNFT for supply tracking
contract DeployUpgradeable is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        vm.startBroadcast(deployerPrivateKey);

        // ── 1. ERC-1967 transparent proxy ─ SimpleNFT ───────────
        SimpleNFTUpgradeable simpleImpl = new SimpleNFTUpgradeable();
        bytes memory simpleInit = abi.encodeCall(SimpleNFTUpgradeable.initialize, (deployer));
        ERC1967Proxy simpleProxy = new ERC1967Proxy(address(simpleImpl), simpleInit);
        console.log("SimpleNFT  implementation:", address(simpleImpl));
        console.log("SimpleNFT  proxy:         ", address(simpleProxy));

        // ── 2. Beacon proxy ─ RoyaltyNFT ───────────────────────
        RoyaltyNFTUpgradeable royaltyImpl = new RoyaltyNFTUpgradeable();
        UpgradeableBeacon royaltyBeacon = new UpgradeableBeacon(address(royaltyImpl), deployer);
        bytes memory royaltyInit = abi.encodeCall(
            RoyaltyNFTUpgradeable.initialize,
            (deployer, deployer, 500) // 5 % royalty
        );
        BeaconProxy royaltyProxy = new BeaconProxy(address(royaltyBeacon), royaltyInit);
        console.log("RoyaltyNFT implementation:", address(royaltyImpl));
        console.log("RoyaltyNFT beacon:        ", address(royaltyBeacon));
        console.log("RoyaltyNFT proxy:         ", address(royaltyProxy));

        // ── 3. Beacon proxy ─ EnumerableNFT (supply tracking) ──
        EnumerableNFTUpgradeable enumImpl = new EnumerableNFTUpgradeable();
        UpgradeableBeacon enumBeacon = new UpgradeableBeacon(address(enumImpl), deployer);
        bytes memory enumInit = abi.encodeCall(EnumerableNFTUpgradeable.initialize, (deployer));
        BeaconProxy enumProxy = new BeaconProxy(address(enumBeacon), enumInit);
        console.log("EnumNFT    implementation:", address(enumImpl));
        console.log("EnumNFT    beacon:        ", address(enumBeacon));
        console.log("EnumNFT    proxy:         ", address(enumProxy));

        vm.stopBroadcast();
    }
}
