// SPDX-License-Identifier: MIT
// Author: Kevin Leon Smith
// Last Updated: March 22, 2026
pragma solidity 0.8.24;

import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {
    ERC721URIStorageUpgradeable
} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721URIStorageUpgradeable.sol";
import {
    ERC721EnumerableUpgradeable
} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721EnumerableUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {EIP712Upgradeable} from "@openzeppelin/contracts-upgradeable/utils/cryptography/EIP712Upgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/// @title CreatorDropNFT
/// @notice ERC-721 with two minting paths:
///         1. **Role-based** — addresses with MINTER_ROLE can mint directly.
///         2. **Signature-based** — anyone can mint with a valid EIP-712
///            signature from an authorized SIGNER_ROLE holder (trustless drops).
/// @dev    Uses AccessControl instead of Ownable for granular permissions.
///         Enumerable for marketplace supply queries.
contract CreatorDropNFT is
    Initializable,
    ERC721Upgradeable,
    ERC721EnumerableUpgradeable,
    ERC721URIStorageUpgradeable,
    AccessControlUpgradeable,
    EIP712Upgradeable
{
    using ECDSA for bytes32;

    // ──────────── Roles ─────────────────────────────────────────

    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant SIGNER_ROLE = keccak256("SIGNER_ROLE");

    // ──────────── EIP-712 typehash ──────────────────────────────

    /// @dev keccak256("MintVoucher(address to,string uri,uint256 nonce)")
    bytes32 public constant MINT_VOUCHER_TYPEHASH = keccak256("MintVoucher(address to,string uri,uint256 nonce)");

    // ──────────── State ─────────────────────────────────────────

    uint256 private _nextTokenId;

    /// @notice Max supply cap (0 = unlimited).
    uint256 public maxSupply;

    /// @notice Tracks used nonces to prevent signature replay.
    mapping(uint256 => bool) public usedNonces;

    // ──────────── Events ────────────────────────────────────────

    event Minted(address indexed to, uint256 indexed tokenId, string uri, bool viaMinter);

    // ──────────── Errors ────────────────────────────────────────

    error MaxSupplyReached();
    error NonceAlreadyUsed();
    error InvalidSignature();

    // ──────────── Initializer ───────────────────────────────────

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @param admin   Gets DEFAULT_ADMIN_ROLE (can grant/revoke other roles).
    /// @param name_   Token name.
    /// @param symbol_ Token symbol.
    /// @param _maxSupply  Max mintable tokens (0 = unlimited).
    function initialize(address admin, string memory name_, string memory symbol_, uint256 _maxSupply)
        external
        initializer
    {
        __ERC721_init(name_, symbol_);
        __ERC721Enumerable_init();
        __ERC721URIStorage_init();
        __AccessControl_init();
        __EIP712_init(name_, "1");

        // aderyn-fp-next-line(unchecked-return)
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        // aderyn-fp-next-line(unchecked-return)
        _grantRole(MINTER_ROLE, admin);
        // aderyn-fp-next-line(unchecked-return)
        _grantRole(SIGNER_ROLE, admin);

        maxSupply = _maxSupply;
    }

    // ──────────── Role-based minting ────────────────────────────

    /// @notice Direct mint by an address with MINTER_ROLE.
    function mint(address to, string memory uri)
        external
        // aderyn-ignore-next-line(centralization-risk)
        onlyRole(MINTER_ROLE)
        returns (uint256)
    {
        return _mintToken(to, uri, true);
    }

    /// @notice Batch mint by a MINTER_ROLE holder.
    function mintBatch(address[] calldata recipients, string[] calldata uris)
        external
        // aderyn-ignore-next-line(centralization-risk)
        onlyRole(MINTER_ROLE)
        returns (uint256[] memory tokenIds)
    {
        require(recipients.length == uris.length, "length mismatch");
        tokenIds = new uint256[](recipients.length);
        // aderyn-ignore-next-line(costly-loop)
        // aderyn-ignore-next-line(require-revert-in-loop)
        for (uint256 i = 0; i < recipients.length; i++) {
            tokenIds[i] = _mintToken(recipients[i], uris[i], true);
        }
    }

    // ──────────── Signature-based minting (trustless drops) ─────

    /// @notice Mint with an EIP-712 signature from a SIGNER_ROLE holder.
    /// @param to     Recipient of the token.
    /// @param uri    Token metadata URI.
    /// @param nonce  Unique nonce to prevent replay.
    /// @param signature  EIP-712 signature from a signer.
    function mintWithSignature(address to, string memory uri, uint256 nonce, bytes memory signature)
        external
        returns (uint256)
    {
        if (usedNonces[nonce]) revert NonceAlreadyUsed();
        usedNonces[nonce] = true;

        bytes32 structHash = keccak256(abi.encode(MINT_VOUCHER_TYPEHASH, to, keccak256(bytes(uri)), nonce));
        bytes32 digest = _hashTypedDataV4(structHash);
        address signer = digest.recover(signature);

        if (!hasRole(SIGNER_ROLE, signer)) revert InvalidSignature();

        return _mintToken(to, uri, false);
    }

    // ──────────── Internal ──────────────────────────────────────

    function _mintToken(address to, string memory uri, bool viaMinter) internal returns (uint256) {
        if (maxSupply > 0 && totalSupply() >= maxSupply) {
            revert MaxSupplyReached();
        }
        uint256 tokenId = _nextTokenId++;
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, uri);
        emit Minted(to, tokenId, uri, viaMinter);
        return tokenId;
    }

    // ──────────── View helpers ──────────────────────────────────

    /// @notice Returns the EIP-712 domain separator (useful for front-ends).
    function domainSeparatorV4() external view returns (bytes32) {
        return _domainSeparatorV4();
    }

    /// @notice Convenience: returns the current next token ID.
    function nextTokenId() external view returns (uint256) {
        return _nextTokenId;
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
        override(ERC721Upgradeable, ERC721EnumerableUpgradeable, ERC721URIStorageUpgradeable, AccessControlUpgradeable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }

    function _update(address to, uint256 tokenId, address auth)
        internal
        override(ERC721Upgradeable, ERC721EnumerableUpgradeable)
        returns (address)
    {
        return super._update(to, tokenId, auth);
    }

    function _increaseBalance(address account, uint128 value)
        internal
        override(ERC721Upgradeable, ERC721EnumerableUpgradeable)
    {
        super._increaseBalance(account, value);
    }
}
