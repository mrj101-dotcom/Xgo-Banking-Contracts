// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankAccounts
/// @author Xgo
/// @notice Australian bank accounts: opening, balances, deposits, withdrawals, freeze/unfreeze.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents (1 AUD = 100 cents). Balances are accounting
///      records only; actual money moves off-chain. No personal data is stored
///      on-chain: BSB + account numbers are stored as keccak256 hashes ONLY
///      (never raw BSB or account numbers, never a TFN). Account holders are
///      identified by wallet address only.
contract XgoBankAccounts {
    address public owner;
    address public bank; // bank operator (e.g. the licensed institution's operator address)
    bool public paused;

    uint256 public accountCount;

    /// @notice Australian account types. Offset accounts are linked to a loan elsewhere.
    enum AccountType {
        Transaction,
        Savings,
        TermDeposit,
        Offset,
        Business
    }

    enum AccountStatus {
        Active,
        Frozen,
        Closed
    }

    struct Account {
        uint256 id;
        address holder;
        bytes32 bsbHash; // keccak256 of the BSB number, never the raw BSB
        bytes32 accountNumberHash; // keccak256 of the account number, never the raw number
        AccountType accountType;
        AccountStatus status;
        uint256 balanceCents; // AUD cents
        uint256 openedAt;
        uint256 closedAt;
    }

    mapping(uint256 => Account) public accounts;
    // A holder may hold more than one account; this maps holder -> account ids.
    mapping(address => uint256[]) public accountsOfHolder;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event AccountOpened(uint256 indexed accountId, address indexed holder, AccountType accountType, bytes32 bsbHash, bytes32 accountNumberHash);
    event AccountClosed(uint256 indexed accountId, address indexed holder, uint256 finalBalanceCents);
    event DepositRecorded(uint256 indexed accountId, address indexed holder, uint256 amountCents, uint256 newBalanceCents);
    event WithdrawalRecorded(uint256 indexed accountId, address indexed holder, uint256 amountCents, uint256 newBalanceCents);
    event AccountFrozen(uint256 indexed accountId, address indexed by, string reasonHash);
    event AccountUnfrozen(uint256 indexed accountId, address indexed by);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankAccounts: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankAccounts: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankAccounts: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankAccounts: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankAccounts: zero address");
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

    /// @notice Open an account for a holder. Pass keccak256 hashes of the BSB and
    ///  account number — never the raw values, and never a TFN.
    function openAccount(
        address holder,
        bytes32 bsbHash,
        bytes32 accountNumberHash,
        AccountType accountType
    ) external onlyBank whenNotPaused returns (uint256 accountId) {
        require(holder != address(0), "XgoBankAccounts: zero address");
        require(bsbHash != bytes32(0), "XgoBankAccounts: empty BSB hash");
        require(accountNumberHash != bytes32(0), "XgoBankAccounts: empty account number hash");
        accountId = ++accountCount;
        accounts[accountId] = Account({
            id: accountId,
            holder: holder,
            bsbHash: bsbHash,
            accountNumberHash: accountNumberHash,
            accountType: accountType,
            status: AccountStatus.Active,
            balanceCents: 0,
            openedAt: block.timestamp,
            closedAt: 0
        });
        accountsOfHolder[holder].push(accountId);
        emit AccountOpened(accountId, holder, accountType, bsbHash, accountNumberHash);
    }

    /// @notice Close an account. Only allowed when the balance is zero.
    function closeAccount(uint256 accountId) external onlyBank {
        Account storage a = accounts[accountId];
        require(a.id != 0, "XgoBankAccounts: account does not exist");
        require(a.status != AccountStatus.Closed, "XgoBankAccounts: account already closed");
        require(a.balanceCents == 0, "XgoBankAccounts: balance must be zero to close");
        a.status = AccountStatus.Closed;
        a.closedAt = block.timestamp;
        emit AccountClosed(accountId, a.holder, 0);
    }

    /// @notice Record a deposit (off-chain funds received; this updates the ledger only).
    function recordDeposit(uint256 accountId, uint256 amountCents) external onlyBank whenNotPaused {
        require(amountCents > 0, "XgoBankAccounts: amount must be positive");
        Account storage a = accounts[accountId];
        require(a.id != 0, "XgoBankAccounts: account does not exist");
        require(a.status == AccountStatus.Active, "XgoBankAccounts: account not active");
        a.balanceCents += amountCents;
        emit DepositRecorded(accountId, a.holder, amountCents, a.balanceCents);
    }

    /// @notice Record a withdrawal (off-chain funds paid out; this updates the ledger only).
    function recordWithdrawal(uint256 accountId, uint256 amountCents) external onlyBank whenNotPaused {
        require(amountCents > 0, "XgoBankAccounts: amount must be positive");
        Account storage a = accounts[accountId];
        require(a.id != 0, "XgoBankAccounts: account does not exist");
        require(a.status == AccountStatus.Active, "XgoBankAccounts: account not active");
        require(a.balanceCents >= amountCents, "XgoBankAccounts: insufficient balance");
        a.balanceCents -= amountCents;
        emit WithdrawalRecorded(accountId, a.holder, amountCents, a.balanceCents);
    }

    /// @notice Freeze an account (e.g. suspected fraud or a court order). `reasonHash`
    ///  is a hash of the off-chain reason record — never customer details.
    function freezeAccount(uint256 accountId, string calldata reasonHash) external onlyBank {
        Account storage a = accounts[accountId];
        require(a.id != 0, "XgoBankAccounts: account does not exist");
        require(a.status == AccountStatus.Active, "XgoBankAccounts: account not active");
        a.status = AccountStatus.Frozen;
        emit AccountFrozen(accountId, msg.sender, reasonHash);
    }

    /// @notice Unfreeze a previously frozen account.
    function unfreezeAccount(uint256 accountId) external onlyBank {
        Account storage a = accounts[accountId];
        require(a.id != 0, "XgoBankAccounts: account does not exist");
        require(a.status == AccountStatus.Frozen, "XgoBankAccounts: account not frozen");
        a.status = AccountStatus.Active;
        emit AccountUnfrozen(accountId, msg.sender);
    }

    function getAccount(uint256 accountId) external view returns (Account memory) {
        return accounts[accountId];
    }

    function getAccountsOfHolder(address holder) external view returns (uint256[] memory) {
        return accountsOfHolder[holder];
    }
}
