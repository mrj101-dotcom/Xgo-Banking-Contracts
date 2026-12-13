# 09 — Treasury (XgoBankTreasury)

- **Contract:** `XgoBankTreasury`
- **File:** `contracts/09_XgoBankTreasury.sol` (166 lines)
- **Solidity:** `^0.8.20` · Original Xgo code · **UNAUDITED / EDUCATIONAL ONLY** — test on a testnet before any real funds. No deployment made.

## Purpose in plain English

Australian bank treasury on-chain. The treasurer records reserves added to and withdrawn from the treasury, sets a minimum-reserves target, and can check whether liquidity is sufficient. Interbank settlements are created per counterparty and completed with an opaque RITS-style settlement reference hash once RBA settlement is confirmed off-chain — or marked failed. All figures are ledger records in **AUD cents**; actual settlement happens off-chain via the RBA. This contract does not claim any APRA, AUSTRAC, ASIC or RBA authorisation or approval.

## Key terms defined

- **Reserves** — the total AUD cents recorded as held in the treasury (`totalReservesCents`). A ledger record only.
- **Minimum reserves** — the target minimum AUD cents (`minimumReservesCents`), e.g. an internal APRA-style buffer target.
- **Liquidity sufficient** — true when total reserves are at or above the minimum-reserves target (`isLiquiditySufficient`).
- **Settlement** — an interbank settlement record with an id, a counterparty hash, a RITS-reference hash, an amount in AUD cents, a status, and created/settled timestamps.
- **Settlement status** — `Pending`, `Settled`, `Failed`.
- **Counterparty hash** — a hash of the off-chain counterparty bank reference. Never raw details.
- **RITS-reference hash** — an opaque RBA / RITS-style settlement reference hash, recorded when a settlement completes. RITS is the Reserve Bank of Australia's real-time gross settlement system.

## Key functions

| Function | What it does |
|---|---|
| `transferOwnership(newOwner)` | Owner only. Hands ownership to a new address. |
| `setTreasurer(newTreasurer)` | Owner only. Sets the treasurer address. |
| `pause()` / `unpause()` | Treasurer only. Halts / resumes new treasury activity; reads stay open. |
| `addReserves(amountCents)` | Treasurer only, when not paused. Records reserves added to the treasury (ledger only). |
| `withdrawReserves(amountCents)` | Treasurer only, when not paused. Records reserves withdrawn; requires enough reserves. |
| `setMinimumReserves(newMinimumCents)` | Treasurer only. Sets the minimum-reserves target (AUD cents). |
| `isLiquiditySufficient()` (view) | Returns true when total reserves are at or above the minimum target. |
| `createSettlement(counterpartyHash, amountCents)` | Treasurer only, when not paused. Creates an interbank settlement record and returns its id. |
| `completeSettlement(settlementId, ritsReferenceHash)` | Treasurer only. Marks a Pending settlement Settled with its RITS-style reference hash. |
| `failSettlement(settlementId, reasonHash)` | Treasurer only. Marks a Pending settlement Failed. |
| `getSettlement(settlementId)` (view) | Returns the full settlement record. |

## Key events

- `OwnershipTransferred(previousOwner, newOwner)`
- `TreasurerChanged(previousTreasurer, newTreasurer)`
- `Paused(by)` / `Unpaused(by)`
- `ReservesAdded(amountCents, newTotalCents)`
- `ReservesWithdrawn(amountCents, newTotalCents)`
- `MinimumReservesChanged(oldMinimumCents, newMinimumCents)`
- `SettlementCreated(settlementId, amountCents)`
- `SettlementCompleted(settlementId, ritsReferenceHash)`
- `SettlementFailed(settlementId, reasonHash)`

## Key errors

This contract uses `require` text messages, not custom errors, e.g. `"XgoBankTreasury: caller is not owner"`, `"XgoBankTreasury: caller is not treasurer"`, `"XgoBankTreasury: paused"`, `"XgoBankTreasury: settlement does not exist"`, `"XgoBankTreasury: settlement not pending"`, `"XgoBankTreasury: amount must be positive"`, `"XgoBankTreasury: insufficient reserves"`, `"XgoBankTreasury: empty counterparty hash"`, `"XgoBankTreasury: zero address"`.

## Inputs / outputs

- **In:** amounts in AUD cents, minimum-reserves targets, counterparty hashes, RITS-reference hashes, reason hashes.
- **Out:** settlement ids (starting at 1), total and minimum reserves in AUD cents, a true/false liquidity check, settlement records. No funds move; no personal data is stored.

## Links to other contracts

- **02 — Payments (`XgoBankPayments`)** records individual payments; this contract records the interbank settlement side (RITS-style references) when payments leave the bank.
- **01 — Accounts (`XgoBankAccounts`)** — customer balances there are the liabilities the treasury's reserves stand behind (off-chain linkage).
- **10 — Audit (`XgoBankAudit`)** has a `Treasury` entry category, so reserve changes and settlements can be recorded in the audit register.
