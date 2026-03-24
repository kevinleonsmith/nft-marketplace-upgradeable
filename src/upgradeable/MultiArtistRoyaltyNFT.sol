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

/// @title MultiArtistRoyaltyNFT
/// @notice ERC-721 + ERC-2981 with per-token royalty overrides for
///         multi-artist collections.
/// @dev    Default royalty is set at initialization. Individual tokens can
///         have their royalty overridden to a different artist/rate via
///         `setTokenRoyalty`. Only the owner can change royalties.
///
///         Under the hood OZ ERC2981 already stores per-token overrides in
///         `_tokenRoyaltyInfo[tokenId]`, falling back to `_defaultRoyaltyInfo`
///         when no override is set. This contract exposes that functionality
///         with explicit APIs and events.
contract MultiArtistRoyaltyNFT is
    Initializable,
    ERC721Upgradeable,
    ERC721URIStorageUpgradeable,
    ERC2981Upgradeable,
    OwnableUpgradeable
{
    // ──────────── Constants ──────────────────────────────────────

    // aderyn-ignore-next-line(large-numeric-literal)
    uint96 private constant MAX_BPS = 10_000;

    // ──────────── State ─────────────────────────────────────────

    uint256 private _nextTokenId;

    // ──────────── Events ────────────────────────────────────────

    event TokenRoyaltySet(uint256 indexed tokenId, address indexed receiver, uint96 feeBps);
    event TokenRoyaltyReset(uint256 indexed tokenId);
    event DefaultRoyaltyUpdated(address indexed receiver, uint96 feeBps);
    event DefaultRoyaltyDeleted();
    event ArtistMinted(uint256 indexed tokenId, address indexed artist, uint96 royaltyBps);

    // ──────────── Errors ────────────────────────────────────────

    error InvalidRoyaltyBps();

    // ──────────── Initializer ───────────────────────────────────

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @param initialOwner     Contract admin / mint gate.
    /// @param defaultReceiver  Default royalty recipient.
    /// @param defaultBps       Default royalty in basis points (e.g. 500 = 5 %).
    function initialize(address initialOwner, address defaultReceiver, uint96 defaultBps) external initializer {
        __ERC721_init("MultiArtistRoyaltyNFT", "MARFT");
        __ERC721URIStorage_init();
        __ERC2981_init();
        __Ownable_init(initialOwner);
        _setDefaultRoyalty(defaultReceiver, defaultBps);
    }

    // ──────────── Minting ───────────────────────────────────────

    /// @notice Mint with the collection's default royalty.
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

    /// @notice Mint and immediately assign a per-token royalty to a specific
    ///         artist. Useful for multi-artist drops where each piece has a
    ///         different creator.
    /// @param to       Token recipient.
    /// @param uri      Metadata URI.
    /// @param artist   Royalty receiver for this token.
    /// @param royaltyBps  Royalty in basis points for this token.
    function mintWithRoyalty(address to, string memory uri, address artist, uint96 royaltyBps)
        external
        // aderyn-ignore-next-line(centralization-risk)
        onlyOwner
        returns (uint256)
    {
        if (royaltyBps > MAX_BPS) revert InvalidRoyaltyBps();

        uint256 tokenId = _nextTokenId++;
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, uri);
        // aderyn-ignore-next-line(unchecked-return)
        _setTokenRoyalty(tokenId, artist, royaltyBps);

        emit ArtistMinted(tokenId, artist, royaltyBps);
        return tokenId;
    }

    // ──────────── Royalty management ────────────────────────────

    /// @notice Override royalty for an existing token.
    // aderyn-ignore-next-line(centralization-risk)
    function setTokenRoyalty(uint256 tokenId, address receiver, uint96 feeBps) external onlyOwner {
        if (feeBps > MAX_BPS) revert InvalidRoyaltyBps();
        // aderyn-ignore-next-line(unchecked-return)
        _requireOwned(tokenId);
        // aderyn-ignore-next-line(unchecked-return)
        _setTokenRoyalty(tokenId, receiver, feeBps);
        emit TokenRoyaltySet(tokenId, receiver, feeBps);
    }

    /// @notice Remove per-token override; token falls back to default royalty.
    // aderyn-ignore-next-line(centralization-risk)
    function resetTokenRoyalty(uint256 tokenId) external onlyOwner {
        // aderyn-ignore-next-line(unchecked-return)
        _requireOwned(tokenId);
        _resetTokenRoyalty(tokenId);
        emit TokenRoyaltyReset(tokenId);
    }

    /// @notice Update the collection-wide default royalty.
    function setDefaultRoyalty(address receiver, uint96 feeBps)
        external
        // aderyn-ignore-next-line(centralization-risk)
        onlyOwner
    {
        if (feeBps > MAX_BPS) revert InvalidRoyaltyBps();
        _setDefaultRoyalty(receiver, feeBps);
        emit DefaultRoyaltyUpdated(receiver, feeBps);
    }

    /// @notice Remove the default royalty entirely.
    // aderyn-ignore-next-line(centralization-risk)
    function deleteDefaultRoyalty() external onlyOwner {
        _deleteDefaultRoyalty();
        emit DefaultRoyaltyDeleted();
    }

    // ──────────── Required overrides ────────────────────────────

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
