# 07 — Cards (XgoBankCards)

- **Contract:** `XgoBankCards`
- **File:** `contracts/07_XgoBankCards.sol` (227 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian bank cards on-chain. The bank issues a debit, credit or prepaid card against an account, activates it, and can block, unblock or cancel it. Each card has a daily spending limit in **AUD cents**, and transactions are recorded against it — a transaction that would exceed the daily limit is recorded as **declined**, not processed. Card numbers are **never** stored on-chain: only a `keccak256` hash of the off-chain card reference. No PINs, CVVs or expiry dates are stored. Transactions are ledger records only.

## Key terms defined

- **Card** — a record with an id, an account id, a holder address, a card-reference hash, a card type, a status, a daily limit in AUD cents, and issued/activated timestamps.
- **Card type** — `Debit`, `Credit`, `Prepaid`.
- **Card status** — `Issued`, `Active`, `Blocked`, `Cancelled`.
- **Card-reference hash** — `keccak256` of the off-chain card reference. Never the card number, PIN or CVV.
- **Daily limit** — the maximum AUD cents a card may spend in a calendar day (unix days). 0 means no limit set.
- **Card transaction** — a record with an id, a card id, a merchant hash, an amount in AUD cents, a timestamp, and a declined flag.
- **Merchant hash** — a hash of the off-chain merchant reference. Never raw merchant or customer details.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new card activity; reads stay open. |
| `issueCard(accountId, holder, cardReferenceHash, cardType, dailyLimitCents)` | Bank only, when not paused. Issues a card in Issued status and returns its id. |
| `activateCard(cardId)` | Bank only. Activates an Issued card. |
| `blockCard(cardId, reasonHash)` | Bank only. Blocks an Active card (e.g. lost, stolen or suspected fraud). |
| `unblockCard(cardId)` | Bank only. Unblocks a Blocked card back to Active. |
| `cancelCard(cardId)` | Bank only. Cancels a card permanently. |
| `setCardLimit(cardId, newDailyLimitCents)` | Bank only. Changes a card's daily spending limit (AUD cents); cannot be used on a Cancelled card. |
| `recordTransaction(cardId, merchantHash, amountCents)` | Bank only, when not paused. Records a card transaction and returns its id. Card must be Active. If the amount would exceed the daily limit, the transaction is recorded as declined and the spend is not counted; otherwise it counts toward that day's spend. |
| `getCard(cardId)` (view) | Returns the full card record. |
| `getCardTransaction(transactionId)` (view) | Returns the full card transaction record. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `CardIssued(cardId, accountId, holder, cardType, dailyLimitCents)`
- `CardActivated(cardId, by)`
- `CardBlocked(cardId, by, reasonHash)`
- `CardUnblocked(cardId, by)`
- `CardCancelled(cardId, by)`
- `CardLimitChanged(cardId, oldLimitCents, newLimitCents)`
- `CardTransactionRecorded(transactionId, cardId, amountCents, declined)`
- `CardTransactionDeclined(transactionId, cardId, reasonHash)` — emitted alongside `CardTransactionRecorded` when a transaction is declined; the reason is the fixed string `"XgoBankCards: daily limit exceeded"`.

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankCards: caller is not owner"`, `"XgoBankCards: caller is not bank"`, `"XgoBankCards: paused"`, `"XgoBankCards: card does not exist"`, `"XgoBankCards: card not issued"`, `"XgoBankCards: card not active"`, `"XgoBankCards: card not blocked"`, `"XgoBankCards: card already cancelled"`, `"XgoBankCards: card cancelled"`, `"XgoBankCards: amount must be positive"`, `"XgoBankCards: empty card reference hash"`, `"XgoBankCards: zero address"`.

## Inputs / outputs

- **In:** account ids, holder addresses, card-reference hashes, card types, daily limits in AUD cents, merchant hashes, transaction amounts in AUD cents.
- **Out:** card ids and transaction ids (both starting at 1), card records, transaction records, daily spend per card. No funds move; no personal data is stored — card numbers are hashes only.

## Links to other contracts

- **01 — Accounts (`XgoBankAccounts`)** holds the `accountId` each card is issued against.
- **02 — Payments (`XgoBankPayments`)** records account-to-account payments; card transactions here are the separate card-spend ledger.
- **06 — Compliance (`XgoBankCompliance`)** can open a fraud-investigation case for a blocked card's account.
- **10 — Audit (`XgoBankAudit`)** has a `Card` entry category, so card issues, blocks, cancellations and transactions can be recorded in the audit register.
