# 03 — Loans (XgoBankLoans)

- **Contract:** `XgoBankLoans`
- **File:** `contracts/03_XgoBankLoans.sol` (226 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian bank loans on-chain. The bank lodges a loan application, approves or rejects it, disburses it as a separate step, records repayments against the outstanding balance, accrues simple interest, and marks the loan in default after three missed payments. Amounts are in **AUD cents**, interest is in **basis points per annum**, and everything is a ledger record — actual money moves off-chain. Applicant details are never stored: only a hash of the off-chain application, never a TFN or raw personal data.

## Key terms defined

- **Loan** — a record with an id, an account id, an applicant hash, a loan type, a status, principal and outstanding amounts in AUD cents, an interest rate in basis points p.a., a term in months, totals repaid, timestamps, and a missed-payment count.
- **Loan type** — `HomeLoan`, `PersonalLoan`, `BusinessLoan`, `CarLoan`.
- **Loan status** — `Applied`, `Approved`, `Disbursed`, `Repaying`, `PaidOff`, `Defaulted`, `Rejected`.
- **Principal** — the amount borrowed, in AUD cents.
- **Outstanding** — principal plus accrued interest still owed, in AUD cents.
- **Interest rate (basis points p.a.)** — e.g. 650 bp = 6.50% per annum.
- **Default** — reached automatically when three scheduled repayments have been missed (`recordMissedPayment` three times).
- **Applicant hash** — a hash of the off-chain application record. Never a TFN or raw personal details.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new loan activity; reads stay open. |
| `applyForLoan(accountId, applicantHash, loanType, principalCents, interestRateBps, termMonths)` | Bank only, when not paused. Lodges an application and returns its id. Principal, rate and term must all be positive. |
| `approveLoan(loanId)` | Bank only. Approves an Applied loan. Disbursement is a separate step. |
| `rejectLoan(loanId, reasonHash)` | Bank only. Rejects an Applied loan. |
| `disburseLoan(loanId)` | Bank only, when not paused. Disburses an Approved loan (record only; funds move off-chain). |
| `recordRepayment(loanId, amountCents)` | Bank only, when not paused. Records a repayment; reduces the outstanding balance. A repayment that clears the balance marks the loan PaidOff; otherwise it becomes Repaying. Cannot exceed the outstanding balance. |
| `accrueInterest(loanId, daysElapsed)` | Bank only, when not paused. Accrues simple interest: outstanding × rate (bp) × days ÷ (365 × 10,000), added to the outstanding balance. |
| `recordMissedPayment(loanId)` | Bank only. Records a missed scheduled repayment. Three missed payments mark the loan Defaulted. |
| `getLoan(loanId)` (view) | Returns the full loan record. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `LoanApplied(loanId, accountId, loanType, principalCents, interestRateBps, termMonths)`
- `LoanApproved(loanId, by)`
- `LoanRejected(loanId, by, reasonHash)`
- `LoanDisbursed(loanId, principalCents)`
- `RepaymentRecorded(loanId, amountCents, outstandingCents)`
- `InterestAccrued(loanId, interestCents, outstandingCents)`
- `LoanPaidOff(loanId)`
- `LoanDefaulted(loanId, missedPayments)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankLoans: caller is not owner"`, `"XgoBankLoans: caller is not bank"`, `"XgoBankLoans: paused"`, `"XgoBankLoans: loan does not exist"`, `"XgoBankLoans: loan not applied"`, `"XgoBankLoans: loan not approved"`, `"XgoBankLoans: loan not in repayment"`, `"XgoBankLoans: principal must be positive"`, `"XgoBankLoans: interest rate must be positive"`, `"XgoBankLoans: term must be positive"`, `"XgoBankLoans: repayment exceeds outstanding"`, `"XgoBankLoans: days must be positive"`, `"XgoBankLoans: amount must be positive"`, `"XgoBankLoans: empty applicant hash"`, `"XgoBankLoans: zero address"`.

## Inputs / outputs

- **In:** account ids, applicant hashes, loan types, principal in AUD cents, interest rates in basis points p.a., terms in months, repayment amounts, days elapsed.
- **Out:** loan ids (starting at 1), outstanding balances, repayment totals, missed-payment counts, statuses. No funds move; no personal data is stored.

## Links to other contracts

- **01 — Accounts (`XgoBankAccounts`)** holds the `accountId` each loan is tied to; an offset account there is linked to a loan here.
- **02 — Payments (`XgoBankPayments`)** is how repayments would be recorded as payments between accounts (off-chain linkage; this contract records the loan-side ledger).
- **06 — Compliance (`XgoBankCompliance`)** can open a case against a loan's account.
- **10 — Audit (`XgoBankAudit`)** has a `Loan` entry category, so loan applications, approvals, disbursements and defaults can be recorded in the audit register.
