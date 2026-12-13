// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankPayments
/// @author Xgo
/// @notice Australian bank payments: transfers between accounts, payment records and limits.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents. Payments are ledger records only — actual
///      settlement (e.g. via the RBA's RITS / NPP) happens off-chain and is
///      referenced by an opaque settlement reference hash. No personal data
///      is stored on-chain: payee details are hashes / opaque references only.
contract XgoBankPayments {
    address public owner;
    address public bank;
    bool public paused;

    uint256 public paymentCount;

    /// @notice Daily transfer limit in AUD cents, per account. 0 = no limit set.
    uint256 public dailyLimitCents;
    /// @notice Per-payment limit in AUD cents. 0 = no limit set.
    uint256 public perPaymentLimitCents;

    enum PaymentMethod {
        InternalTransfer,
        BPay,
        Osko,
        DirectDebit,
        DirectCredit
    }

    enum PaymentStatus {
        Pending,
        Completed,
        Failed,
        Reversed
    }

    struct Payment {
        uint256 id;
        uint256 fromAccountId;
        uint256 toAccountId;
        bytes32 payeeReferenceHash; // hash of the off-chain payee reference (e.g. BPay reference), never raw details
        bytes32 settlementReferenceHash; // opaque RBA / RITS-style settlement reference hash
        uint256 amountCents;
        PaymentMethod method;
        PaymentStatus status;
        uint256 createdAt;
        uint256 completedAt;
    }

    mapping(uint256 => Payment) public payments;
    // account id -> day (unix days) -> total cents moved that day
    mapping(uint256 => mapping(uint256 => uint256)) public dailyVolumeCents;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event LimitsChanged(uint256 dailyLimitCents, uint256 perPaymentLimitCents);
    event PaymentCreated(uint256 indexed paymentId, uint256 indexed fromAccountId, uint256 indexed toAccountId, uint256 amountCents, PaymentMethod method);
    event PaymentCompleted(uint256 indexed paymentId, bytes32 settlementReferenceHash);
    event PaymentFailed(uint256 indexed paymentId, string reasonHash);
    event PaymentReversed(uint256 indexed paymentId, address indexed by, string reasonHash);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankPayments: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankPayments: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankPayments: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankPayments: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankPayments: zero address");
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

    /// @notice Set the daily and per-payment limits (AUD cents). 0 disables that limit.
    function setLimits(uint256 newDailyLimitCents, uint256 newPerPaymentLimitCents) external onlyBank {
        dailyLimitCents = newDailyLimitCents;
        perPaymentLimitCents = newPerPaymentLimitCents;
        emit LimitsChanged(newDailyLimitCents, newPerPaymentLimitCents);
    }

    /// @notice Create a payment record between two account ids. Limits are enforced here.
    function createPayment(
        uint256 fromAccountId,
        uint256 toAccountId,
        bytes32 payeeReferenceHash,
        uint256 amountCents,
        PaymentMethod method
    ) external onlyBank whenNotPaused returns (uint256 paymentId) {
        require(fromAccountId != toAccountId, "XgoBankPayments: same account");
        require(amountCents > 0, "XgoBankPayments: amount must be positive");
        if (perPaymentLimitCents > 0) {
            require(amountCents <= perPaymentLimitCents, "XgoBankPayments: exceeds per-payment limit");
        }
        uint256 day = block.timestamp / 1 days;
        if (dailyLimitCents > 0) {
            require(
                dailyVolumeCents[fromAccountId][day] + amountCents <= dailyLimitCents,
                "XgoBankPayments: exceeds daily limit"
            );
        }
        paymentId = ++paymentCount;
        payments[paymentId] = Payment({
            id: paymentId,
            fromAccountId: fromAccountId,
            toAccountId: toAccountId,
            payeeReferenceHash: payeeReferenceHash,
            settlementReferenceHash: bytes32(0),
            amountCents: amountCents,
            method: method,
            status: PaymentStatus.Pending,
            createdAt: block.timestamp,
            completedAt: 0
        });
        dailyVolumeCents[fromAccountId][day] += amountCents;
        emit PaymentCreated(paymentId, fromAccountId, toAccountId, amountCents, method);
    }

    /// @notice Mark a pending payment completed once off-chain settlement is confirmed.
    function completePayment(uint256 paymentId, bytes32 settlementReferenceHash) external onlyBank {
        Payment storage p = payments[paymentId];
        require(p.id != 0, "XgoBankPayments: payment does not exist");
        require(p.status == PaymentStatus.Pending, "XgoBankPayments: payment not pending");
        p.status = PaymentStatus.Completed;
        p.settlementReferenceHash = settlementReferenceHash;
        p.completedAt = block.timestamp;
        emit PaymentCompleted(paymentId, settlementReferenceHash);
    }

    /// @notice Mark a pending payment failed. `reasonHash` is a hash of the off-chain reason.
    function failPayment(uint256 paymentId, string calldata reasonHash) external onlyBank {
        Payment storage p = payments[paymentId];
        require(p.id != 0, "XgoBankPayments: payment does not exist");
        require(p.status == PaymentStatus.Pending, "XgoBankPayments: payment not pending");
        p.status = PaymentStatus.Failed;
        emit PaymentFailed(paymentId, reasonHash);
    }

    /// @notice Reverse a completed payment (e.g. duplicate or mistaken payment).
    function reversePayment(uint256 paymentId, string calldata reasonHash) external onlyBank {
        Payment storage p = payments[paymentId];
        require(p.id != 0, "XgoBankPayments: payment does not exist");
        require(p.status == PaymentStatus.Completed, "XgoBankPayments: payment not completed");
        p.status = PaymentStatus.Reversed;
        emit PaymentReversed(paymentId, msg.sender, reasonHash);
    }

    function getPayment(uint256 paymentId) external view returns (Payment memory) {
        return payments[paymentId];
    }

    function dailyVolumeFor(uint256 accountId, uint256 day) external view returns (uint256) {
        return dailyVolumeCents[accountId][day];
    }
}
