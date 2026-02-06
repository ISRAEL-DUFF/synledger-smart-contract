// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {
    ReentrancyGuard
} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {
    SafeERC20
} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title PaymentEscrow
 * @notice Manages escrow of stablecoins during payment processing
 * @dev Holds crypto while fiat payment is being confirmed
 */
contract PaymentEscrow is ReentrancyGuard, Pausable, AccessControl {
    using SafeERC20 for IERC20;

    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    uint256 public constant DEFAULT_TIMEOUT = 3 hours;
    uint256 public constant MAX_TIMEOUT_EXTENSION = 6 hours;

    struct Escrow {
        address user;
        address token;
        uint256 amount;
        uint256 createdAt;
        uint256 timeoutAt;
        bytes32 paymentId;
        EscrowStatus status;
        string category;
    }

    enum EscrowStatus {
        Active,
        Released,
        Refunded,
        Expired
    }

    // Escrow ID => Escrow details
    mapping(bytes32 => Escrow) public escrows;

    // User => Active escrow IDs
    mapping(address => bytes32[]) public userEscrows;

    // Supported tokens
    mapping(address => bool) public supportedTokens;

    // Treasury address for fees
    address public treasury;

    // Platform fee in basis points (100 = 1%)
    uint256 public platformFeeBps = 100; // 1%

    // Events
    event EscrowCreated(
        bytes32 indexed escrowId,
        address indexed user,
        address token,
        uint256 amount,
        bytes32 paymentId,
        uint256 timeoutAt
    );

    event EscrowReleased(
        bytes32 indexed escrowId,
        address indexed user,
        bytes32 expenseId,
        uint256 amount
    );

    event EscrowRefunded(
        bytes32 indexed escrowId,
        address indexed user,
        uint256 amount,
        string reason
    );

    event EscrowExpired(
        bytes32 indexed escrowId,
        address indexed user,
        uint256 amount
    );

    event TimeoutExtended(
        bytes32 indexed escrowId,
        uint256 oldTimeout,
        uint256 newTimeout
    );

    event TokenSupportUpdated(address indexed token, bool supported);
    event TreasuryUpdated(
        address indexed oldTreasury,
        address indexed newTreasury
    );
    event PlatformFeeUpdated(uint256 oldFee, uint256 newFee);

    constructor(address _treasury) {
        require(_treasury != address(0), "Invalid treasury");

        treasury = _treasury;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(ORACLE_ROLE, msg.sender);
    }

    /**
     * @notice Create new escrow for payment
     * @param token Token address (USDT/USDC)
     * @param amount Amount to escrow
     * @param paymentId Unique payment identifier from backend
     * @param category Expense category
     * @return escrowId Unique escrow identifier
     */
    function createEscrow(
        address token,
        uint256 amount,
        bytes32 paymentId,
        string memory category
    ) external nonReentrant whenNotPaused returns (bytes32 escrowId) {
        require(supportedTokens[token], "Token not supported");
        require(amount > 0, "Amount must be greater than 0");
        require(paymentId != bytes32(0), "Invalid payment ID");

        // Generate unique escrow ID
        escrowId = keccak256(
            abi.encodePacked(
                msg.sender,
                token,
                amount,
                paymentId,
                block.timestamp,
                block.number
            )
        );

        require(escrows[escrowId].user == address(0), "Escrow already exists");

        // Transfer tokens from user to contract
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);

        // Create escrow record
        uint256 timeoutAt = block.timestamp + DEFAULT_TIMEOUT;

        escrows[escrowId] = Escrow({
            user: msg.sender,
            token: token,
            amount: amount,
            createdAt: block.timestamp,
            timeoutAt: timeoutAt,
            paymentId: paymentId,
            status: EscrowStatus.Active,
            category: category
        });

        userEscrows[msg.sender].push(escrowId);

        emit EscrowCreated(
            escrowId,
            msg.sender,
            token,
            amount,
            paymentId,
            timeoutAt
        );

        return escrowId;
    }

    /**
     * @notice Release escrow after payment confirmation
     * @param escrowId Escrow identifier
     * @param expenseId On-chain expense log identifier
     */
    function releaseEscrow(
        bytes32 escrowId,
        bytes32 expenseId
    ) external nonReentrant onlyRole(ORACLE_ROLE) {
        Escrow storage escrow = escrows[escrowId];

        require(escrow.user != address(0), "Escrow does not exist");
        require(escrow.status == EscrowStatus.Active, "Escrow not active");
        require(block.timestamp <= escrow.timeoutAt, "Escrow expired");

        // Calculate platform fee
        uint256 fee = (escrow.amount * platformFeeBps) / 10000;
        uint256 amountAfterFee = escrow.amount - fee;

        // Update status
        escrow.status = EscrowStatus.Released;

        // Transfer fee to treasury
        if (fee > 0) {
            IERC20(escrow.token).safeTransfer(treasury, fee);
        }

        // Note: Actual amount stays in contract as it was already spent via payment processor
        // This just marks the escrow as released and collects fee

        emit EscrowReleased(escrowId, escrow.user, expenseId, escrow.amount);
    }

    /**
     * @notice Refund escrow if payment fails
     * @param escrowId Escrow identifier
     * @param reason Reason for refund
     */
    function refundEscrow(
        bytes32 escrowId,
        string memory reason
    ) external nonReentrant onlyRole(ORACLE_ROLE) {
        Escrow storage escrow = escrows[escrowId];

        require(escrow.user != address(0), "Escrow does not exist");
        require(escrow.status == EscrowStatus.Active, "Escrow not active");

        // Update status
        escrow.status = EscrowStatus.Refunded;

        // Refund full amount to user
        IERC20(escrow.token).safeTransfer(escrow.user, escrow.amount);

        emit EscrowRefunded(escrowId, escrow.user, escrow.amount, reason);
    }

    /**
     * @notice Handle expired escrows (auto-refund)
     * @param escrowId Escrow identifier
     */
    function expireEscrow(bytes32 escrowId) external nonReentrant {
        Escrow storage escrow = escrows[escrowId];

        require(escrow.user != address(0), "Escrow does not exist");
        require(escrow.status == EscrowStatus.Active, "Escrow not active");
        require(block.timestamp > escrow.timeoutAt, "Escrow not expired yet");

        // Update status
        escrow.status = EscrowStatus.Expired;

        // Refund to user
        IERC20(escrow.token).safeTransfer(escrow.user, escrow.amount);

        emit EscrowExpired(escrowId, escrow.user, escrow.amount);
    }

    /**
     * @notice Extend timeout for delayed confirmations
     * @param escrowId Escrow identifier
     * @param additionalTime Additional time in seconds
     */
    function extendTimeout(
        bytes32 escrowId,
        uint256 additionalTime
    ) external onlyRole(ORACLE_ROLE) {
        Escrow storage escrow = escrows[escrowId];

        require(escrow.user != address(0), "Escrow does not exist");
        require(escrow.status == EscrowStatus.Active, "Escrow not active");
        require(additionalTime <= MAX_TIMEOUT_EXTENSION, "Extension too long");

        uint256 oldTimeout = escrow.timeoutAt;
        escrow.timeoutAt = escrow.timeoutAt + additionalTime;

        emit TimeoutExtended(escrowId, oldTimeout, escrow.timeoutAt);
    }

    /**
     * @notice Get escrow details
     * @param escrowId Escrow identifier
     */
    function getEscrow(bytes32 escrowId) external view returns (Escrow memory) {
        return escrows[escrowId];
    }

    /**
     * @notice Get user's active escrows
     * @param user User address
     */
    function getUserEscrows(
        address user
    ) external view returns (bytes32[] memory) {
        return userEscrows[user];
    }

    /**
     * @notice Get expired escrows count for monitoring
     */
    function getExpiredEscrowsCount(
        bytes32[] memory escrowIds
    ) external view returns (uint256 count) {
        for (uint256 i = 0; i < escrowIds.length; i++) {
            Escrow memory escrow = escrows[escrowIds[i]];
            if (
                escrow.status == EscrowStatus.Active &&
                block.timestamp > escrow.timeoutAt
            ) {
                count++;
            }
        }
        return count;
    }

    // Admin functions

    /**
     * @notice Add/remove supported token
     */
    function setSupportedToken(
        address token,
        bool supported
    ) external onlyRole(ADMIN_ROLE) {
        require(token != address(0), "Invalid token");
        supportedTokens[token] = supported;
        emit TokenSupportUpdated(token, supported);
    }

    /**
     * @notice Update treasury address
     */
    function setTreasury(address _treasury) external onlyRole(ADMIN_ROLE) {
        require(_treasury != address(0), "Invalid treasury");
        address oldTreasury = treasury;
        treasury = _treasury;
        emit TreasuryUpdated(oldTreasury, _treasury);
    }

    /**
     * @notice Update platform fee
     */
    function setPlatformFee(uint256 _feeBps) external onlyRole(ADMIN_ROLE) {
        require(_feeBps <= 500, "Fee too high"); // Max 5%
        uint256 oldFee = platformFeeBps;
        platformFeeBps = _feeBps;
        emit PlatformFeeUpdated(oldFee, _feeBps);
    }

    /**
     * @notice Pause contract in emergency
     */
    function pause() external onlyRole(ADMIN_ROLE) {
        _pause();
    }

    /**
     * @notice Unpause contract
     */
    function unpause() external onlyRole(ADMIN_ROLE) {
        _unpause();
    }

    /**
     * @notice Emergency withdrawal (only if paused)
     */
    function emergencyWithdraw(
        address token,
        address to,
        uint256 amount
    ) external onlyRole(ADMIN_ROLE) whenPaused {
        require(to != address(0), "Invalid recipient");
        IERC20(token).safeTransfer(to, amount);
    }
}
