© 2026 Joel Garland / Xgo — All rights reserved. Do not copy, redistribute or use commercially without permission.

# Xgo Banking Smart Contracts Suite — Index

10 original contracts, Solidity `^0.8.20`, compile-checked clean with solc 0.8.26 (10/10 pass, 0 warnings). **Unaudited / educational / demo only — testnet first, no mainnet deployment, no real banking licence, not APRA / AUSTRAC / ASIC / RBA authorised or approved, no real funds or real customer data.**

Amounts are in **AUD cents**; interest in **basis points per annum**. BSB + account numbers are `keccak256` hashes only — never raw values, never a TFN.

## 01 — `XgoBankAccounts` — `contracts/01_XgoBankAccounts.sol` (189 lines)

Bank accounts: opening, balances, deposits, withdrawals, freeze/unfreeze.

- **Roles:** `owner`, `bank`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `openAccount(holder, bsbHash, accountNumberHash, accountType)` → accountId · `closeAccount(accountId)` · `recordDeposit(accountId, amountCents)` · `recordWithdrawal(accountId, amountCents)` · `freezeAccount(accountId, reasonHash)` · `unfreezeAccount(accountId)` · `getAccount(accountId)` (view) · `getAccountsOfHolder(holder)` (view)
- **Enums:** `AccountType` — Transaction, Savings, TermDeposit, Offset, Business · `AccountStatus` — Active, Frozen, Closed
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `AccountOpened` · `AccountClosed` · `DepositRecorded` · `WithdrawalRecorded` · `AccountFrozen` · `AccountUnfrozen`
- **Dictionary:** [`dictionary/01-accounts.md`](dictionary/01-accounts.md)

## 02 — `XgoBankPayments` — `contracts/02_XgoBankPayments.sol` (188 lines)

Payments / transfers between accounts, payment records, limits.

- **Roles:** `owner`, `bank`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `setLimits(dailyLimitCents, perPaymentLimitCents)` · `createPayment(fromAccountId, toAccountId, payeeReferenceHash, amountCents, method)` → paymentId · `completePayment(paymentId, settlementReferenceHash)` · `failPayment(paymentId, reasonHash)` · `reversePayment(paymentId, reasonHash)` · `getPayment(paymentId)` (view) · `dailyVolumeFor(accountId, day)` (view)
- **Enums:** `PaymentMethod` — InternalTransfer, BPay, Osko, DirectDebit, DirectCredit · `PaymentStatus` — Pending, Completed, Failed, Reversed
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `LimitsChanged` · `PaymentCreated` · `PaymentCompleted` · `PaymentFailed` · `PaymentReversed`
- **Dictionary:** [`dictionary/02-payments.md`](dictionary/02-payments.md)

## 03 — `XgoBankLoans` — `contracts/03_XgoBankLoans.sol` (226 lines)

Loans: application, approval, disbursement, repayments, interest, default.

- **Roles:** `owner`, `bank`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `applyForLoan(accountId, applicantHash, loanType, principalCents, interestRateBps, termMonths)` → loanId · `approveLoan(loanId)` · `rejectLoan(loanId, reasonHash)` · `disburseLoan(loanId)` · `recordRepayment(loanId, amountCents)` · `accrueInterest(loanId, daysElapsed)` · `recordMissedPayment(loanId)` · `getLoan(loanId)` (view)
- **Enums:** `LoanType` — HomeLoan, PersonalLoan, BusinessLoan, CarLoan · `LoanStatus` — Applied, Approved, Disbursed, Repaying, PaidOff, Defaulted, Rejected
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `LoanApplied` · `LoanApproved` · `LoanRejected` · `LoanDisbursed` · `RepaymentRecorded` · `InterestAccrued` · `LoanPaidOff` · `LoanDefaulted`
- **Dictionary:** [`dictionary/03-loans.md`](dictionary/03-loans.md)

## 04 — `XgoBankSavings` — `contracts/04_XgoBankSavings.sol` (187 lines)

Savings accounts, interest accrual, lock periods, withdrawals.

- **Roles:** `owner`, `bank`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `openSavingsAccount(accountId, holder, interestRateBps, lockDurationSeconds)` → savingsId · `closeSavingsAccount(savingsId)` · `recordDeposit(savingsId, amountCents)` · `recordWithdrawal(savingsId, amountCents)` · `accrueInterest(savingsId, daysElapsed)` · `lockSavings(savingsId, lockDurationSeconds)` · `unlockSavings(savingsId)` · `getSavingsAccount(savingsId)` (view)
- **Enums:** `SavingsStatus` — Active, Locked, Closed
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `SavingsAccountOpened` · `SavingsAccountClosed` · `SavingsDepositRecorded` · `SavingsWithdrawalRecorded` · `InterestAccrued` · `SavingsLocked` · `SavingsUnlocked`
- **Dictionary:** [`dictionary/04-savings.md`](dictionary/04-savings.md)

## 05 — `XgoBankKYC` — `contracts/05_XgoBankKYC.sol` (180 lines)

KYC records: hashes only, verification status, expiry.

- **Roles:** `owner`, `bank`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `submitKyc(customerRefHash, documentHash, documentType)` → recordId · `verifyKyc(recordId, validitySeconds)` · `rejectKyc(recordId, reasonHash)` · `markExpired(recordId)` · `revokeKyc(recordId, reasonHash)` · `isKycValid(customerRefHash)` (view) · `getKycRecord(recordId)` (view)
- **Enums:** `VerificationStatus` — NotStarted, Pending, Verified, Expired, Rejected · `DocumentType` — Passport, DriversLicence, MedicareCard, BirthCertificate, ProofOfAddress, Other
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `KycSubmitted` · `KycVerified` · `KycRejected` · `KycExpired` · `KycRevoked`
- **Dictionary:** [`dictionary/05-kyc.md`](dictionary/05-kyc.md)

## 06 — `XgoBankCompliance` — `contracts/06_XgoBankCompliance.sol` (185 lines)

Compliance / AML flags, sanctions screening records, audit trail.

- **Roles:** `owner`, `complianceOfficer`
- **Functions:** `transferOwnership(newOwner)` · `setComplianceOfficer(newOfficer)` · `pause()` / `unpause()` · `openCase(accountId, customerRefHash, reportReferenceHash, caseType)` → caseId · `recordReportReference(caseId, reportReferenceHash)` · `setCaseStatus(caseId, newStatus)` · `closeCase(caseId)` · `addAuditNote(caseId, noteHash)` · `getCase(caseId)` (view) · `getCaseAuditTrail(caseId)` (view)
- **Enums:** `CaseType` — AmlFlag, SanctionsScreening, ThresholdTransactionReport, SuspiciousMatterReport, FraudInvestigation · `CaseStatus` — Open, UnderReview, Cleared, Escalated, Closed
- **Events:** `OwnershipTransferred` · `ComplianceOfficerChanged` · `Paused` / `Unpaused` · `CaseOpened` · `CaseStatusChanged` · `CaseClosed` · `AuditNoteAdded` · `ReportReferenceRecorded`
- **Dictionary:** [`dictionary/06-compliance.md`](dictionary/06-compliance.md)

## 07 — `XgoBankCards` — `contracts/07_XgoBankCards.sol` (227 lines)

Card records: issue, activate, block, limits, transactions.

- **Roles:** `owner`, `bank`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `issueCard(accountId, holder, cardReferenceHash, cardType, dailyLimitCents)` → cardId · `activateCard(cardId)` · `blockCard(cardId, reasonHash)` · `unblockCard(cardId)` · `cancelCard(cardId)` · `setCardLimit(cardId, newDailyLimitCents)` · `recordTransaction(cardId, merchantHash, amountCents)` → transactionId · `getCard(cardId)` (view) · `getCardTransaction(transactionId)` (view)
- **Enums:** `CardType` — Debit, Credit, Prepaid · `CardStatus` — Issued, Active, Blocked, Cancelled
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `CardIssued` · `CardActivated` · `CardBlocked` · `CardUnblocked` · `CardCancelled` · `CardLimitChanged` · `CardTransactionRecorded` · `CardTransactionDeclined`
- **Dictionary:** [`dictionary/07-cards.md`](dictionary/07-cards.md)

## 08 — `XgoBankEscrow` — `contracts/08_XgoBankEscrow.sol` (204 lines)

Escrow: buyer/seller, release on conditions, dispute, refund.

- **Roles:** `owner`, `bank`; per-escrow `arbiter`
- **Functions:** `transferOwnership(newOwner)` · `setBank(newBank)` · `pause()` / `unpause()` · `createEscrow(buyer, seller, dealReferenceHash, amountCents, releaseDeadline, arbiter)` → escrowId · `fundEscrow(escrowId)` · `releaseEscrow(escrowId)` · `refundEscrow(escrowId)` · `disputeEscrow(escrowId, reasonHash)` · `resolveDispute(escrowId, releaseToSeller)` · `cancelEscrow(escrowId)` · `getEscrow(escrowId)` (view)
- **Enums:** `EscrowStatus` — Created, Funded, Released, Refunded, Disputed, Cancelled
- **Events:** `OwnershipTransferred` · `BankChanged` · `Paused` / `Unpaused` · `EscrowCreated` · `EscrowFunded` · `EscrowReleased` · `EscrowRefunded` · `EscrowDisputed` · `EscrowDisputeResolved` · `EscrowCancelled`
- **Dictionary:** [`dictionary/08-escrow.md`](dictionary/08-escrow.md)

## 09 — `XgoBankTreasury` — `contracts/09_XgoBankTreasury.sol` (166 lines)

Bank treasury, reserves, liquidity, interbank settlement records.

- **Roles:** `owner`, `treasurer`
- **Functions:** `transferOwnership(newOwner)` · `setTreasurer(newTreasurer)` · `pause()` / `unpause()` · `addReserves(amountCents)` · `withdrawReserves(amountCents)` · `setMinimumReserves(newMinimumCents)` · `isLiquiditySufficient()` (view) · `createSettlement(counterpartyHash, amountCents)` → settlementId · `completeSettlement(settlementId, ritsReferenceHash)` · `failSettlement(settlementId, reasonHash)` · `getSettlement(settlementId)` (view)
- **Enums:** `SettlementStatus` — Pending, Settled, Failed
- **Events:** `OwnershipTransferred` · `TreasurerChanged` · `Paused` / `Unpaused` · `ReservesAdded` · `ReservesWithdrawn` · `MinimumReservesChanged` · `SettlementCreated` · `SettlementCompleted` · `SettlementFailed`
- **Dictionary:** [`dictionary/09-treasury.md`](dictionary/09-treasury.md)

## 10 — `XgoBankAudit` — `contracts/10_XgoBankAudit.sol` (159 lines)

Immutable audit log for all banking actions, transparency register.

- **Roles:** `owner`, `auditor`
- **Functions:** `transferOwnership(newOwner)` · `setAuditor(newAuditor)` · `pause()` / `unpause()` · `recordEntry(category, referenceId, recordHash, noteHash)` → entryId · `recordCorrection(supersedesId, category, referenceId, recordHash, noteHash)` → entryId · `verifyRecord(entryId, expectedHash)` (view) · `getEntry(entryId)` (view)
- **Enums:** `AuditCategory` — Account, Payment, Loan, Savings, Kyc, Compliance, Card, Escrow, Treasury, System
- **Events:** `OwnershipTransferred` · `AuditorChanged` · `Paused` / `Unpaused` · `AuditEntryRecorded` · `AuditEntrySuperseded`
- **Dictionary:** [`dictionary/10-audit.md`](dictionary/10-audit.md)

## Totals

- **Contracts:** 10
- **Total lines:** 1,911 (contracts only)
- **Compile:** 10/10 pass, 0 warnings, solc 0.8.26 — see [`COMPILE-REPORT.md`](COMPILE-REPORT.md)
