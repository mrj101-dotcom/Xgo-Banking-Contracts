// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankTreasury
/// @author Xgo
/// @notice Australian bank treasury: reserves, liquidity, interbank settlement records.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents. All figures are ledger records only —
///      actual settlement happens off-chain via the RBA (RITS-style
///      settlement references are opaque hashes, never customer details).
///      This contract does not claim any APRA, AUSTRAC, ASIC or RBA
///      authorisation or approval.
contract XgoBankTreasury {
    address public owner;
    address public treasurer;
    bool public paused;

    uint256 public settlementCount;

    /// @notice Total reserves held (AUD cents, ledger record only).
    uint256 public totalReservesCents;
    /// @notice Minimum required reserves (AUD cents) — e.g. an internal APRA-style buffer target.
    uint256 public minimumReservesCents;

    enum SettlementStatus {
        Pending,
        Settled,
        Failed
    }

    struct Settlement {
        uint256 id;
        bytes32 counterpartyHash; // hash of the off-chain counterparty bank reference — never raw details
        bytes32 ritsReferenceHash; // opaque RBA / RITS-style settlement reference hash
        uint256 amountCents; // AUD cents
        SettlementStatus status;
        uint256 createdAt;
        uint256 settledAt;
    }

    mapping(uint256 => Settlement) public settlements;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event TreasurerChanged(address indexed previousTreasurer, address indexed newTreasurer);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event ReservesAdded(uint256 amountCents, uint256 newTotalCents);
    event ReservesWithdrawn(uint256 amountCents, uint256 newTotalCents);
    event MinimumReservesChanged(uint256 oldMinimumCents, uint256 newMinimumCents);
    event SettlementCreated(uint256 indexed settlementId, uint256 amountCents);
    event SettlementCompleted(uint256 indexed settlementId, bytes32 ritsReferenceHash);
    event SettlementFailed(uint256 indexed settlementId, string reasonHash);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankTreasury: caller is not owner");
        _;
    }

    modifier onlyTreasurer() {
        require(msg.sender == treasurer || msg.sender == owner, "XgoBankTreasury: caller is not treasurer");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankTreasury: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        treasurer = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankTreasury: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setTreasurer(address newTreasurer) external onlyOwner {
        require(newTreasurer != address(0), "XgoBankTreasury: zero address");
        emit TreasurerChanged(treasurer, newTreasurer);
        treasurer = newTreasurer;
    }

    function pause() external onlyTreasurer {
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyTreasurer {
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Record reserves added to the treasury (ledger only; funds move off-chain).
    function addReserves(uint256 amountCents) external onlyTreasurer whenNotPaused {
        require(amountCents > 0, "XgoBankTreasury: amount must be positive");
        totalReservesCents += amountCents;
        emit ReservesAdded(amountCents, totalReservesCents);
    }

    /// @notice Record reserves withdrawn from the treasury (ledger only).
    function withdrawReserves(uint256 amountCents) external onlyTreasurer whenNotPaused {
        require(amountCents > 0, "XgoBankTreasury: amount must be positive");
        require(totalReservesCents >= amountCents, "XgoBankTreasury: insufficient reserves");
        totalReservesCents -= amountCents;
        emit ReservesWithdrawn(amountCents, totalReservesCents);
    }

    /// @notice Set the minimum reserves target (AUD cents).
    function setMinimumReserves(uint256 newMinimumCents) external onlyTreasurer {
        uint256 oldMinimum = minimumReservesCents;
        minimumReservesCents = newMinimumCents;
        emit MinimumReservesChanged(oldMinimum, newMinimumCents);
    }

    /// @notice Check whether current reserves meet the minimum target.
    function isLiquiditySufficient() external view returns (bool) {
        return totalReservesCents >= minimumReservesCents;
    }

    /// @notice Create an interbank settlement record (e.g. an RBA RITS settlement).
    function createSettlement(
        bytes32 counterpartyHash,
        uint256 amountCents
    ) external onlyTreasurer whenNotPaused returns (uint256 settlementId) {
        require(counterpartyHash != bytes32(0), "XgoBankTreasury: empty counterparty hash");
        require(amountCents > 0, "XgoBankTreasury: amount must be positive");
        settlementId = ++settlementCount;
        settlements[settlementId] = Settlement({
            id: settlementId,
            counterpartyHash: counterpartyHash,
            ritsReferenceHash: bytes32(0),
            amountCents: amountCents,
            status: SettlementStatus.Pending,
            createdAt: block.timestamp,
            settledAt: 0
        });
        emit SettlementCreated(settlementId, amountCents);
    }

    /// @notice Mark a settlement completed once RBA settlement is confirmed off-chain.
    function completeSettlement(uint256 settlementId, bytes32 ritsReferenceHash) external onlyTreasurer {
        Settlement storage s = settlements[settlementId];
        require(s.id != 0, "XgoBankTreasury: settlement does not exist");
        require(s.status == SettlementStatus.Pending, "XgoBankTreasury: settlement not pending");
        s.status = SettlementStatus.Settled;
        s.ritsReferenceHash = ritsReferenceHash;
        s.settledAt = block.timestamp;
        emit SettlementCompleted(settlementId, ritsReferenceHash);
    }

    /// @notice Mark a pending settlement failed. `reasonHash` is a hash of the off-chain reason.
    function failSettlement(uint256 settlementId, string calldata reasonHash) external onlyTreasurer {
        Settlement storage s = settlements[settlementId];
        require(s.id != 0, "XgoBankTreasury: settlement does not exist");
        require(s.status == SettlementStatus.Pending, "XgoBankTreasury: settlement not pending");
        s.status = SettlementStatus.Failed;
        emit SettlementFailed(settlementId, reasonHash);
    }

    function getSettlement(uint256 settlementId) external view returns (Settlement memory) {
        return settlements[settlementId];
    }
}
