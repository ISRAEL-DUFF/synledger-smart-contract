// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {
    ReentrancyGuard
} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

contract ExpenseVerifier is ReentrancyGuard, Pausable, AccessControl {
    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(ORACLE_ROLE, msg.sender);
    }

    // Just verify escrow happened
    mapping(bytes32 => EscrowProof) public proofs;

    struct EscrowProof {
        address user;
        uint256 timestamp;
        bytes32 dataHash; // Hash of off-chain data
        bool verified;
    }

    // Only called for premium/verified expenses
    function verifyExpense(
        bytes32 escrowId,
        bytes32 dataHash
    ) external onlyRole(ORACLE_ROLE) {
        proofs[escrowId] = EscrowProof({
            user: msg.sender,
            timestamp: block.timestamp,
            dataHash: dataHash,
            verified: true
        });
    }
}
