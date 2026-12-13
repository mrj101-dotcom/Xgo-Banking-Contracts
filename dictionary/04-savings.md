# 04 — Savings (XgoBankSavings)

- **Contract:** `XgoBankSavings`
- **File:** `contracts/04_XgoBankSavings.sol` (187 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian savings accounts on-chain. The bank opens a savings account linked to a bank account, with an interest rate in **basis points per annum**. Interest accrues per day and is credited to the balance. A lock period (term-deposit style) blocks withdrawals until maturity; an at-call savings account has no lock. Balances are ledger records in **AUD cents** — no real money moves on-chain.

## Key terms defined

- **Savings account** — a record with an id, a linked account id, a holder address, a balance in AUD cents, an interest rate in basis points p.a., a lock-until timestamp, accrued interest, and a status.
- **Savings status** — `Active`, `Locked`, `Closed`.
- **Lock period** — a term-deposit style lock: withdrawals are blocked until `lockUntil`. `lockUntil` = 0 means at-call (no lock).
- **Interest rate (basis points p.a.)** — e.g. 450 bp = 4.50% per annum.
- **Accrued interest** — the running total of interest credited to the account, tracked separately from the balance.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new savings activity; reads stay open. |
| `openSavingsAccount(accountId, holder, interestRateBps, lockDurationSeconds)` | Bank only, when not paused. Opens a savings account and returns its id. `lockDurationSeconds` = 0 opens an at-call account (Active); a positive duration opens a Locked account until maturity. |
| `closeSavingsAccount(savingsId)` | Bank only. Closes a savings account, but only when its balance is zero. |
| `recordDeposit(savingsId, amountCents)` | Bank only, when not paused. Records a deposit (ledger only) and increases the balance. |
| `recordWithdrawal(savingsId, amountCents)` | Bank only, when not paused. Records a withdrawal (ledger only); blocked while the lock period is still running and requires enough balance. |
| `accrueInterest(savingsId, daysElapsed)` | Bank only, when not paused. Accrues simple interest: balance × rate (bp) × days ÷ (365 × 10,000), credited to the balance and to the accrued-interest total. |
| `lockSavings(savingsId, lockDurationSeconds)` | Bank only. Sets or extends a lock period on an Active savings account. |
| `unlockSavings(savingsId)` | Bank only. Releases a lock once its maturity time has passed, returning the account to Active. |
| `getSavingsAccount(savingsId)` (view) | Returns the full savings account record. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `SavingsAccountOpened(savingsId, accountId, holder, interestRateBps, lockUntil)`
- `SavingsAccountClosed(savingsId, finalBalanceCents)` — final balance is always 0, since closing requires a zero balance.
- `SavingsDepositRecorded(savingsId, amountCents, newBalanceCents)`
- `SavingsWithdrawalRecorded(savingsId, amountCents, newBalanceCents)`
- `InterestAccrued(savingsId, interestCents, newBalanceCents)`
- `SavingsLocked(savingsId, lockUntil)`
- `SavingsUnlocked(savingsId)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankSavings: caller is not owner"`, `"XgoBankSavings: caller is not bank"`, `"XgoBankSavings: paused"`, `"XgoBankSavings: savings account does not exist"`, `"XgoBankSavings: savings account closed"`, `"XgoBankSavings: savings account not active"`, `"XgoBankSavings: savings account not locked"`, `"XgoBankSavings: balance must be zero to close"`, `"XgoBankSavings: already closed"`, `"XgoBankSavings: account locked until maturity"`, `"XgoBankSavings: lock period not over"`, `"XgoBankSavings: lock duration must be positive"`, `"XgoBankSavings: insufficient balance"`, `"XgoBankSavings: interest rate must be positive"`, `"XgoBankSavings: amount must be positive"`, `"XgoBankSavings: days must be positive"`, `"XgoBankSavings: zero address"`.

## Inputs / outputs

- **In:** account ids, holder addresses, interest rates in basis points p.a., lock durations in seconds, amounts in AUD cents, days elapsed.
- **Out:** savings account ids (starting at 1), balances and accrued interest in AUD cents, lock-until timestamps, statuses. No funds move; no personal data is stored — holders are addresses only.

## Links to other contracts

- **01 — Accounts (`XgoBankAccounts`)** holds the `accountId` each savings account is linked to (a `Savings` or `TermDeposit` account type there).
- **03 — Loans (`XgoBankLoans`)** uses the same simple-interest formula (balance × rate bp × days ÷ (365 × 10,000)) for loan interest.
- **10 — Audit (`XgoBankAudit`)** has a `Savings` entry category, so savings openings, deposits, withdrawals and interest can be recorded in the audit register.
