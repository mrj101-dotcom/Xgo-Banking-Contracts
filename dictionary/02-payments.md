# 02 — Payments (XgoBankPayments)

- **Contract:** `XgoBankPayments`
- **File:** `contracts/02_XgoBankPayments.sol` (188 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian bank payments on-chain. The bank records a payment between two account ids — an internal transfer, BPAY, Osko, direct debit or direct credit — enforces a per-payment limit and a daily limit, and then marks the payment completed (with an opaque settlement reference), failed, or reversed. Amounts are in **AUD cents** and payments are ledger records only; real settlement (e.g. via the RBA's RITS / NPP) happens off-chain.

## Key terms defined

- **Payment** — a record with an id, a from-account id, a to-account id, a payee-reference hash, a settlement-reference hash, an amount in AUD cents, a method, a status, and created/completed timestamps.
- **Payment method** — `InternalTransfer`, `BPay`, `Osko`, `DirectDebit`, `DirectCredit`.
- **Payment status** — `Pending`, `Completed`, `Failed`, `Reversed`.
- **Per-payment limit** — the maximum AUD cents for one payment. 0 means no limit set.
- **Daily limit** — the maximum AUD cents one account may send in a calendar day (unix days). 0 means no limit set.
- **Payee-reference hash** — a hash of the off-chain payee reference (e.g. a BPAY reference). Raw payee details are never stored.
- **Settlement-reference hash** — an opaque RBA / RITS-style settlement reference hash, recorded when a payment completes.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new payments; reads stay open. |
| `setLimits(dailyLimitCents, perPaymentLimitCents)` | Bank only. Sets the daily and per-payment limits (AUD cents); 0 disables that limit. |
| `createPayment(fromAccountId, toAccountId, payeeReferenceHash, amountCents, method)` | Bank only, when not paused. Creates a payment and returns its id. From and to accounts must differ; amount must be positive and within both limits; the amount counts toward the sender's daily volume. |
| `completePayment(paymentId, settlementReferenceHash)` | Bank only. Marks a Pending payment Completed with its settlement reference hash. |
| `failPayment(paymentId, reasonHash)` | Bank only. Marks a Pending payment Failed. |
| `reversePayment(paymentId, reasonHash)` | Bank only. Reverses a Completed payment (e.g. duplicate or mistaken payment). |
| `getPayment(paymentId)` (view) | Returns the full payment record. |
| `dailyVolumeFor(accountId, day)` (view) | Returns the AUD cents an account has sent on a given unix day. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `LimitsChanged(dailyLimitCents, perPaymentLimitCents)`
- `PaymentCreated(paymentId, fromAccountId, toAccountId, amountCents, method)`
- `PaymentCompleted(paymentId, settlementReferenceHash)`
- `PaymentFailed(paymentId, reasonHash)`
- `PaymentReversed(paymentId, by, reasonHash)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankPayments: caller is not owner"`, `"XgoBankPayments: caller is not bank"`, `"XgoBankPayments: paused"`, `"XgoBankPayments: same account"`, `"XgoBankPayments: amount must be positive"`, `"XgoBankPayments: exceeds per-payment limit"`, `"XgoBankPayments: exceeds daily limit"`, `"XgoBankPayments: payment does not exist"`, `"XgoBankPayments: payment not pending"`, `"XgoBankPayments: payment not completed"`, `"XgoBankPayments: zero address"`.

## Inputs / outputs

- **In:** account ids, payee-reference hashes, amounts in AUD cents, payment methods, settlement-reference hashes, reason hashes.
- **Out:** payment ids (starting at 1), payment records, daily volumes per account. No funds move; no personal data is stored — payees are hashes only.

## Links to other contracts

- **01 — Accounts (`XgoBankAccounts`)** holds the account ids that payments move between.
- **09 — Treasury (`XgoBankTreasury`)** records the interbank settlement side of payments that leave the bank (RITS-style settlement references).
- **06 — Compliance (`XgoBankCompliance`)** can open a case (e.g. a threshold transaction report) against a payment's account.
- **10 — Audit (`XgoBankAudit`)** has a `Payment` entry category, so payments can be recorded in the audit register.
