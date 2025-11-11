# LendingVault

**Decentralized P2P Lending with Overcollateralized Loans**

LendingVault is a **Clarity-based decentralized lending protocol** that enables **peer-to-peer loans** secured by overcollateralized assets. It allows lenders to offer loans directly to borrowers with automated **interest accrual**, **loan maturity tracking**, and **liquidation mechanisms** — ensuring fair, transparent, and secure lending without intermediaries.

---

## Overview

LendingVault provides an on-chain infrastructure for secure lending and borrowing. Borrowers deposit collateral exceeding the value of the loan, and lenders earn interest over time. If borrowers fail to repay before maturity, lenders can liquidate the collateral to recover funds.

The protocol enforces **collateral ratios**, **interest computation**, and **liquidation rules** entirely on-chain, removing the need for trust between parties.

---

## Core Features

### 1. Overcollateralized Lending

* Borrowers must provide at least **150% collateral** relative to the loan amount.
* Ensures that lenders remain protected even if collateral value drops.

### 2. Automated Interest Accrual

* Interest is calculated automatically based on the number of blocks elapsed.
* Annual rate: **10% (1,000 basis points)**, prorated per block.

### 3. Loan Lifecycle Management

* Loans can transition through several states:

  * `active` → loan originated and ongoing
  * `repaid` → borrower successfully repaid
  * `liquidated` → lender seized collateral after maturity
  * `defaulted` → (future extension) for failed repayments beyond grace period

### 4. Collateral and Liquidation

* Each loan includes a registered collateral asset.
* If the loan becomes undercollateralized or reaches maturity without repayment, the lender can liquidate the collateral.

### 5. Transparent On-Chain Accounting

* Every loan, collateral, and interest update is permanently stored on the blockchain.
* Protocol revenue and loan statistics are viewable via read-only functions.

---

## Data Structures

### Loan Record

| Field                  | Type              | Description                                             |
| ---------------------- | ----------------- | ------------------------------------------------------- |
| `borrower`             | `principal`       | Borrower’s address                                      |
| `lender`               | `principal`       | Lender’s address                                        |
| `principal-amount`     | `uint`            | Amount lent                                             |
| `collateral-amount`    | `uint`            | Collateral posted by borrower                           |
| `interest-accumulated` | `uint`            | Total interest accrued                                  |
| `originated-at`        | `uint`            | Block height when loan started                          |
| `maturity-at`          | `uint`            | Block height when loan matures                          |
| `status`               | `string-ascii 20` | Loan state (`active`, `repaid`, `liquidated`, etc.)     |
| `collateral-price`     | `uint`            | Placeholder for asset valuation (future oracle support) |

### Collateral Registry

| Field        | Type               | Description                           |
| ------------ | ------------------ | ------------------------------------- |
| `asset-id`   | `string-ascii 256` | Collateral asset identifier           |
| `asset-type` | `string-ascii 20`  | Type of collateral (`token` or `nft`) |

### Interest Accrual

| Field                | Type   | Description                           |
| -------------------- | ------ | ------------------------------------- |
| `last-accrual-block` | `uint` | Last block interest was updated       |
| `accrued-interest`   | `uint` | Cumulative interest since origination |

---

## Contract Constants

| Constant                      | Description                             |
| ----------------------------- | --------------------------------------- |
| `COLLATERAL_RATIO_BPS`        | 150% minimum collateralization          |
| `LIQUIDATION_RATIO_BPS`       | 120% threshold for liquidation          |
| `INTEREST_RATE_BPS`           | 10% annual interest rate                |
| `ERR_INSUFFICIENT_COLLATERAL` | Borrower provided too little collateral |
| `ERR_LOAN_NOT_FOUND`          | Loan not found                          |
| `ERR_UNAUTHORIZED_CALLER`     | Unauthorized attempt to modify loan     |
| `ERR_INVALID_TERMS`           | Invalid principal amount or term        |
| `ERR_LIQUIDATION_BLOCKED`     | Loan not yet eligible for liquidation   |

---

## Public Functions

### `originate-loan(borrower, principal-amount, collateral-amount, term-blocks, asset-id)`

Creates a new overcollateralized loan.

* Called by the lender.
* Validates loan terms and collateral ratio (≥150%).
* Registers collateral and initializes interest tracking.
* Returns the new `loan-id`.

### `repay-loan(loan-id, repayment-amount)`

Repays the full loan principal plus interest.

* Callable only by the borrower.
* Verifies loan is active.
* Marks loan as `repaid` upon full payment.

### `liquidate-loan(loan-id)`

Triggers liquidation of collateral after maturity if unpaid.

* Callable only by the lender.
* Requires loan to be past maturity.
* Updates status to `liquidated`.

### `update-interest(loan-id)`

Manually accrues interest for an active loan.

* Calculates additional interest since last update.
* Updates the `accrued-interest` record and timestamp.

---

## Read-Only Functions

| Function                  | Description                              |
| ------------------------- | ---------------------------------------- |
| `get-loan(loan-id)`       | Retrieves complete loan details          |
| `get-collateral(loan-id)` | Returns collateral information           |
| `get-total-loans()`       | Returns total number of loans originated |

---

## Loan Lifecycle

1. **Originate Loan** → Lender creates and funds a loan with borrower and collateral terms.
2. **Loan Active** → Interest begins accruing per block.
3. **Repayment or Liquidation**:

   * Borrower repays full principal + interest → Status: `repaid`
   * Borrower fails to repay before maturity → Lender calls `liquidate-loan()` → Status: `liquidated`

---

## Interest Formula

Interest is calculated as:

```
interest = (principal × INTEREST_RATE_BPS × blocks_passed) / 2,102,400
```

Where 2,102,400 represents approximately one year of Stacks blocks (~10-minute block time).

---

## Security and Design Notes

* All collateral, loan, and repayment data are stored immutably on-chain.
* Overcollateralization ensures lender protection against defaults.
* Liquidation process prevents prolonged unpaid loans.
* No centralized intermediaries or off-chain trust required.

---

## Future Enhancements

* Integration with **price oracles** for dynamic collateral valuation.
* Support for **NFT-backed loans** with SIP-009 compatibility.
* Implementation of **partial repayments** and **variable interest rates**.
* Automated liquidation auctions and reward mechanisms.

---

### License

This smart contract is distributed under the **MIT License**.
You may use, modify, and distribute it with attribution.
