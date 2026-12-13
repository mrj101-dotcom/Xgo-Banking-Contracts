// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankAudit
/// @author Xgo
/// @notice Immutable audit log for all banking actions — transparency register.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Entries are append-only: they can never be edited or deleted.
///      Corrections are new entries that supersede an earlier one, which
///      stays on-chain. No personal data is stored — only category, opaque
///      reference IDs and record hashes. An entry is pausable by the auditor
///      only to halt new entries (e.g. during an incident); existing entries
///      are never affected.
contract XgoBankAudit {
    address public owner;
    address public auditor;
    bool public paused;

    uint256 public entryCount;

    /// @notice Banking action categories covered by the audit register.
    enum AuditCategory {
        Account,
        Payment,
        Loan,
        Savings,
        Kyc,
        Compliance,
        Card,
        Escrow,
        Treasury,
        System
    }

    struct AuditEntry {
        uint256 id;
        AuditCategory category;
        bytes32 referenceId; // opaque reference to the source record (account id hash, payment id hash, etc.)
        bytes32 recordHash; // keccak256 of the off-chain record snapshot
        bytes32 noteHash; // hash of the off-chain note — never raw personal data
        uint256 supersedesId; // 0 = original entry; otherwise the id of the entry this one corrects
        address recordedBy;
        uint256 recordedAt;
    }

    mapping(uint256 => AuditEntry) public entries;
    mapping(bytes32 => uint256) public latestEntryForReference;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event AuditorChanged(address indexed previousAuditor, address indexed newAuditor);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event AuditEntryRecorded(uint256 indexed entryId, AuditCategory indexed category, bytes32 indexed referenceId, bytes32 recordHash, address recordedBy);
    event AuditEntrySuperseded(uint256 indexed entryId, uint256 indexed supersedesId, address indexed recordedBy);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankAudit: caller is not owner");
        _;
    }

    modifier onlyAuditor() {
        require(msg.sender == auditor || msg.sender == owner, "XgoBankAudit: caller is not auditor");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankAudit: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        auditor = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankAudit: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setAuditor(address newAuditor) external onlyOwner {
        require(newAuditor != address(0), "XgoBankAudit: zero address");
        emit AuditorChanged(auditor, newAuditor);
        auditor = newAuditor;
    }

    function pause() external onlyAuditor {
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyAuditor {
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Record an audit entry. `recordHash` is a keccak256 hash of the
    ///  off-chain record snapshot; `noteHash` is a hash of an off-chain note.
    function recordEntry(
        AuditCategory category,
        bytes32 referenceId,
        bytes32 recordHash,
        bytes32 noteHash
    ) external onlyAuditor whenNotPaused returns (uint256 entryId) {
        require(referenceId != bytes32(0), "XgoBankAudit: empty reference id");
        require(recordHash != bytes32(0), "XgoBankAudit: empty record hash");
        entryId = ++entryCount;
        entries[entryId] = AuditEntry({
            id: entryId,
            category: category,
            referenceId: referenceId,
            recordHash: recordHash,
            noteHash: noteHash,
            supersedesId: 0,
            recordedBy: msg.sender,
            recordedAt: block.timestamp
        });
        latestEntryForReference[referenceId] = entryId;
        emit AuditEntryRecorded(entryId, category, referenceId, recordHash, msg.sender);
    }

    /// @notice Record a correction: a new entry that supersedes an earlier one.
    ///  The earlier entry stays on-chain and is never edited or deleted.
    function recordCorrection(
        uint256 supersedesId,
        AuditCategory category,
        bytes32 referenceId,
        bytes32 recordHash,
        bytes32 noteHash
    ) external onlyAuditor whenNotPaused returns (uint256 entryId) {
        require(entries[supersedesId].id != 0, "XgoBankAudit: superseded entry does not exist");
        require(referenceId != bytes32(0), "XgoBankAudit: empty reference id");
        require(recordHash != bytes32(0), "XgoBankAudit: empty record hash");
        entryId = ++entryCount;
        entries[entryId] = AuditEntry({
            id: entryId,
            category: category,
            referenceId: referenceId,
            recordHash: recordHash,
            noteHash: noteHash,
            supersedesId: supersedesId,
            recordedBy: msg.sender,
            recordedAt: block.timestamp
        });
        latestEntryForReference[referenceId] = entryId;
        emit AuditEntryRecorded(entryId, category, referenceId, recordHash, msg.sender);
        emit AuditEntrySuperseded(entryId, supersedesId, msg.sender);
    }

    /// @notice Verify that a stored record hash matches an expected hash.
    function verifyRecord(uint256 entryId, bytes32 expectedHash) external view returns (bool) {
        return entries[entryId].id != 0 && entries[entryId].recordHash == expectedHash;
    }

    function getEntry(uint256 entryId) external view returns (AuditEntry memory) {
        return entries[entryId];
    }
}
