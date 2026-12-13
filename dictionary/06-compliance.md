# 06 — Compliance (XgoBankCompliance)

- **Contract:** `XgoBankCompliance`
- **File:** `contracts/06_XgoBankCompliance.sol` (185 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian compliance / AML records on-chain. A compliance officer opens a case — an AML flag, a sanctions screening, a threshold transaction report, a suspicious matter report, or a fraud investigation — moves it through review to cleared, escalated or closed, and appends a permanent audit trail of note hashes. **No personal data is stored on-chain:** AUSTRAC report references (TTR / SMR) are opaque hashes / reference IDs only, never customer details or narrative. This contract does not claim any APRA, AUSTRAC, ASIC or RBA authorisation or approval.

## Key terms defined

- **Compliance case** — a record with an id, an account id, a customer-reference hash, a report-reference hash, a case type, a status, open/close timestamps, and the officer who opened it.
- **Case type** — `AmlFlag`, `SanctionsScreening`, `ThresholdTransactionReport`, `SuspiciousMatterReport`, `FraudInvestigation`.
- **Case status** — `Open`, `UnderReview`, `Cleared`, `Escalated`, `Closed`. Closed cases cannot be reopened or changed.
- **Threshold transaction report (TTR)** — an AUSTRAC report for a cash transaction at or above the A$10,000 threshold; referenced here only by an opaque hash.
- **Suspicious matter report (SMR)** — an AUSTRAC report for a suspicious matter; referenced here only by an opaque hash.
- **Sanctions screening** — checking a customer/transaction against sanctions lists; the outcome is recorded as a case with a hash of the off-chain screening report.
- **Report-reference hash** — an opaque hash of the off-chain AUSTRAC / screening report reference. Never customer details or narrative.
- **Audit trail** — an ordered list of note hashes appended to a case, permanent once recorded.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setComplianceOfficer(newOfficer)` | Owner only. Sets the compliance officer address. |
| `pause()` / `unpause()` | Compliance officer only. Halts / resumes new compliance activity; reads stay open. |
| `openCase(accountId, customerRefHash, reportReferenceHash, caseType)` | Compliance officer only, when not paused. Opens a case and returns its id. The report reference hash may be empty (bytes32(0)) if not yet known. |
| `recordReportReference(caseId, reportReferenceHash)` | Compliance officer only. Records or updates the opaque AUSTRAC / screening report reference for an open case. |
| `setCaseStatus(caseId, newStatus)` | Compliance officer only. Moves an open case to a new status (e.g. UnderReview, Cleared, Escalated). Cannot close a case — use `closeCase`. |
| `closeCase(caseId)` | Compliance officer only. Closes a case permanently; closed cases cannot be reopened or changed. |
| `addAuditNote(caseId, noteHash)` | Compliance officer only. Appends a hash of an off-chain audit note to the case's permanent trail. |
| `getCase(caseId)` (view) | Returns the full compliance case record. |
| `getCaseAuditTrail(caseId)` (view) | Returns the ordered list of audit-note hashes for a case. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `ComplianceOfficerChanged(previousOfficer, newOfficer)`
- `Paused(by)` / `Unpaused(by)`
- `CaseOpened(caseId, accountId, caseType)`
- `CaseStatusChanged(caseId, previousStatus, newStatus, by)`
- `CaseClosed(caseId, by)`
- `AuditNoteAdded(caseId, noteHash, by)`
- `ReportReferenceRecorded(caseId, reportReferenceHash)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankCompliance: caller is not owner"`, `"XgoBankCompliance: caller is not compliance officer"`, `"XgoBankCompliance: paused"`, `"XgoBankCompliance: case does not exist"`, `"XgoBankCompliance: case closed"`, `"XgoBankCompliance: case already closed"`, `"XgoBankCompliance: use closeCase to close"`, `"XgoBankCompliance: empty customer reference hash"`, `"XgoBankCompliance: empty report reference hash"`, `"XgoBankCompliance: empty note hash"`, `"XgoBankCompliance: zero address"`.

## Inputs / outputs

- **In:** account ids, customer-reference hashes, report-reference hashes, case types, case statuses, audit-note hashes.
- **Out:** case ids (starting at 1), case records, per-case audit trails. No funds move; no personal data is stored — only hashes and opaque references.

## Links to other contracts

- **05 — KYC (`XgoBankKYC`)** is the identity-verification side of AML/CTF: KYC verifies the customer, compliance flags and reports suspicious activity. Both use the same customer-reference hash scheme.
- **01 — Accounts (`XgoBankAccounts`)** holds the `accountId` each case is tied to; a compliance case is a common reason an account is frozen there.
- **02 — Payments (`XgoBankPayments`)** — large or suspicious payments are the usual trigger for a threshold transaction report or suspicious matter report case here.
- **10 — Audit (`XgoBankAudit`)** has a `Compliance` entry category, so case openings, status changes and closures can be recorded in the audit register.
