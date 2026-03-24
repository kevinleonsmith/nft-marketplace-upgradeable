// SPDX-License-Identifier: MIT
// Author: Kevin Leon Smith
// Last Updated: March 22, 2026
pragma solidity 0.8.24;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC2981} from "@openzeppelin/contracts/interfaces/IERC2981.sol";
import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

/// @title NFTMarketplace
/// @notice On-chain orderbook marketplace supporting fixed-price listings,
///         offers, and automatic ERC-2981 royalty enforcement.
/// @dev    Upgradeable (Initializable + Ownable + Pausable). Uses transient
///         reentrancy guard (OZ v5) which doesn't require storage slots.
contract NFTMarketplace is Initializable, OwnableUpgradeable, PausableUpgradeable, ReentrancyGuard {
    // ──────────── Types ─────────────────────────────────────────

    struct Listing {
        address seller;
        uint256 price;
    }

    struct Offer {
        address buyer;
        uint256 amount;
        uint256 expiresAt;
    }

    // ──────────── Constants ──────────────────────────────────────

    // aderyn-ignore-next-line(large-numeric-literal)
    uint256 private constant MAX_BPS = 10_000;
    uint256 private constant MAX_PLATFORM_FEE_BPS = 1_000;

    // ──────────── State ─────────────────────────────────────────

    /// @notice Platform fee in basis points (e.g. 250 = 2.5 %).
    uint256 public platformFeeBps;

    /// @notice Address that receives platform fees.
    address public feeRecipient;

    /// @notice nftContract => tokenId => Listing
    mapping(address => mapping(uint256 => Listing)) public listings;

    /// @notice nftContract => tokenId => offerer => Offer
    mapping(address => mapping(uint256 => mapping(address => Offer))) public offers;

    /// @notice Accumulated fees that can be withdrawn by feeRecipient.
    uint256 public accumulatedFees;

    // ──────────── Events ────────────────────────────────────────

    event Listed(address indexed nftContract, uint256 indexed tokenId, address indexed seller, uint256 price);
    event Unlisted(address indexed nftContract, uint256 indexed tokenId, address indexed seller);
    event Sold(
        address indexed nftContract,
        uint256 indexed tokenId,
        address seller,
        address indexed buyer,
        uint256 price,
        uint256 royaltyPaid,
        uint256 platformFee
    );
    event OfferMade(
        address indexed nftContract, uint256 indexed tokenId, address indexed buyer, uint256 amount, uint256 expiresAt
    );
    event OfferCancelled(address indexed nftContract, uint256 indexed tokenId, address indexed buyer);
    event OfferAccepted(
        address indexed nftContract,
        uint256 indexed tokenId,
        address seller,
        address indexed buyer,
        uint256 amount,
        uint256 royaltyPaid,
        uint256 platformFee
    );
    event FeesWithdrawn(address indexed to, uint256 amount);
    event PlatformFeeUpdated(uint256 oldBps, uint256 newBps);
    event FeeRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);

    // ──────────── Errors ────────────────────────────────────────

    error PriceZero();
    error NotTokenOwner();
    error NotSeller();
    error NotListed();
    error InsufficientPayment();
    error OfferExpired();
    error NoActiveOffer();
    error OfferAmountZero();
    error TransferFailed();
    error FeeTooHigh();
    error NoFeesToWithdraw();
    error ZeroAddress();

    // ──────────── Initializer ───────────────────────────────────

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @param _owner         Contract admin.
    /// @param _feeRecipient  Address that collects platform fees.
    /// @param _feeBps        Platform fee in basis points (max 1 000 = 10 %).
    function initialize(address _owner, address _feeRecipient, uint256 _feeBps) external initializer {
        if (_feeBps > MAX_PLATFORM_FEE_BPS) revert FeeTooHigh();
        if (_feeRecipient == address(0)) revert ZeroAddress();
        __Ownable_init(_owner);
        __Pausable_init();
        feeRecipient = _feeRecipient;
        platformFeeBps = _feeBps;
    }

    // ──────────── Listing ───────────────────────────────────────

    /// @notice List an NFT for a fixed price. Caller must own the token
    ///         and have approved this contract.
    function listItem(address nftContract, uint256 tokenId, uint256 price) external whenNotPaused {
        if (price == 0) revert PriceZero();
        // aderyn-fp-next-line(reentrancy-state-change)
        if (IERC721(nftContract).ownerOf(tokenId) != msg.sender) {
            revert NotTokenOwner();
        }

        listings[nftContract][tokenId] = Listing({seller: msg.sender, price: price});

        emit Listed(nftContract, tokenId, msg.sender, price);
    }

    /// @notice Cancel an existing listing.
    function cancelListing(address nftContract, uint256 tokenId) external {
        Listing memory listing = listings[nftContract][tokenId];
        if (listing.seller != msg.sender) revert NotSeller();

        delete listings[nftContract][tokenId];
        emit Unlisted(nftContract, tokenId, msg.sender);
    }

    /// @notice Buy a listed NFT at the listed price. Royalties and platform
    ///         fees are deducted automatically.
    function buyItem(address nftContract, uint256 tokenId) external payable nonReentrant whenNotPaused {
        Listing memory listing = listings[nftContract][tokenId];
        if (listing.seller == address(0)) revert NotListed();
        if (msg.value < listing.price) revert InsufficientPayment();

        delete listings[nftContract][tokenId];

        (uint256 royalty, address royaltyReceiver, uint256 platformFee) =
            _computeFees(nftContract, tokenId, listing.price);

        uint256 sellerProceeds = listing.price - royalty - platformFee;
        accumulatedFees += platformFee;

        // Transfer NFT
        IERC721(nftContract).safeTransferFrom(listing.seller, msg.sender, tokenId);

        // Pay out
        _sendEth(listing.seller, sellerProceeds);
        if (royalty > 0) _sendEth(royaltyReceiver, royalty);

        // Refund excess
        uint256 excess = msg.value - listing.price;
        // aderyn-fp-next-line(eth-send-unchecked-address)
        if (excess > 0) _sendEth(msg.sender, excess);

        emit Sold(nftContract, tokenId, listing.seller, msg.sender, listing.price, royalty, platformFee);
    }

    // ──────────── Offers ────────────────────────────────────────

    /// @notice Make an offer on any NFT (listed or not). ETH is held in escrow.
    // aderyn-ignore-next-line(eth-send-unchecked-address)
    function makeOffer(address nftContract, uint256 tokenId, uint256 duration) external payable whenNotPaused {
        if (msg.value == 0) revert OfferAmountZero();

        Offer memory prev = offers[nftContract][tokenId][msg.sender];

        uint256 expiresAt = block.timestamp + duration;
        offers[nftContract][tokenId][msg.sender] = Offer({buyer: msg.sender, amount: msg.value, expiresAt: expiresAt});

        // aderyn-fp-next-line(eth-send-unchecked-address)
        if (prev.amount > 0) {
            _sendEth(msg.sender, prev.amount);
        }

        emit OfferMade(nftContract, tokenId, msg.sender, msg.value, expiresAt);
    }

    /// @notice Cancel your own offer and reclaim escrowed ETH.
    // aderyn-ignore-next-line(eth-send-unchecked-address)
    function cancelOffer(address nftContract, uint256 tokenId) external nonReentrant {
        Offer memory offer = offers[nftContract][tokenId][msg.sender];
        if (offer.amount == 0) revert NoActiveOffer();

        delete offers[nftContract][tokenId][msg.sender];
        // aderyn-fp-next-line(eth-send-unchecked-address)
        _sendEth(msg.sender, offer.amount);

        emit OfferCancelled(nftContract, tokenId, msg.sender);
    }

    /// @notice Token owner accepts an offer. Fees and royalties are deducted.
    function acceptOffer(address nftContract, uint256 tokenId, address buyer) external nonReentrant whenNotPaused {
        // aderyn-fp-next-line(reentrancy-state-change)
        if (IERC721(nftContract).ownerOf(tokenId) != msg.sender) {
            revert NotTokenOwner();
        }

        Offer memory offer = offers[nftContract][tokenId][buyer];
        if (offer.amount == 0) revert NoActiveOffer();
        if (block.timestamp > offer.expiresAt) revert OfferExpired();

        delete offers[nftContract][tokenId][buyer];
        // Also clear any listing
        delete listings[nftContract][tokenId];

        (uint256 royalty, address royaltyReceiver, uint256 platformFee) =
            _computeFees(nftContract, tokenId, offer.amount);

        uint256 sellerProceeds = offer.amount - royalty - platformFee;
        accumulatedFees += platformFee;

        IERC721(nftContract).safeTransferFrom(msg.sender, buyer, tokenId);

        // aderyn-fp-next-line(eth-send-unchecked-address)
        _sendEth(msg.sender, sellerProceeds);
        if (royalty > 0) _sendEth(royaltyReceiver, royalty);

        emit OfferAccepted(nftContract, tokenId, msg.sender, buyer, offer.amount, royalty, platformFee);
    }

    // ──────────── Admin ─────────────────────────────────────────

    // aderyn-fp-next-line(centralization-risk)
    function setPlatformFee(uint256 newBps) external onlyOwner {
        if (newBps > MAX_PLATFORM_FEE_BPS) revert FeeTooHigh();
        uint256 old = platformFeeBps;
        platformFeeBps = newBps;
        emit PlatformFeeUpdated(old, newBps);
    }

    // aderyn-fp-next-line(centralization-risk)
    function setFeeRecipient(address newRecipient) external onlyOwner {
        if (newRecipient == address(0)) revert ZeroAddress();
        address old = feeRecipient;
        feeRecipient = newRecipient;
        emit FeeRecipientUpdated(old, newRecipient);
    }

    // aderyn-ignore-next-line(eth-send-unchecked-address)
    function withdrawFees() external nonReentrant {
        uint256 amount = accumulatedFees;
        if (amount == 0) revert NoFeesToWithdraw();
        accumulatedFees = 0;
        _sendEth(feeRecipient, amount);
        emit FeesWithdrawn(feeRecipient, amount);
    }

    // aderyn-fp-next-line(centralization-risk)
    function pause() external onlyOwner {
        _pause();
    }

    // aderyn-fp-next-line(centralization-risk)
    function unpause() external onlyOwner {
        _unpause();
    }

    // ──────────── Internals ─────────────────────────────────────

    /// @dev Compute platform fee and royalty. Falls back to zero royalty if
    ///      the NFT contract doesn't implement ERC-2981.
    function _computeFees(address nftContract, uint256 tokenId, uint256 salePrice)
        internal
        view
        returns (uint256 royalty, address royaltyReceiver, uint256 platformFee)
    {
        platformFee = (salePrice * platformFeeBps) / MAX_BPS;

        // Check ERC-2981 support
        try IERC165(nftContract).supportsInterface(type(IERC2981).interfaceId) returns (bool supported) {
            if (supported) {
                (royaltyReceiver, royalty) = IERC2981(nftContract).royaltyInfo(tokenId, salePrice);
            }
        } catch {
            // No royalty
        }
    }

    function _sendEth(address to, uint256 amount) internal {
        (bool ok,) = payable(to).call{value: amount}("");
        if (!ok) revert TransferFailed();
    }
}
