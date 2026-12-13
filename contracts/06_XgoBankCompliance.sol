// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankCompliance
/// @author Xgo
/// @notice Australian compliance / AML records: flags, sanctions screening, AUSTRAC reporting refs, audit trail.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      NO personal data on-chain. AUSTRAC reporting records (e.g. threshold
///      transaction reports and suspicious matter reports) are referenced only
///      by opaque hashes / reference IDs — never customer details, amounts
///      tied to a person, or narrative. Sanctions screening outcomes are
///      recorded as pass / hit flags with a hash of the off-chain screening
///      report. This contract does not claim any APRA, AUSTRAC, ASIC or RBA
///      authorisation or approval.
contract XgoBankCompliance {
    address public owner;
    address public complianceOfficer;
    bool public paused;

    uint256 public caseCount;

    enum CaseType {
        AmlFlag,
        SanctionsScreening,
        ThresholdTransactionReport,
        SuspiciousMatterReport,
        FraudInvestigation
    }

    enum CaseStatus {
        Open,
        UnderReview,
        Cleared,
        Escalated,
        Closed
    }

    struct ComplianceCase {
        uint256 id;
        uint256 accountId;
        bytes32 customerRefHash; // hash of the off-chain customer reference — never raw identity data
        bytes32 reportReferenceHash; // opaque AUSTRAC / screening report reference hash
        CaseType caseType;
        CaseStatus status;
        uint256 openedAt;
        uint256 closedAt;
        address openedBy;
    }

    mapping(uint256 => ComplianceCase) public cases;
    mapping(uint256 => bytes32[]) public caseAuditTrail; // case id -> ordered hashes of audit notes

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event ComplianceOfficerChanged(address indexed previousOfficer, address indexed newOfficer);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event CaseOpened(uint256 indexed caseId, uint256 indexed accountId, CaseType caseType);
    event CaseStatusChanged(uint256 indexed caseId, CaseStatus previousStatus, CaseStatus newStatus, address indexed by);
    event CaseClosed(uint256 indexed caseId, address indexed by);
    event AuditNoteAdded(uint256 indexed caseId, bytes32 noteHash, address indexed by);
    event ReportReferenceRecorded(uint256 indexed caseId, bytes32 reportReferenceHash);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankCompliance: caller is not owner");
        _;
    }

    modifier onlyOfficer() {
        require(
            msg.sender == complianceOfficer || msg.sender == owner,
            "XgoBankCompliance: caller is not compliance officer"
        );
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankCompliance: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        complianceOfficer = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankCompliance: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setComplianceOfficer(address newOfficer) external onlyOwner {
        require(newOfficer != address(0), "XgoBankCompliance: zero address");
        emit ComplianceOfficerChanged(complianceOfficer, newOfficer);
        complianceOfficer = newOfficer;
    }

    function pause() external onlyOfficer {
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyOfficer {
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Open a compliance case. `reportReferenceHash` is an opaque hash of the
    ///  off-chain report reference (e.g. an AUSTRAC TTR / SMR reference) — never
    ///  customer details or narrative.
    function openCase(
        uint256 accountId,
        bytes32 customerRefHash,
        bytes32 reportReferenceHash,
        CaseType caseType
    ) external onlyOfficer whenNotPaused returns (uint256 caseId) {
        require(customerRefHash != bytes32(0), "XgoBankCompliance: empty customer reference hash");
        caseId = ++caseCount;
        cases[caseId] = ComplianceCase({
            id: caseId,
            accountId: accountId,
            customerRefHash: customerRefHash,
            reportReferenceHash: reportReferenceHash,
            caseType: caseType,
            status: CaseStatus.Open,
            openedAt: block.timestamp,
            closedAt: 0,
            openedBy: msg.sender
        });
        emit CaseOpened(caseId, accountId, caseType);
        if (reportReferenceHash != bytes32(0)) {
            emit ReportReferenceRecorded(caseId, reportReferenceHash);
        }
    }

    /// @notice Record (or update) the opaque report reference for a case.
    function recordReportReference(uint256 caseId, bytes32 reportReferenceHash) external onlyOfficer {
        require(reportReferenceHash != bytes32(0), "XgoBankCompliance: empty report reference hash");
        ComplianceCase storage c = cases[caseId];
        require(c.id != 0, "XgoBankCompliance: case does not exist");
        require(c.status != CaseStatus.Closed, "XgoBankCompliance: case closed");
        c.reportReferenceHash = reportReferenceHash;
        emit ReportReferenceRecorded(caseId, reportReferenceHash);
    }

    /// @notice Move a case to a new status (Open -> UnderReview -> Cleared / Escalated).
    function setCaseStatus(uint256 caseId, CaseStatus newStatus) external onlyOfficer {
        ComplianceCase storage c = cases[caseId];
        require(c.id != 0, "XgoBankCompliance: case does not exist");
        require(c.status != CaseStatus.Closed, "XgoBankCompliance: case closed");
        require(newStatus != CaseStatus.Closed, "XgoBankCompliance: use closeCase to close");
        CaseStatus previous = c.status;
        c.status = newStatus;
        emit CaseStatusChanged(caseId, previous, newStatus, msg.sender);
    }

    /// @notice Close a case permanently. Closed cases cannot be reopened or changed.
    function closeCase(uint256 caseId) external onlyOfficer {
        ComplianceCase storage c = cases[caseId];
        require(c.id != 0, "XgoBankCompliance: case does not exist");
        require(c.status != CaseStatus.Closed, "XgoBankCompliance: case already closed");
        CaseStatus previous = c.status;
        c.status = CaseStatus.Closed;
        c.closedAt = block.timestamp;
        emit CaseStatusChanged(caseId, previous, CaseStatus.Closed, msg.sender);
        emit CaseClosed(caseId, msg.sender);
    }

    /// @notice Append a hash of an off-chain audit note to a case's permanent trail.
    function addAuditNote(uint256 caseId, bytes32 noteHash) external onlyOfficer {
        require(noteHash != bytes32(0), "XgoBankCompliance: empty note hash");
        ComplianceCase storage c = cases[caseId];
        require(c.id != 0, "XgoBankCompliance: case does not exist");
        caseAuditTrail[caseId].push(noteHash);
        emit AuditNoteAdded(caseId, noteHash, msg.sender);
    }

    function getCase(uint256 caseId) external view returns (ComplianceCase memory) {
        return cases[caseId];
    }

    function getCaseAuditTrail(uint256 caseId) external view returns (bytes32[] memory) {
        return caseAuditTrail[caseId];
    }
}
