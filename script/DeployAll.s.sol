// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {SimpleNFTUpgradeable} from "../src/upgradeable/SimpleNFTUpgradeable.sol";
import {EnumerableNFTUpgradeable} from "../src/upgradeable/EnumerableNFTUpgradeable.sol";
import {RoyaltyNFTUpgradeable} from "../src/upgradeable/RoyaltyNFTUpgradeable.sol";
import {NFTMarketplace} from "../src/upgradeable/NFTMarketplace.sol";
import {MultiArtistRoyaltyNFT} from "../src/upgradeable/MultiArtistRoyaltyNFT.sol";
import {CreatorDropNFT} from "../src/upgradeable/CreatorDropNFT.sol";

contract DeployAll is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        vm.startBroadcast(deployerPrivateKey);

        // Deploy SimpleNFT
        SimpleNFTUpgradeable simpleImpl = new SimpleNFTUpgradeable();
        ERC1967Proxy simpleProxy =
            new ERC1967Proxy(address(simpleImpl), abi.encodeCall(SimpleNFTUpgradeable.initialize, (deployer)));
        console.log("NEXT_PUBLIC_SIMPLE_NFT=", address(simpleProxy));

        // Deploy EnumerableNFT
        EnumerableNFTUpgradeable enumImpl = new EnumerableNFTUpgradeable();
        ERC1967Proxy enumProxy =
            new ERC1967Proxy(address(enumImpl), abi.encodeCall(EnumerableNFTUpgradeable.initialize, (deployer)));
        console.log("NEXT_PUBLIC_ENUMERABLE_NFT=", address(enumProxy));

        // Deploy RoyaltyNFT (5% royalty)
        RoyaltyNFTUpgradeable royaltyImpl = new RoyaltyNFTUpgradeable();
        ERC1967Proxy royaltyProxy = new ERC1967Proxy(
            address(royaltyImpl), abi.encodeCall(RoyaltyNFTUpgradeable.initialize, (deployer, deployer, 500))
        );
        console.log("NEXT_PUBLIC_ROYALTY_NFT=", address(royaltyProxy));

        // Deploy NFTMarketplace (2.5% fee)
        NFTMarketplace marketplaceImpl = new NFTMarketplace();
        ERC1967Proxy marketplaceProxy = new ERC1967Proxy(
            address(marketplaceImpl), abi.encodeCall(NFTMarketplace.initialize, (deployer, deployer, 250))
        );
        console.log("NEXT_PUBLIC_MARKETPLACE=", address(marketplaceProxy));

        // Deploy MultiArtistRoyaltyNFT (5% default royalty)
        MultiArtistRoyaltyNFT multiArtistImpl = new MultiArtistRoyaltyNFT();
        ERC1967Proxy multiArtistProxy = new ERC1967Proxy(
            address(multiArtistImpl), abi.encodeCall(MultiArtistRoyaltyNFT.initialize, (deployer, deployer, 500))
        );
        console.log("NEXT_PUBLIC_MULTI_ARTIST=", address(multiArtistProxy));

        // Deploy CreatorDropNFT
        CreatorDropNFT creatorDropImpl = new CreatorDropNFT();
        ERC1967Proxy creatorDropProxy = new ERC1967Proxy(
            address(creatorDropImpl),
            abi.encodeCall(CreatorDropNFT.initialize, (deployer, "Creator Drop NFT", "DROP", 10000))
        );
        console.log("NEXT_PUBLIC_CREATOR_DROP=", address(creatorDropProxy));

        vm.stopBroadcast();
    }
}
