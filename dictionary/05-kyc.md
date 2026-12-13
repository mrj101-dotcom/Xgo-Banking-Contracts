# 05 — KYC (XgoBankKYC)

- **Contract:** `XgoBankKYC`
- **File:** `contracts/05_XgoBankKYC.sol` (180 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian Know Your Customer (KYC) records on-chain — verification outcomes only, never the evidence. The bank submits a record holding only a hash of the customer reference and a hash of the document, verifies it with a validity period, and can reject it, mark it expired, or revoke it. **No personal data is ever stored on-chain:** no names, addresses, dates of birth, TFNs or document numbers. Australian KYC is required under the Anti-Money Laundering and Counter-Terrorism Financing Act 2006 (AML/CTF Act) and AUSTRAC rules; this contract records verification outcomes, not the evidence itself.

## Key terms defined

- **KYC record** — a record with an id, a customer-reference hash, a document hash, a document type, a verification status, the verifying address, and verified/expiry timestamps.
- **Verification status** — `NotStarted`, `Pending`, `Verified`, `Expired`, `Rejected`.
- **Document type** — `Passport`, `DriversLicence`, `MedicareCard`, `BirthCertificate`, `ProofOfAddress`, `Other`.
- **Customer-reference hash** — a hash of the off-chain customer reference. Never raw identity data.
- **Document hash** — `keccak256` of the off-chain document. The document itself is never stored.
- **Validity period** — how long a verified record stays in date, set in seconds at verification; after `expiresAt` the record must be marked expired.
- **Latest record** — `latestRecordForCustomer` maps a customer-reference hash to its most recent KYC record id.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setBank(newBank)` | Owner only. Sets the bank operator address. |
| `pause()` / `unpause()` | Bank only. Halts / resumes new KYC activity; reads stay open. |
| `submitKyc(customerRefHash, documentHash, documentType)` | Bank only, when not paused. Submits a KYC record (hashes only) in Pending status and returns its id. |
| `verifyKyc(recordId, validitySeconds)` | Bank only. Marks a Pending record Verified, with an expiry time = now + validity period. |
| `rejectKyc(recordId, reasonHash)` | Bank only. Rejects a Pending record. |
| `markExpired(recordId)` | Bank only. Marks a Verified record Expired once its validity period has passed. |
| `revokeKyc(recordId, reasonHash)` | Bank only. Revokes a Verified record (e.g. document found fraudulent); status becomes Rejected. |
| `isKycValid(customerRefHash)` (view) | Returns true only if the customer's latest record is Verified and still in date. |
| `getKycRecord(recordId)` (view) | Returns the full KYC record. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `BankChanged(previousBank, newBank)`
- `Paused(by)` / `Unpaused(by)`
- `KycSubmitted(recordId, customerRefHash, documentType)`
- `KycVerified(recordId, verifiedBy, expiresAt)`
- `KycRejected(recordId, by, reasonHash)`
- `KycExpired(recordId)`
- `KycRevoked(recordId, by, reasonHash)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankKYC: caller is not owner"`, `"XgoBankKYC: caller is not bank"`, `"XgoBankKYC: paused"`, `"XgoBankKYC: record does not exist"`, `"XgoBankKYC: record not pending"`, `"XgoBankKYC: record not verified"`, `"XgoBankKYC: validity not yet expired"`, `"XgoBankKYC: validity must be positive"`, `"XgoBankKYC: empty customer reference hash"`, `"XgoBankKYC: empty document hash"`, `"XgoBankKYC: zero address"`.

## Inputs / outputs

- **In:** customer-reference hashes, document hashes, document types, validity periods in seconds, reason hashes.
- **Out:** KYC record ids (starting at 1), verification statuses, expiry timestamps, a true/false validity check. No funds move; no personal data is stored — only hashes.

## Links to other contracts

- **06 — Compliance (`XgoBankCompliance`)** is the AML/CTF enforcement side: KYC verifies identity, compliance flags and reports suspicious activity. Both use the same customer-reference hash scheme.
- **01 — Accounts (`XgoBankAccounts`)** — in a real system an account would only be opened for a customer whose KYC is valid (`isKycValid`); this contract does not call it and the check is the bank's off-chain responsibility.
- **10 — Audit (`XgoBankAudit`)** has a `Kyc` entry category, so KYC verifications, rejections and revocations can be recorded in the audit register.
