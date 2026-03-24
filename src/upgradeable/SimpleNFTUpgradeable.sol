// SPDX-License-Identifier: MIT
// Author: Kevin Leon Smith
// Last Updated: March 22, 2026
pragma solidity 0.8.24;

import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {
    ERC721URIStorageUpgradeable
} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721URIStorageUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

/// @title SimpleNFTUpgradeable
/// @notice Minimal ERC-721 with URI storage and owner-only minting,
///         designed as the logic contract behind an ERC-1967 or beacon proxy.
/// @dev    Follows OZ upgradeable patterns: no constructor state, uses
///         `initializer` modifier, and calls parent `__init` functions.
contract SimpleNFTUpgradeable is Initializable, ERC721Upgradeable, ERC721URIStorageUpgradeable, OwnableUpgradeable {
    uint256 private _nextTokenId;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @notice Replaces the constructor for proxy deployments.
    /// @param initialOwner The address that will own the contract and be able to mint.
    function initialize(address initialOwner) external initializer {
        __ERC721_init("SimpleNFT", "SNFT");
        __ERC721URIStorage_init();
        __Ownable_init(initialOwner);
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
        override(ERC721Upgradeable, ERC721URIStorageUpgradeable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
