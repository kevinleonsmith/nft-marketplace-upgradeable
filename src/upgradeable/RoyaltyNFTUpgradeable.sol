// SPDX-License-Identifier: MIT
// Author: Kevin Leon Smith
// Last Updated: March 22, 2026
pragma solidity 0.8.24;

import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {
    ERC721URIStorageUpgradeable
} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721URIStorageUpgradeable.sol";
import {ERC2981Upgradeable} from "@openzeppelin/contracts-upgradeable/token/common/ERC2981Upgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

/// @title RoyaltyNFTUpgradeable
/// @notice ERC-721 + ERC-2981 royalties (default 5 %) for marketplace fee
///         distribution, designed as a logic contract behind a proxy.
/// @dev    Follows OZ upgradeable patterns: no constructor state, uses
///         `initializer` modifier, and calls parent `__init` functions.
contract RoyaltyNFTUpgradeable is
    Initializable,
    ERC721Upgradeable,
    ERC721URIStorageUpgradeable,
    ERC2981Upgradeable,
    OwnableUpgradeable
{
    uint256 private _nextTokenId;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @notice Replaces the constructor for proxy deployments.
    /// @param initialOwner   The contract owner / mint gate.
    /// @param royaltyReceiver Address that receives royalty payments.
    /// @param royaltyBps      Royalty in basis points (e.g. 500 = 5 %).
    function initialize(address initialOwner, address royaltyReceiver, uint96 royaltyBps) external initializer {
        __ERC721_init("RoyaltyNFT", "RNFT");
        __ERC721URIStorage_init();
        __ERC2981_init();
        __Ownable_init(initialOwner);
        _setDefaultRoyalty(royaltyReceiver, royaltyBps);
    }

    function safeMint(address to, string memory uri)
        external
        // aderyn-ignore-next-line(centralization-risk)
        onlyOwner
        returns (uint256)
    {
        uint256 tokenId = _nextTokenId++;
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, uri);
        return tokenId;
    }

    // ──────────── Required overrides ────────────

    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC721Upgradeable, ERC721URIStorageUpgradeable)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721Upgradeable, ERC721URIStorageUpgradeable, ERC2981Upgradeable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
