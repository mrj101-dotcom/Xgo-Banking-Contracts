# 08 — Escrow (XgoBankEscrow)

- **Contract:** `XgoBankEscrow`
- **File:** `contracts/08_XgoBankEscrow.sol` (204 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian bank escrow on-chain. The bank creates an escrow between a buyer and a seller for an amount in **AUD cents**, with a release deadline and a bank-appointed arbiter. The buyer funds it, then the amount is released to the seller (by the bank, or by the buyer once the deadline has passed) or refunded to the buyer. Either party can dispute a funded escrow, and the arbiter resolves the dispute — release to the seller, or refund to the buyer. Amounts are ledger records only; actual funds are held and moved off-chain. Buyer and seller are addresses only; no personal data is stored.

## Key terms defined

- **Escrow** — a record with an id, a buyer address, a seller address, a deal-reference hash, an amount in AUD cents, a release deadline, a status, created/resolved timestamps, and an arbiter address.
- **Escrow status** — `Created`, `Funded`, `Released`, `Refunded`, `Disputed`, `Cancelled`.
- **Deal-reference hash** — a hash of the off-chain deal / contract reference. Never raw deal details.
- **Release deadline** — the time after which the buyer may release the escrow to the seller themselves; before then only the bank can release it.
- **Arbiter** — the bank-appointed address that resolves disputes. Only the arbiter can call `resolveDispute`.
- **Dispute** — a funded escrow challenged by the buyer or the seller; while disputed, the funds are held until the arbiter decides.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new escrow activity; reads stay open. |
| `createEscrow(buyer, seller, dealReferenceHash, amountCents, releaseDeadline, arbiter)` | Bank only, when not paused. Creates an escrow and returns its id. Buyer and seller must differ and be non-zero; amount must be positive; deadline must be in the future; arbiter must be non-zero. |
| `fundEscrow(escrowId)` | Bank only, when not paused. Records that the buyer has funded a Created escrow (funds held off-chain). |
| `releaseEscrow(escrowId)` | Anyone, when not paused — but only the bank/owner, or the buyer once the release deadline has passed. Releases a Funded escrow to the seller (record only). |
| `refundEscrow(escrowId)` | Bank only, when not paused. Refunds a Funded or Disputed escrow to the buyer (record only). |
| `disputeEscrow(escrowId, reasonHash)` | Buyer or seller, when not paused. Opens a dispute on a Funded escrow. |
| `resolveDispute(escrowId, releaseToSeller)` | Arbiter only, when not paused. Resolves a Disputed escrow: `true` releases to the seller, `false` refunds to the buyer. |
| `cancelEscrow(escrowId)` | Bank only. Cancels a Created (unfunded) escrow. |
| `getEscrow(escrowId)` (view) | Returns the full escrow record. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `EscrowCreated(escrowId, buyer, seller, amountCents, releaseDeadline)`
- `EscrowFunded(escrowId, amountCents)`
- `EscrowReleased(escrowId, to, amountCents)` — `to` is the seller.
- `EscrowRefunded(escrowId, to, amountCents)` — `to` is the buyer.
- `EscrowDisputed(escrowId, by, reasonHash)`
- `EscrowDisputeResolved(escrowId, arbiter, releasedToSeller)`
- `EscrowCancelled(escrowId, by)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankEscrow: caller is not owner"`, `"XgoBankEscrow: caller is not bank"`, `"XgoBankEscrow: paused"`, `"XgoBankEscrow: escrow does not exist"`, `"XgoBankEscrow: escrow not created"`, `"XgoBankEscrow: escrow not funded"`, `"XgoBankEscrow: escrow not funded or disputed"`, `"XgoBankEscrow: escrow not disputed"`, `"XgoBankEscrow: escrow already funded or resolved"`, `"XgoBankEscrow: not authorised to release"`, `"XgoBankEscrow: caller is not a party"`, `"XgoBankEscrow: caller is not arbiter"`, `"XgoBankEscrow: buyer and seller must differ"`, `"XgoBankEscrow: amount must be positive"`, `"XgoBankEscrow: deadline must be in the future"`, `"XgoBankEscrow: zero buyer address"`, `"XgoBankEscrow: zero seller address"`, `"XgoBankEscrow: zero arbiter address"`, `"XgoBankEscrow: zero address"`.

## Inputs / outputs

- **In:** buyer and seller addresses, deal-reference hashes, amounts in AUD cents, release deadlines, arbiter addresses, reason hashes, a release/refund choice.
- **Out:** escrow ids (starting at 1), escrow records, statuses, resolved timestamps. No funds move; no personal data is stored — parties are addresses only.

## Links to other contracts

- **02 — Payments (`XgoBankPayments`)** is how the funding, release and refund would be recorded as payments between accounts (off-chain linkage; this contract records the escrow-side ledger).
- **01 — Accounts (`XgoBankAccounts`)** — in a real system the buyer and seller would each hold accounts here; this contract identifies them by address only.
- **10 — Audit (`XgoBankAudit`)** has an `Escrow` entry category, so escrow creation, funding, release, refund and dispute resolution can be recorded in the audit register.
