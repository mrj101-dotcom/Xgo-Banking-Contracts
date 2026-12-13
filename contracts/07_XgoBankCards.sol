// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankCards
/// @author Xgo
/// @notice Australian bank cards: issue, activate, block, limits, transactions.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents. Card numbers are NEVER stored on-chain —
///      only a keccak256 hash of the off-chain card reference. No PINs, CVVs
///      or expiry dates are stored. Transactions are ledger records only.
contract XgoBankCards {
    address public owner;
    address public bank;
    bool public paused;

    uint256 public cardCount;
    uint256 public transactionCount;

    enum CardType {
        Debit,
        Credit,
        Prepaid
    }

    enum CardStatus {
        Issued,
        Active,
        Blocked,
        Cancelled
    }

    struct Card {
        uint256 id;
        uint256 accountId;
        address holder;
        bytes32 cardReferenceHash; // keccak256 of the off-chain card reference — never the card number
        CardType cardType;
        CardStatus status;
        uint256 dailyLimitCents; // AUD cents per day; 0 = no limit set
        uint256 issuedAt;
        uint256 activatedAt;
    }

    struct CardTransaction {
        uint256 id;
        uint256 cardId;
        bytes32 merchantHash; // hash of the off-chain merchant reference — never raw merchant/customer details
        uint256 amountCents; // AUD cents
        uint256 timestamp;
        bool declined;
    }

    mapping(uint256 => Card) public cards;
    mapping(uint256 => CardTransaction) public cardTransactions;
    // card id -> day (unix days) -> total cents spent that day
    mapping(uint256 => mapping(uint256 => uint256)) public cardDailySpendCents;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event CardIssued(uint256 indexed cardId, uint256 indexed accountId, address indexed holder, CardType cardType, uint256 dailyLimitCents);
    event CardActivated(uint256 indexed cardId, address indexed by);
    event CardBlocked(uint256 indexed cardId, address indexed by, string reasonHash);
    event CardUnblocked(uint256 indexed cardId, address indexed by);
    event CardCancelled(uint256 indexed cardId, address indexed by);
    event CardLimitChanged(uint256 indexed cardId, uint256 oldLimitCents, uint256 newLimitCents);
    event CardTransactionRecorded(uint256 indexed transactionId, uint256 indexed cardId, uint256 amountCents, bool declined);
    event CardTransactionDeclined(uint256 indexed transactionId, uint256 indexed cardId, string reasonHash);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankCards: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankCards: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankCards: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankCards: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankCards: zero address");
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

    /// @notice Issue a card. Pass a hash of the off-chain card reference — never
    ///  the card number, PIN or CVV.
    function issueCard(
        uint256 accountId,
        address holder,
        bytes32 cardReferenceHash,
        CardType cardType,
        uint256 dailyLimitCents
    ) external onlyBank whenNotPaused returns (uint256 cardId) {
        require(holder != address(0), "XgoBankCards: zero address");
        require(cardReferenceHash != bytes32(0), "XgoBankCards: empty card reference hash");
        cardId = ++cardCount;
        cards[cardId] = Card({
            id: cardId,
            accountId: accountId,
            holder: holder,
            cardReferenceHash: cardReferenceHash,
            cardType: cardType,
            status: CardStatus.Issued,
            dailyLimitCents: dailyLimitCents,
            issuedAt: block.timestamp,
            activatedAt: 0
        });
        emit CardIssued(cardId, accountId, holder, cardType, dailyLimitCents);
    }

    /// @notice Activate an issued card.
    function activateCard(uint256 cardId) external onlyBank {
        Card storage c = cards[cardId];
        require(c.id != 0, "XgoBankCards: card does not exist");
        require(c.status == CardStatus.Issued, "XgoBankCards: card not issued");
        c.status = CardStatus.Active;
        c.activatedAt = block.timestamp;
        emit CardActivated(cardId, msg.sender);
    }

    /// @notice Block a card (e.g. lost, stolen or suspected fraud).
    function blockCard(uint256 cardId, string calldata reasonHash) external onlyBank {
        Card storage c = cards[cardId];
        require(c.id != 0, "XgoBankCards: card does not exist");
        require(c.status == CardStatus.Active, "XgoBankCards: card not active");
        c.status = CardStatus.Blocked;
        emit CardBlocked(cardId, msg.sender, reasonHash);
    }

    /// @notice Unblock a previously blocked card.
    function unblockCard(uint256 cardId) external onlyBank {
        Card storage c = cards[cardId];
        require(c.id != 0, "XgoBankCards: card does not exist");
        require(c.status == CardStatus.Blocked, "XgoBankCards: card not blocked");
        c.status = CardStatus.Active;
        emit CardUnblocked(cardId, msg.sender);
    }

    /// @notice Cancel a card permanently.
    function cancelCard(uint256 cardId) external onlyBank {
        Card storage c = cards[cardId];
        require(c.id != 0, "XgoBankCards: card does not exist");
        require(c.status != CardStatus.Cancelled, "XgoBankCards: card already cancelled");
        c.status = CardStatus.Cancelled;
        emit CardCancelled(cardId, msg.sender);
    }

    /// @notice Change a card's daily spending limit (AUD cents).
    function setCardLimit(uint256 cardId, uint256 newDailyLimitCents) external onlyBank {
        Card storage c = cards[cardId];
        require(c.id != 0, "XgoBankCards: card does not exist");
        require(c.status != CardStatus.Cancelled, "XgoBankCards: card cancelled");
        uint256 oldLimit = c.dailyLimitCents;
        c.dailyLimitCents = newDailyLimitCents;
        emit CardLimitChanged(cardId, oldLimit, newDailyLimitCents);
    }

    /// @notice Record a card transaction (ledger only). Enforces the daily limit;
    ///  transactions over the limit are recorded as declined, not processed.
    function recordTransaction(
        uint256 cardId,
        bytes32 merchantHash,
        uint256 amountCents
    ) external onlyBank whenNotPaused returns (uint256 transactionId) {
        require(amountCents > 0, "XgoBankCards: amount must be positive");
        Card storage c = cards[cardId];
        require(c.id != 0, "XgoBankCards: card does not exist");
        require(c.status == CardStatus.Active, "XgoBankCards: card not active");
        transactionId = ++transactionCount;
        uint256 day = block.timestamp / 1 days;
        bool declined = false;
        if (c.dailyLimitCents > 0 && cardDailySpendCents[cardId][day] + amountCents > c.dailyLimitCents) {
            declined = true;
        }
        cardTransactions[transactionId] = CardTransaction({
            id: transactionId,
            cardId: cardId,
            merchantHash: merchantHash,
            amountCents: amountCents,
            timestamp: block.timestamp,
            declined: declined
        });
        if (declined) {
            emit CardTransactionRecorded(transactionId, cardId, amountCents, true);
            emit CardTransactionDeclined(transactionId, cardId, "XgoBankCards: daily limit exceeded");
        } else {
            cardDailySpendCents[cardId][day] += amountCents;
            emit CardTransactionRecorded(transactionId, cardId, amountCents, false);
        }
    }

    function getCard(uint256 cardId) external view returns (Card memory) {
        return cards[cardId];
    }

    function getCardTransaction(uint256 transactionId) external view returns (CardTransaction memory) {
        return cardTransactions[transactionId];
    }
}
