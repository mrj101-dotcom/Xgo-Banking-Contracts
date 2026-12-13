// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankLoans
/// @author Xgo
/// @notice Australian bank loans: application, approval, disbursement, repayments, interest, default.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents. Interest is quoted in basis points per
///      annum (1 bp = 0.01%). Repayments are ledger records only — actual
///      money moves off-chain. No personal data on-chain: applicant details
///      are opaque hashes / reference IDs only, never a TFN or raw details.
contract XgoBankLoans {
    address public owner;
    address public bank;
    bool public paused;

    uint256 public loanCount;

    enum LoanType {
        HomeLoan,
        PersonalLoan,
        BusinessLoan,
        CarLoan
    }

    enum LoanStatus {
        Applied,
        Approved,
        Disbursed,
        Repaying,
        PaidOff,
        Defaulted,
        Rejected
    }

    struct Loan {
        uint256 id;
        uint256 accountId; // borrowing customer's account id (see XgoBankAccounts)
        bytes32 applicantHash; // hash of the off-chain applicant record, never raw personal data
        LoanType loanType;
        LoanStatus status;
        uint256 principalCents; // AUD cents borrowed
        uint256 interestRateBps; // basis points per annum, e.g. 650 = 6.50% p.a.
        uint256 termMonths;
        uint256 outstandingCents; // principal + accrued interest still owed
        uint256 totalRepaidCents;
        uint256 appliedAt;
        uint256 disbursedAt;
        uint256 lastRepaymentAt;
        uint256 missedPayments;
    }

    mapping(uint256 => Loan) public loans;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event LoanApplied(uint256 indexed loanId, uint256 indexed accountId, LoanType loanType, uint256 principalCents, uint256 interestRateBps, uint256 termMonths);
    event LoanApproved(uint256 indexed loanId, address indexed by);
    event LoanRejected(uint256 indexed loanId, address indexed by, string reasonHash);
    event LoanDisbursed(uint256 indexed loanId, uint256 principalCents);
    event RepaymentRecorded(uint256 indexed loanId, uint256 amountCents, uint256 outstandingCents);
    event InterestAccrued(uint256 indexed loanId, uint256 interestCents, uint256 outstandingCents);
    event LoanPaidOff(uint256 indexed loanId);
    event LoanDefaulted(uint256 indexed loanId, uint256 missedPayments);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankLoans: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankLoans: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankLoans: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankLoans: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankLoans: zero address");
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

    /// @notice Lodge a loan application. `applicantHash` is a hash of the off-chain
    ///  application — never a TFN or raw personal details.
    function applyForLoan(
        uint256 accountId,
        bytes32 applicantHash,
        LoanType loanType,
        uint256 principalCents,
        uint256 interestRateBps,
        uint256 termMonths
    ) external onlyBank whenNotPaused returns (uint256 loanId) {
        require(applicantHash != bytes32(0), "XgoBankLoans: empty applicant hash");
        require(principalCents > 0, "XgoBankLoans: principal must be positive");
        require(interestRateBps > 0, "XgoBankLoans: interest rate must be positive");
        require(termMonths > 0, "XgoBankLoans: term must be positive");
        loanId = ++loanCount;
        loans[loanId] = Loan({
            id: loanId,
            accountId: accountId,
            applicantHash: applicantHash,
            loanType: loanType,
            status: LoanStatus.Applied,
            principalCents: principalCents,
            interestRateBps: interestRateBps,
            termMonths: termMonths,
            outstandingCents: principalCents,
            totalRepaidCents: 0,
            appliedAt: block.timestamp,
            disbursedAt: 0,
            lastRepaymentAt: 0,
            missedPayments: 0
        });
        emit LoanApplied(loanId, accountId, loanType, principalCents, interestRateBps, termMonths);
    }

    /// @notice Approve an application. Disbursement is a separate step.
    function approveLoan(uint256 loanId) external onlyBank {
        Loan storage l = loans[loanId];
        require(l.id != 0, "XgoBankLoans: loan does not exist");
        require(l.status == LoanStatus.Applied, "XgoBankLoans: loan not applied");
        l.status = LoanStatus.Approved;
        emit LoanApproved(loanId, msg.sender);
    }

    /// @notice Reject an application. `reasonHash` is a hash of the off-chain reason.
    function rejectLoan(uint256 loanId, string calldata reasonHash) external onlyBank {
        Loan storage l = loans[loanId];
        require(l.id != 0, "XgoBankLoans: loan does not exist");
        require(l.status == LoanStatus.Applied, "XgoBankLoans: loan not applied");
        l.status = LoanStatus.Rejected;
        emit LoanRejected(loanId, msg.sender, reasonHash);
    }

    /// @notice Disburse an approved loan (record only; funds move off-chain).
    function disburseLoan(uint256 loanId) external onlyBank whenNotPaused {
        Loan storage l = loans[loanId];
        require(l.id != 0, "XgoBankLoans: loan does not exist");
        require(l.status == LoanStatus.Approved, "XgoBankLoans: loan not approved");
        l.status = LoanStatus.Disbursed;
        l.disbursedAt = block.timestamp;
        emit LoanDisbursed(loanId, l.principalCents);
    }

    /// @notice Record a repayment against the outstanding balance.
    function recordRepayment(uint256 loanId, uint256 amountCents) external onlyBank whenNotPaused {
        require(amountCents > 0, "XgoBankLoans: amount must be positive");
        Loan storage l = loans[loanId];
        require(l.id != 0, "XgoBankLoans: loan does not exist");
        require(
            l.status == LoanStatus.Disbursed || l.status == LoanStatus.Repaying,
            "XgoBankLoans: loan not in repayment"
        );
        require(amountCents <= l.outstandingCents, "XgoBankLoans: repayment exceeds outstanding");
        l.outstandingCents -= amountCents;
        l.totalRepaidCents += amountCents;
        l.lastRepaymentAt = block.timestamp;
        if (l.outstandingCents == 0) {
            l.status = LoanStatus.PaidOff;
            emit LoanPaidOff(loanId);
        } else {
            l.status = LoanStatus.Repaying;
        }
        emit RepaymentRecorded(loanId, amountCents, l.outstandingCents);
    }

    /// @notice Accrue interest for a period: simple interest = outstanding * rate bps * days / (365 * 10000).
    function accrueInterest(uint256 loanId, uint256 daysElapsed) external onlyBank whenNotPaused {
        require(daysElapsed > 0, "XgoBankLoans: days must be positive");
        Loan storage l = loans[loanId];
        require(l.id != 0, "XgoBankLoans: loan does not exist");
        require(
            l.status == LoanStatus.Disbursed || l.status == LoanStatus.Repaying,
            "XgoBankLoans: loan not in repayment"
        );
        uint256 interestCents = (l.outstandingCents * l.interestRateBps * daysElapsed) / (365 * 10000);
        l.outstandingCents += interestCents;
        emit InterestAccrued(loanId, interestCents, l.outstandingCents);
    }

    /// @notice Record a missed scheduled repayment. Three missed payments mark the loan in default.
    function recordMissedPayment(uint256 loanId) external onlyBank {
        Loan storage l = loans[loanId];
        require(l.id != 0, "XgoBankLoans: loan does not exist");
        require(
            l.status == LoanStatus.Disbursed || l.status == LoanStatus.Repaying,
            "XgoBankLoans: loan not in repayment"
        );
        l.missedPayments += 1;
        if (l.missedPayments >= 3) {
            l.status = LoanStatus.Defaulted;
            emit LoanDefaulted(loanId, l.missedPayments);
        }
    }

    function getLoan(uint256 loanId) external view returns (Loan memory) {
        return loans[loanId];
    }
}
