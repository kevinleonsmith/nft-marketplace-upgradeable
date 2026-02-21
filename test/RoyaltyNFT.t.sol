// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import {RoyaltyNFT} from "../src/RoyaltyNFT.sol";   

contract RoyaltyNFTTest is Test {
    RoyaltyNFT public nft;
    address public owner;
    address public user1 = makeAddr("user1");
    

    function setUp() public {
        owner = address(this);
        nft = new RoyaltyNFT();
    }

    function testRoyaltyInfo() public {
        uint256 tokenId = nft.safeMint(user1, "iuri");
        uint256 salePrice = 1 ether;

        (address receiver, uint256 royaltyAmount) = nft.royaltyInfo(tokenId, salePrice);
        assertEq(receiver, owner);
        assertEq(royaltyAmount, 0.05 ether); // 5% royalty check 
    }
}

