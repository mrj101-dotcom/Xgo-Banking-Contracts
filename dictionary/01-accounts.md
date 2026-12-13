# 01 — Accounts (XgoBankAccounts)

- **Contract:** `XgoBankAccounts`
- **File:** `contracts/01_XgoBankAccounts.sol` (189 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian bank accounts on-chain. The bank opens an account for a holder, records deposits and withdrawals against it, and can freeze or unfreeze it. Balances are ledger records in **AUD cents** — no real money moves on-chain. BSB and account numbers are never stored raw: only their `keccak256` hashes are recorded, and a TFN is never stored at all.

## Key terms defined

- **Account** — a record with an id, a holder address, a BSB hash, an account-number hash, an account type, a status, a balance in AUD cents, and open/close timestamps.
- **BSB hash** — `keccak256` of the 6-digit BSB number. The raw BSB is never stored.
- **Account-number hash** — `keccak256` of the account number. The raw number is never stored.
- **Account type** — `Transaction`, `Savings`, `TermDeposit`, `Offset`, `Business`.
- **Account status** — `Active`, `Frozen`, `Closed`.
- **Bank** — the operator role (set by the owner) that opens accounts and records deposits, withdrawals, freezes and unfreezes.
- **Freeze** — an account is stopped from deposits/withdrawals, e.g. for suspected fraud or a court order; the reason is stored only as a hash of the off-chain record.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new account activity; reads stay open. |
| `openAccount(holder, bsbHash, accountNumberHash, accountType)` | Bank only, when not paused. Opens an account and returns its id. Holder must be a non-zero address; both hashes must be non-empty. |
| `closeAccount(accountId)` | Bank only. Closes an account, but only when its balance is zero. |
| `recordDeposit(accountId, amountCents)` | Bank only, when not paused. Records a deposit (ledger only) and increases the balance. Account must be Active. |
| `recordWithdrawal(accountId, amountCents)` | Bank only, when not paused. Records a withdrawal (ledger only); requires enough balance. Account must be Active. |
| `freezeAccount(accountId, reasonHash)` | Bank only. Freezes an Active account. |
| `unfreezeAccount(accountId)` | Bank only. Unfreezes a Frozen account back to Active. |
| `getAccount(accountId)` (view) | Returns the full account record. |
| `getAccountsOfHolder(holder)` (view) | Returns the list of account ids held by an address. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `AccountOpened(accountId, holder, accountType, bsbHash, accountNumberHash)`
- `AccountClosed(accountId, holder, finalBalanceCents)` — final balance is always 0, since closing requires a zero balance.
- `DepositRecorded(accountId, holder, amountCents, newBalanceCents)`
- `WithdrawalRecorded(accountId, holder, amountCents, newBalanceCents)`
- `AccountFrozen(accountId, by, reasonHash)`
- `AccountUnfrozen(accountId, by)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankAccounts: caller is not owner"`, `"XgoBankAccounts: caller is not bank"`, `"XgoBankAccounts: paused"`, `"XgoBankAccounts: account does not exist"`, `"XgoBankAccounts: account not active"`, `"XgoBankAccounts: account not frozen"`, `"XgoBankAccounts: account already closed"`, `"XgoBankAccounts: balance must be zero to close"`, `"XgoBankAccounts: insufficient balance"`, `"XgoBankAccounts: amount must be positive"`, `"XgoBankAccounts: empty BSB hash"`, `"XgoBankAccounts: empty account number hash"`, `"XgoBankAccounts: zero address"`.

## Inputs / outputs

- **In:** holder addresses, BSB and account-number hashes, account types, amounts in AUD cents, reason hashes.
- **Out:** account ids (starting at 1), balances in AUD cents, account lists per holder. No funds move; no personal data is stored — holders are addresses only and BSB/account numbers are hashes.

## Links to other contracts

- **02 — Payments (`XgoBankPayments`)** moves money between the account ids created here.
- **03 — Loans (`XgoBankLoans`)** references an `accountId` from this contract as the borrowing customer's account; an offset account here is linked to a loan there.
- **04 — Savings (`XgoBankSavings`)** links each savings account to an `accountId` from this contract.
- **07 — Cards (`XgoBankCards`)** issues cards against an `accountId` from this contract.
- **06 — Compliance (`XgoBankCompliance`)** can open a case against an `accountId` from this contract.
- **10 — Audit (`XgoBankAudit`)** has an `Account` entry category, so account openings, freezes and closures can be recorded in the audit register.
