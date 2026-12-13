# 10 — Audit (XgoBankAudit)

- **Contract:** `XgoBankAudit`
- **File:** `contracts/10_XgoBankAudit.sol` (159 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

The immutable audit log for all banking actions — the transparency register. The auditor records append-only entries (category, an opaque reference id, a hash of the off-chain record snapshot, and a hash of an off-chain note). Entries can **never** be edited or deleted. A mistake is corrected by recording a **new** entry that supersedes the earlier one — the earlier entry stays on-chain. Anyone can verify a stored record hash with `verifyRecord`. No personal data is stored — only categories, opaque reference ids and hashes.

## Key terms defined

- **Audit entry** — a record with an id, a category, a reference id, a record hash, a note hash, a supersedes id (0 for an original entry), the recording address, and a timestamp.
- **Audit category** — `Account`, `Payment`, `Loan`, `Savings`, `Kyc`, `Compliance`, `Card`, `Escrow`, `Treasury`, `System` — one per contract in this suite, plus `System` for general entries.
- **Reference id** — an opaque id (hash) pointing at the source record, e.g. an account-id hash or payment-id hash.
- **Record hash** — `keccak256` of the off-chain record snapshot being audited.
- **Note hash** — a hash of an off-chain note. Never raw personal data.
- **Supersede** — a correction: a new entry whose `supersedesId` points at the earlier entry it corrects. The earlier entry is never edited or deleted.
- **Latest entry** — `latestEntryForReference` maps a reference id to its most recent audit entry id.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setAuditor(newAuditor)` | Owner only. Sets the auditor address. |
| `pause()` / `unpause()` | Auditor only. Halts recording of **new** entries (e.g. during an incident); existing entries are never affected. |
| `recordEntry(category, referenceId, recordHash, noteHash)` | Auditor only, when not paused. Records an audit entry and returns its id. Reference id and record hash must be non-empty. |
| `recordCorrection(supersedesId, category, referenceId, recordHash, noteHash)` | Auditor only, when not paused. Records a correction entry that supersedes an earlier entry (which must exist) and returns the new entry's id. The earlier entry stays on-chain. |
| `verifyRecord(entryId, expectedHash)` (view) | Returns true only if the entry exists and its stored record hash equals the expected hash. |
| `getEntry(entryId)` (view) | Returns the full audit entry. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `AuditorChanged(previousAuditor, newAuditor)`
- `Paused(by)` / `Unpaused(by)`
- `AuditEntryRecorded(entryId, category, referenceId, recordHash, recordedBy)`
- `AuditEntrySuperseded(entryId, supersedesId, recordedBy)` — emitted alongside `AuditEntryRecorded` when a correction is recorded.

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankAudit: caller is not owner"`, `"XgoBankAudit: caller is not auditor"`, `"XgoBankAudit: paused"`, `"XgoBankAudit: superseded entry does not exist"`, `"XgoBankAudit: empty reference id"`, `"XgoBankAudit: empty record hash"`, `"XgoBankAudit: zero address"`.

## Inputs / outputs

- **In:** audit categories, reference ids, record hashes, note hashes, superseded entry ids.
- **Out:** entry ids (starting at 1), full entries, true/false hash verification. No funds move; no personal data is stored — only categories, opaque ids and hashes.

## Links to other contracts

- **01 — Accounts (`XgoBankAccounts`)** → `Account` entries: openings, freezes, closures.
- **02 — Payments (`XgoBankPayments`)** → `Payment` entries: payments created, completed, failed, reversed.
- **03 — Loans (`XgoBankLoans`)** → `Loan` entries: applications, approvals, disbursements, defaults.
- **04 — Savings (`XgoBankSavings`)** → `Savings` entries: openings, deposits, withdrawals, interest.
- **05 — KYC (`XgoBankKYC`)** → `Kyc` entries: verifications, rejections, revocations.
- **06 — Compliance (`XgoBankCompliance`)** → `Compliance` entries: case openings, status changes, closures (that contract also keeps its own per-case audit trail).
- **07 — Cards (`XgoBankCards`)** → `Card` entries: issues, blocks, cancellations, transactions.
- **08 — Escrow (`XgoBankEscrow`)** → `Escrow` entries: creation, funding, release, refund, dispute resolution.
- **09 — Treasury (`XgoBankTreasury`)** → `Treasury` entries: reserve changes, settlements.
