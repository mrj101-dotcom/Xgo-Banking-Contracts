// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankSavings
/// @author Xgo
/// @notice Australian savings accounts: interest accrual, lock periods, withdrawals.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents. Interest is in basis points per annum
///      (1 bp = 0.01%). Balances are ledger records only; actual money moves
///      off-chain. No personal data on-chain — holders are addresses only.
contract XgoBankSavings {
    address public owner;
    address public bank;
    bool public paused;

    uint256 public savingsAccountCount;

    enum SavingsStatus {
        Active,
        Locked,
        Closed
    }

    struct SavingsAccount {
        uint256 id;
        uint256 accountId; // linked transaction/savings account id (see XgoBankAccounts)
        address holder;
        uint256 balanceCents; // AUD cents
        uint256 interestRateBps; // basis points per annum, e.g. 450 = 4.50% p.a.
        uint256 lockUntil; // timestamp until which withdrawals are blocked; 0 = no lock (e.g. at-call savings)
        uint256 accruedInterestCents;
        uint256 openedAt;
        SavingsStatus status;
    }

    mapping(uint256 => SavingsAccount) public savingsAccounts;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event SavingsAccountOpened(uint256 indexed savingsId, uint256 indexed accountId, address indexed holder, uint256 interestRateBps, uint256 lockUntil);
    event SavingsAccountClosed(uint256 indexed savingsId, uint256 finalBalanceCents);
    event SavingsDepositRecorded(uint256 indexed savingsId, uint256 amountCents, uint256 newBalanceCents);
    event SavingsWithdrawalRecorded(uint256 indexed savingsId, uint256 amountCents, uint256 newBalanceCents);
    event InterestAccrued(uint256 indexed savingsId, uint256 interestCents, uint256 newBalanceCents);
    event SavingsLocked(uint256 indexed savingsId, uint256 lockUntil);
    event SavingsUnlocked(uint256 indexed savingsId);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankSavings: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankSavings: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankSavings: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankSavings: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankSavings: zero address");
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

    /// @notice Open a savings account. `lockDurationSeconds` = 0 for an at-call
    ///  savings account; pass a positive duration for a term deposit style lock.
    function openSavingsAccount(
        uint256 accountId,
        address holder,
        uint256 interestRateBps,
        uint256 lockDurationSeconds
    ) external onlyBank whenNotPaused returns (uint256 savingsId) {
        require(holder != address(0), "XgoBankSavings: zero address");
        require(interestRateBps > 0, "XgoBankSavings: interest rate must be positive");
        uint256 lockUntil = lockDurationSeconds == 0 ? 0 : block.timestamp + lockDurationSeconds;
        savingsId = ++savingsAccountCount;
        savingsAccounts[savingsId] = SavingsAccount({
            id: savingsId,
            accountId: accountId,
            holder: holder,
            balanceCents: 0,
            interestRateBps: interestRateBps,
            lockUntil: lockUntil,
            accruedInterestCents: 0,
            openedAt: block.timestamp,
            status: lockDurationSeconds == 0 ? SavingsStatus.Active : SavingsStatus.Locked
        });
        emit SavingsAccountOpened(savingsId, accountId, holder, interestRateBps, lockUntil);
    }

    /// @notice Close a savings account. Only allowed when the balance is zero.
    function closeSavingsAccount(uint256 savingsId) external onlyBank {
        SavingsAccount storage s = savingsAccounts[savingsId];
        require(s.id != 0, "XgoBankSavings: savings account does not exist");
        require(s.status != SavingsStatus.Closed, "XgoBankSavings: already closed");
        require(s.balanceCents == 0, "XgoBankSavings: balance must be zero to close");
        s.status = SavingsStatus.Closed;
        emit SavingsAccountClosed(savingsId, 0);
    }

    /// @notice Record a deposit into a savings account (ledger only).
    function recordDeposit(uint256 savingsId, uint256 amountCents) external onlyBank whenNotPaused {
        require(amountCents > 0, "XgoBankSavings: amount must be positive");
        SavingsAccount storage s = savingsAccounts[savingsId];
        require(s.id != 0, "XgoBankSavings: savings account does not exist");
        require(s.status != SavingsStatus.Closed, "XgoBankSavings: savings account closed");
        s.balanceCents += amountCents;
        emit SavingsDepositRecorded(savingsId, amountCents, s.balanceCents);
    }

    /// @notice Record a withdrawal. Blocked while the lock period is still running.
    function recordWithdrawal(uint256 savingsId, uint256 amountCents) external onlyBank whenNotPaused {
        require(amountCents > 0, "XgoBankSavings: amount must be positive");
        SavingsAccount storage s = savingsAccounts[savingsId];
        require(s.id != 0, "XgoBankSavings: savings account does not exist");
        require(s.status != SavingsStatus.Closed, "XgoBankSavings: savings account closed");
        require(block.timestamp >= s.lockUntil, "XgoBankSavings: account locked until maturity");
        require(s.balanceCents >= amountCents, "XgoBankSavings: insufficient balance");
        s.balanceCents -= amountCents;
        emit SavingsWithdrawalRecorded(savingsId, amountCents, s.balanceCents);
    }

    /// @notice Accrue interest for a period: simple interest = balance * rate bps * days / (365 * 10000).
    ///  Interest is credited to the balance and tracked separately.
    function accrueInterest(uint256 savingsId, uint256 daysElapsed) external onlyBank whenNotPaused {
        require(daysElapsed > 0, "XgoBankSavings: days must be positive");
        SavingsAccount storage s = savingsAccounts[savingsId];
        require(s.id != 0, "XgoBankSavings: savings account does not exist");
        require(s.status != SavingsStatus.Closed, "XgoBankSavings: savings account closed");
        uint256 interestCents = (s.balanceCents * s.interestRateBps * daysElapsed) / (365 * 10000);
        s.balanceCents += interestCents;
        s.accruedInterestCents += interestCents;
        emit InterestAccrued(savingsId, interestCents, s.balanceCents);
    }

    /// @notice Extend or set a lock period on an active savings account.
    function lockSavings(uint256 savingsId, uint256 lockDurationSeconds) external onlyBank {
        require(lockDurationSeconds > 0, "XgoBankSavings: lock duration must be positive");
        SavingsAccount storage s = savingsAccounts[savingsId];
        require(s.id != 0, "XgoBankSavings: savings account does not exist");
        require(s.status == SavingsStatus.Active, "XgoBankSavings: savings account not active");
        s.lockUntil = block.timestamp + lockDurationSeconds;
        s.status = SavingsStatus.Locked;
        emit SavingsLocked(savingsId, s.lockUntil);
    }

    /// @notice Release a lock once its maturity time has passed.
    function unlockSavings(uint256 savingsId) external onlyBank {
        SavingsAccount storage s = savingsAccounts[savingsId];
        require(s.id != 0, "XgoBankSavings: savings account does not exist");
        require(s.status == SavingsStatus.Locked, "XgoBankSavings: savings account not locked");
        require(block.timestamp >= s.lockUntil, "XgoBankSavings: lock period not over");
        s.status = SavingsStatus.Active;
        emit SavingsUnlocked(savingsId);
    }

    function getSavingsAccount(uint256 savingsId) external view returns (SavingsAccount memory) {
        return savingsAccounts[savingsId];
    }
}
