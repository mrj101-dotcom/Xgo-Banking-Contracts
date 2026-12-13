// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title XgoBankEscrow
/// @author Xgo
/// @notice Australian bank escrow: buyer/seller funds held, released on conditions, dispute, refund.
/// @dev Educational / unaudited demo only. No real funds, no deployment.
///      Amounts are in AUD cents. Escrow amounts are ledger records only —
///      actual funds are held off-chain. Buyer and seller are identified by
///      wallet address only; no personal data is stored on-chain.
contract XgoBankEscrow {
    address public owner;
    address public bank;
    bool public paused;

    uint256 public escrowCount;

    enum EscrowStatus {
        Created,
        Funded,
        Released,
        Refunded,
        Disputed,
        Cancelled
    }

    struct Escrow {
        uint256 id;
        address buyer;
        address seller;
        bytes32 dealReferenceHash; // hash of the off-chain deal / contract reference — never raw details
        uint256 amountCents; // AUD cents
        uint256 releaseDeadline; // buyer must confirm or the escrow can be released/refunded after this time
        EscrowStatus status;
        uint256 createdAt;
        uint256 resolvedAt;
        address arbiter; // bank-appointed arbiter for disputes
    }

    mapping(uint256 => Escrow) public escrows;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BankChanged(address indexed previousBank, address indexed newBank);
    event Paused(address indexed by);
    event Unpaused(address indexed by);
    event EscrowCreated(uint256 indexed escrowId, address indexed buyer, address indexed seller, uint256 amountCents, uint256 releaseDeadline);
    event EscrowFunded(uint256 indexed escrowId, uint256 amountCents);
    event EscrowReleased(uint256 indexed escrowId, address indexed to, uint256 amountCents);
    event EscrowRefunded(uint256 indexed escrowId, address indexed to, uint256 amountCents);
    event EscrowDisputed(uint256 indexed escrowId, address indexed by, string reasonHash);
    event EscrowDisputeResolved(uint256 indexed escrowId, address indexed arbiter, bool releasedToSeller);
    event EscrowCancelled(uint256 indexed escrowId, address indexed by);

    modifier onlyOwner() {
        require(msg.sender == owner, "XgoBankEscrow: caller is not owner");
        _;
    }

    modifier onlyBank() {
        require(msg.sender == bank || msg.sender == owner, "XgoBankEscrow: caller is not bank");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "XgoBankEscrow: paused");
        _;
    }

    constructor() {
        owner = msg.sender;
        bank = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "XgoBankEscrow: zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setBank(address newBank) external onlyOwner {
        require(newBank != address(0), "XgoBankEscrow: zero address");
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

    /// @notice Create an escrow agreement between a buyer and a seller.
    function createEscrow(
        address buyer,
        address seller,
        bytes32 dealReferenceHash,
        uint256 amountCents,
        uint256 releaseDeadline,
        address arbiter
    ) external onlyBank whenNotPaused returns (uint256 escrowId) {
        require(buyer != address(0), "XgoBankEscrow: zero buyer address");
        require(seller != address(0), "XgoBankEscrow: zero seller address");
        require(buyer != seller, "XgoBankEscrow: buyer and seller must differ");
        require(amountCents > 0, "XgoBankEscrow: amount must be positive");
        require(releaseDeadline > block.timestamp, "XgoBankEscrow: deadline must be in the future");
        require(arbiter != address(0), "XgoBankEscrow: zero arbiter address");
        escrowId = ++escrowCount;
        escrows[escrowId] = Escrow({
            id: escrowId,
            buyer: buyer,
            seller: seller,
            dealReferenceHash: dealReferenceHash,
            amountCents: amountCents,
            releaseDeadline: releaseDeadline,
            status: EscrowStatus.Created,
            createdAt: block.timestamp,
            resolvedAt: 0,
            arbiter: arbiter
        });
        emit EscrowCreated(escrowId, buyer, seller, amountCents, releaseDeadline);
    }

    /// @notice Record that the buyer has funded the escrow (funds held off-chain).
    function fundEscrow(uint256 escrowId) external onlyBank whenNotPaused {
        Escrow storage e = escrows[escrowId];
        require(e.id != 0, "XgoBankEscrow: escrow does not exist");
        require(e.status == EscrowStatus.Created, "XgoBankEscrow: escrow not created");
        e.status = EscrowStatus.Funded;
        emit EscrowFunded(escrowId, e.amountCents);
    }

    /// @notice Release the escrowed amount to the seller (record only; funds move off-chain).
    ///  Callable by the bank, or by the buyer once the release deadline has passed.
    function releaseEscrow(uint256 escrowId) external whenNotPaused {
        Escrow storage e = escrows[escrowId];
        require(e.id != 0, "XgoBankEscrow: escrow does not exist");
        require(e.status == EscrowStatus.Funded, "XgoBankEscrow: escrow not funded");
        require(
            msg.sender == bank || msg.sender == owner || (msg.sender == e.buyer && block.timestamp >= e.releaseDeadline),
            "XgoBankEscrow: not authorised to release"
        );
        e.status = EscrowStatus.Released;
        e.resolvedAt = block.timestamp;
        emit EscrowReleased(escrowId, e.seller, e.amountCents);
    }

    /// @notice Refund the escrowed amount to the buyer (record only; funds move off-chain).
    function refundEscrow(uint256 escrowId) external onlyBank whenNotPaused {
        Escrow storage e = escrows[escrowId];
        require(e.id != 0, "XgoBankEscrow: escrow does not exist");
        require(
            e.status == EscrowStatus.Funded || e.status == EscrowStatus.Disputed,
            "XgoBankEscrow: escrow not funded or disputed"
        );
        e.status = EscrowStatus.Refunded;
        e.resolvedAt = block.timestamp;
        emit EscrowRefunded(escrowId, e.buyer, e.amountCents);
    }

    /// @notice Open a dispute on a funded escrow. `reasonHash` is a hash of the off-chain reason.
    function disputeEscrow(uint256 escrowId, string calldata reasonHash) external whenNotPaused {
        Escrow storage e = escrows[escrowId];
        require(e.id != 0, "XgoBankEscrow: escrow does not exist");
        require(e.status == EscrowStatus.Funded, "XgoBankEscrow: escrow not funded");
        require(msg.sender == e.buyer || msg.sender == e.seller, "XgoBankEscrow: caller is not a party");
        e.status = EscrowStatus.Disputed;
        emit EscrowDisputed(escrowId, msg.sender, reasonHash);
    }

    /// @notice The arbiter resolves a disputed escrow: release to the seller, or refund to the buyer.
    function resolveDispute(uint256 escrowId, bool releaseToSeller) external whenNotPaused {
        Escrow storage e = escrows[escrowId];
        require(e.id != 0, "XgoBankEscrow: escrow does not exist");
        require(e.status == EscrowStatus.Disputed, "XgoBankEscrow: escrow not disputed");
        require(msg.sender == e.arbiter, "XgoBankEscrow: caller is not arbiter");
        e.resolvedAt = block.timestamp;
        if (releaseToSeller) {
            e.status = EscrowStatus.Released;
            emit EscrowReleased(escrowId, e.seller, e.amountCents);
        } else {
            e.status = EscrowStatus.Refunded;
            emit EscrowRefunded(escrowId, e.buyer, e.amountCents);
        }
        emit EscrowDisputeResolved(escrowId, msg.sender, releaseToSeller);
    }

    /// @notice Cancel an unfunded escrow.
    function cancelEscrow(uint256 escrowId) external onlyBank {
        Escrow storage e = escrows[escrowId];
        require(e.id != 0, "XgoBankEscrow: escrow does not exist");
        require(e.status == EscrowStatus.Created, "XgoBankEscrow: escrow already funded or resolved");
        e.status = EscrowStatus.Cancelled;
        e.resolvedAt = block.timestamp;
        emit EscrowCancelled(escrowId, msg.sender);
    }

    function getEscrow(uint256 escrowId) external view returns (Escrow memory) {
        return escrows[escrowId];
    }
}
