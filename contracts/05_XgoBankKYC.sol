// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankKYC
/// @author Xgo
/// @notice Australian KYC records: verification status and expiry, hashes only.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      NO personal data is ever stored on-chain: no names, no addresses,
///      no dates of birth, no TFN, no document numbers. Only keccak256
///      hashes of off-chain documents and opaque customer reference IDs.
///      Australian KYC is required under the Anti-Money Laundering and
///      Counter-Terrorism Financing Act 2006 (AML/CTF Act) and AUSTRAC rules;
///      this contract records verification outcomes, not the evidence itself.
contract XgoBankKYC {
    address public owner;
    address public bank;
    bool public paused;

    uint256 public kycRecordCount;

    enum VerificationStatus {
        NotStarted,
        Pending,
        Verified,
        Expired,
        Rejected
    }

    enum DocumentType {
        Passport,
        DriversLicence,
        MedicareCard,
        BirthCertificate,
        ProofOfAddress,
        Other
    }

    struct KycRecord {
        uint256 id;
        bytes32 customerRefHash; // hash of the off-chain customer reference — never raw identity data
        bytes32 documentHash; // keccak256 of the off-chain document — never the document itself
        DocumentType documentType;
        VerificationStatus status;
        address verifiedBy;
        uint256 verifiedAt;
        uint256 expiresAt;
    }

    mapping(uint256 => KycRecord) public kycRecords;
    // customer reference hash -> latest KYC record id
    mapping(bytes32 => uint256) public latestRecordForCustomer;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event KycSubmitted(uint256 indexed recordId, bytes32 indexed customerRefHash, DocumentType documentType);
    event KycVerified(uint256 indexed recordId, address indexed verifiedBy, uint256 expiresAt);
    event KycRejected(uint256 indexed recordId, address indexed by, string reasonHash);
    event KycExpired(uint256 indexed recordId);
    event KycRevoked(uint256 indexed recordId, address indexed by, string reasonHash);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankKYC: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankKYC: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankKYC: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankKYC: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankKYC: zero address");
        emit BankChanged(bank, newBank);
        bank = newBank;
    }

    function pause() external onlyBank {
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyBank {
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Submit a KYC record for verification. Only hashes are stored.
    function submitKyc(
        bytes32 customerRefHash,
        bytes32 documentHash,
        DocumentType documentType
    ) external onlyBank whenNotPaused returns (uint256 recordId) {
        require(customerRefHash != bytes32(0), "XgoBankKYC: empty customer reference hash");
        require(documentHash != bytes32(0), "XgoBankKYC: empty document hash");
        recordId = ++kycRecordCount;
        kycRecords[recordId] = KycRecord({
            id: recordId,
            customerRefHash: customerRefHash,
            documentHash: documentHash,
            documentType: documentType,
            status: VerificationStatus.Pending,
            verifiedBy: address(0),
            verifiedAt: 0,
            expiresAt: 0
        });
        latestRecordForCustomer[customerRefHash] = recordId;
        emit KycSubmitted(recordId, customerRefHash, documentType);
    }

    /// @notice Mark a pending KYC record verified, with an expiry time (validity period).
    function verifyKyc(uint256 recordId, uint256 validitySeconds) external onlyBank {
        require(validitySeconds > 0, "XgoBankKYC: validity must be positive");
        KycRecord storage r = kycRecords[recordId];
        require(r.id != 0, "XgoBankKYC: record does not exist");
        require(r.status == VerificationStatus.Pending, "XgoBankKYC: record not pending");
        r.status = VerificationStatus.Verified;
        r.verifiedBy = msg.sender;
        r.verifiedAt = block.timestamp;
        r.expiresAt = block.timestamp + validitySeconds;
        emit KycVerified(recordId, msg.sender, r.expiresAt);
    }

    /// @notice Reject a pending KYC record. `reasonHash` is a hash of the off-chain reason.
    function rejectKyc(uint256 recordId, string calldata reasonHash) external onlyBank {
        KycRecord storage r = kycRecords[recordId];
        require(r.id != 0, "XgoBankKYC: record does not exist");
        require(r.status == VerificationStatus.Pending, "XgoBankKYC: record not pending");
        r.status = VerificationStatus.Rejected;
        emit KycRejected(recordId, msg.sender, reasonHash);
    }

    /// @notice Mark a verified record expired once its validity period has passed.
    function markExpired(uint256 recordId) external onlyBank {
        KycRecord storage r = kycRecords[recordId];
        require(r.id != 0, "XgoBankKYC: record does not exist");
        require(r.status == VerificationStatus.Verified, "XgoBankKYC: record not verified");
        require(block.timestamp >= r.expiresAt, "XgoBankKYC: validity not yet expired");
        r.status = VerificationStatus.Expired;
        emit KycExpired(recordId);
    }

    /// @notice Revoke a verified KYC record (e.g. document found fraudulent).
    function revokeKyc(uint256 recordId, string calldata reasonHash) external onlyBank {
        KycRecord storage r = kycRecords[recordId];
        require(r.id != 0, "XgoBankKYC: record does not exist");
        require(r.status == VerificationStatus.Verified, "XgoBankKYC: record not verified");
        r.status = VerificationStatus.Rejected;
        emit KycRevoked(recordId, msg.sender, reasonHash);
    }

    /// @notice Check whether a customer's latest KYC record is currently verified and in date.
    function isKycValid(bytes32 customerRefHash) external view returns (bool) {
        uint256 recordId = latestRecordForCustomer[customerRefHash];
        if (recordId == 0) return false;
        KycRecord storage r = kycRecords[recordId];
        return r.status == VerificationStatus.Verified && block.timestamp < r.expiresAt;
    }

    function getKycRecord(uint256 recordId) external view returns (KycRecord memory) {
        return kycRecords[recordId];
    }
}
