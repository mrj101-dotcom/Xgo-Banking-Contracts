© 2026 Joel Garland / Xgo — All rights reserved. Do not copy, redistribute or use commercially without permission.

# Xgo Banking Smart Contracts Suite — Australian Banking

A suite of **10 original Solidity smart contracts** covering Australian banking use cases — accounts, payments, loans, savings, KYC, compliance / AML, cards, escrow, treasury, and an immutable audit log.

> **Status: unaudited / educational / demo only. Testnet first. No mainnet deployment.**
> No real funds are held or moved by any contract in this suite. Amounts are
> accounting records only, in **AUD cents**; actual money moves off-chain. No
> personal data is stored on-chain — only `keccak256` hashes, opaque reference
> IDs and wallet addresses. **This suite does not claim any licence,
> authorisation, or approval from APRA, AUSTRAC, ASIC or the RBA, and it is
> not a real bank.** It is not authorised or approved by any Australian
> regulator, holds no Australian Financial Services Licence (AFSL), and must
> not be used with real funds or real customer data.

## Contracts

| # | Contract | File | Purpose |
|---|----------|------|---------|
| 01 | `XgoBankAccounts` | `contracts/01_XgoBankAccounts.sol` | Bank accounts: opening, balances, deposits, withdrawals, freeze/unfreeze |
| 02 | `XgoBankPayments` | `contracts/02_XgoBankPayments.sol` | Payments / transfers between accounts, payment records, limits |
| 03 | `XgoBankLoans` | `contracts/03_XgoBankLoans.sol` | Loans: application, approval, disbursement, repayments, interest, default |
| 04 | `XgoBankSavings` | `contracts/04_XgoBankSavings.sol` | Savings accounts, interest accrual, lock periods, withdrawals |
| 05 | `XgoBankKYC` | `contracts/05_XgoBankKYC.sol` | KYC records: hashes only, verification status, expiry |
| 06 | `XgoBankCompliance` | `contracts/06_XgoBankCompliance.sol` | Compliance / AML flags, sanctions screening, AUSTRAC reporting refs, audit trail |
| 07 | `XgoBankCards` | `contracts/07_XgoBankCards.sol` | Card records: issue, activate, block, limits, transactions |
| 08 | `XgoBankEscrow` | `contracts/08_XgoBankEscrow.sol` | Escrow: buyer/seller, release on conditions, dispute, refund |
| 09 | `XgoBankTreasury` | `contracts/09_XgoBankTreasury.sol` | Bank treasury, reserves, liquidity, interbank settlement records |
| 10 | `XgoBankAudit` | `contracts/10_XgoBankAudit.sol` | Immutable audit log for all banking actions, transparency register |

See [`INDEX.md`](INDEX.md) for a per-contract function and event index, and
[`dictionary/`](dictionary/) for a plain-English entry per contract plus a
glossary.

## Australian tailoring

- **Currency:** AUD throughout. Amounts are in **AUD cents** (1 AUD = 100 cents); interest is in **basis points per annum** (1 bp = 0.01%).
- **Account types:** transaction, savings, term deposit, offset, business.
- **Regulators named in docs/comments:** APRA, AUSTRAC, RBA, ASIC, plus the Australian Financial Services Licence (AFSL) context and the Anti-Money Laundering and Counter-Terrorism Financing Act 2006 (AML/CTF Act).
- **BSB + account numbers:** stored as `keccak256` **hashes only** — never raw BSB or account numbers, and **never a TFN** on-chain.
- **AUSTRAC reporting:** threshold transaction reports (TTR) and suspicious matter reports (SMR) are referenced only by opaque hashes / reference IDs — never customer details or narrative.
- **RBA settlement:** interbank settlement references are opaque RITS-style reference hashes, never customer details.
- **Payment methods:** internal transfer, BPAY, Osko, direct debit, direct credit.

## Design principles

- **Original contracts only** — written from scratch for this suite, no copied code, no external dependencies (no OpenZeppelin imports; ownership and pausing are implemented inline in each contract).
- **Solidity `^0.8.20`**, compile-checked clean with **solc 0.8.26** (10/10 pass, 0 warnings). See [`COMPILE-REPORT.md`](COMPILE-REPORT.md).
- **NatSpec** on every contract and on every public/external function that needs explanation.
- **Events for every state change** — every mutation emits an event so all activity is publicly auditable.
- **Access control** — each contract has an owner plus a role holder (bank / compliance officer / treasurer / auditor) with explicit modifiers.
- **Pausable where sensible** — all 10 contracts expose `pause()` / `unpause()`; pausing halts new state-changing activity while leaving reads open. (`XgoBankAudit` is auditor-pausable and only halts new entries; existing entries are never affected.)
- **No real personal data on-chain** — names, addresses, dates of birth, TFNs, BSB/account numbers, card numbers, PINs, CVVs and document contents are never stored. Only `keccak256` hashes, opaque reference IDs and wallet addresses appear on-chain.
- **No real funds, no deployment** — contracts are `payable`-free; there is no `receive`/`fallback` that accepts value, and no deployment script is included.

## How each contract works (short version)

- **01 Accounts** — bank opens an account per holder with BSB/account-number hashes and an Australian account type; deposits and withdrawals are ledger records; accounts can be frozen (e.g. suspected fraud or a court order) and unfrozen, and closed only at a zero balance.
- **02 Payments** — bank creates a payment record between two account ids (internal transfer, BPAY, Osko, direct debit, direct credit) with per-payment and daily limits enforced; payments are completed with an opaque settlement reference hash, or failed / reversed.
- **03 Loans** — bank lodges a loan application (home, personal, business, car) with principal in AUD cents, rate in basis points p.a. and term in months; approval and disbursement are separate steps; repayments reduce the outstanding balance; simple interest accrues per day; three missed payments mark the loan in default.
- **04 Savings** — savings accounts linked to a bank account, with an interest rate in basis points p.a.; interest accrues per day and is credited to the balance; a lock period (e.g. term deposit style) blocks withdrawals until maturity, and locks can be set or released after maturity.
- **05 KYC** — bank submits a KYC record holding only a customer-reference hash and a document hash (passport, driver's licence, Medicare card, birth certificate, proof of address, other); records are verified with a validity period, and can be rejected, marked expired, or revoked. `isKycValid` checks the latest record.
- **06 Compliance** — compliance officer opens cases (AML flag, sanctions screening, threshold transaction report, suspicious matter report, fraud investigation) with opaque AUSTRAC report-reference hashes; cases move Open → UnderReview → Cleared / Escalated → Closed, with a permanent per-case audit-note trail of hashes.
- **07 Cards** — bank issues debit / credit / prepaid cards identified only by a card-reference hash (never the card number); cards are activated, blocked, unblocked or cancelled; daily limits are enforced — transactions over the limit are recorded as declined, not processed.
- **08 Escrow** — bank creates an escrow between a buyer and seller with an amount in AUD cents, a release deadline and a bank-appointed arbiter; the buyer funds it, the bank (or the buyer after the deadline) releases it to the seller, or the bank refunds it; either party can dispute, and the arbiter resolves the dispute to release or refund.
- **09 Treasury** — treasurer records reserves added / withdrawn and a minimum-reserves target, with `isLiquiditySufficient()`; interbank settlements are created per counterparty hash and completed with an opaque RITS-style reference hash, or failed.
- **10 Audit** — auditor records append-only entries (category, opaque reference id, record hash, note hash); entries can never be edited or deleted — corrections are new entries that supersede an earlier one, which stays on-chain; `verifyRecord` checks a stored hash.

## Compile

Requires solc **0.8.26**. The binary used for this suite is at `/tmp/solc-0.8.26`.

```bash
# compile one contract
/tmp/solc-0.8.26 --bin --optimize contracts/01_XgoBankAccounts.sol

# compile all contracts
/tmp/solc-0.8.26 --bin --optimize contracts/*.sol
```

## Disclaimer

Unaudited, educational, demo only. Test on a testnet before any real funds — and do not use real funds or real customer data with this suite at all. No mainnet deployment. No real banking licence. Not APRA / AUSTRAC / ASIC / RBA authorised or approved. No AFSL is claimed. Nothing here is financial, legal or tax advice; Australian banking law (including the AML/CTF Act and APRA prudential standards) requires licensed, regulated institutions — get proper legal advice before building anything real.

## Contribute

Want to help add to this project? See [CONTRIBUTING.md](CONTRIBUTING.md). Contributions are welcome via pull request and are licensed to Joel Garland / Xgo — see CONTRIBUTING.md for details.
