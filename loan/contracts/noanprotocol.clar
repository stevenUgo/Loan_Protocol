;; LendingVault: Decentralized P2P Lending with Overcollateralized Loans
;; Secure lending/borrowing with automated liquidation and interest accrual

;; Error Definitions
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u4000))
(define-constant ERR_LOAN_NOT_FOUND (err u4001))
(define-constant ERR_UNAUTHORIZED_CALLER (err u4002))
(define-constant ERR_INVALID_TERMS (err u4003))
(define-constant ERR_LOAN_NOT_ACTIVE (err u4004))
(define-constant ERR_LIQUIDATION_BLOCKED (err u4005))

(define-constant COLLATERAL_RATIO_BPS u15000) ;; 150% minimum
(define-constant LIQUIDATION_RATIO_BPS u12000) ;; 120% liquidation threshold
(define-constant INTEREST_RATE_BPS u1000) ;; 10% annual rate

(define-data-var next-loan-id uint u1)
(define-data-var total-loans uint u0)
(define-data-var protocol-revenue uint u0)

(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    lender: principal,
    principal-amount: uint,
    collateral-amount: uint,
    interest-accumulated: uint,
    originated-at: uint,
    maturity-at: uint,
    status: (string-ascii 20),
    collateral-price: uint
  }
)

(define-map collateral-registry
  { loan-id: uint }
  {
    asset-id: (string-ascii 256),
    asset-type: (string-ascii 20)
  }
)

(define-map interest-accrual
  { loan-id: uint }
  {
    last-accrual-block: uint,
    accrued-interest: uint
  }
)

;; Validation Functions
(define-private (is-sufficient-collateral (collateral uint) (loan-amount uint))
  (>= (* collateral u10000) (* loan-amount COLLATERAL_RATIO_BPS))
)

(define-private (is-valid-terms (principal-amount uint) (term-blocks uint))
  (and (> principal-amount u0) (> term-blocks u0) (< term-blocks u262800))
)

(define-private (calculate-interest (amount uint) (blocks uint))
  (/ (* amount INTEREST_RATE_BPS blocks) u2102400)
)

;; Originate Loan
(define-public (originate-loan
  (borrower principal)
  (principal-amount uint)
  (collateral-amount uint)
  (term-blocks uint)
  (asset-id (string-ascii 256)))
  (let ((lid (var-get next-loan-id)))
    (asserts! (is-valid-terms principal-amount term-blocks) ERR_INVALID_TERMS)
    (asserts! (is-sufficient-collateral collateral-amount principal-amount) ERR_INSUFFICIENT_COLLATERAL)
    (map-set loans { loan-id: lid }
      {
        borrower: borrower,
        lender: tx-sender,
        principal-amount: principal-amount,
        collateral-amount: collateral-amount,
        interest-accumulated: u0,
        originated-at: stacks-block-height,
        maturity-at: (+ stacks-block-height term-blocks),
        status: "active",
        collateral-price: u0
      }
    )
    (map-set collateral-registry { loan-id: lid }
      { asset-id: asset-id, asset-type: "token" }
    )
    (map-set interest-accrual { loan-id: lid }
      { last-accrual-block: stacks-block-height, accrued-interest: u0 }
    )
    (var-set next-loan-id (+ lid u1))
    (var-set total-loans (+ (var-get total-loans) u1))
    (ok lid)
  )
)

;; Fixed repay-loan: Now handles partial repayments and proper return values
(define-public (repay-loan (loan-id uint) (repayment-amount uint))
  (let (
    (loan (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
    (blocks-elapsed (- stacks-block-height (get originated-at loan)))
    (accrued-interest (calculate-interest (get principal-amount loan) blocks-elapsed))
    (total-owed (+ (get principal-amount loan) accrued-interest))
    (current-principal (get principal-amount loan))
  )
    ;; Verify caller is borrower
    (asserts! (is-eq tx-sender (get borrower loan)) ERR_UNAUTHORIZED_CALLER)
    ;; Fixed: Check loan is active (not repaid/liquidated)
    (asserts! (is-eq (get status loan) "active") ERR_LOAN_NOT_ACTIVE)
    ;; Validate repayment amount is non-zero and not exceeding owed amount
    (asserts! (and (> repayment-amount u0) (<= repayment-amount total-owed)) ERR_INVALID_TERMS)
    
    ;; Check if full or partial repayment
    (if (is-eq repayment-amount total-owed)
      ;; Full repayment - mark as repaid
      (begin
        (map-set loans { loan-id: loan-id }
          (merge loan {
            status: "repaid",
            principal-amount: u0,
            interest-accumulated: accrued-interest
          })
        )
        (ok true)
      )
      ;; Partial repayment - reduce principal
      (begin
        (map-set loans { loan-id: loan-id }
          (merge loan {
            principal-amount: (- current-principal repayment-amount),
            interest-accumulated: accrued-interest,
            originated-at: stacks-block-height
          })
        )
        (ok true)
      )
    )
  )
)

;; Fixed liquidate-loan: Added proper return statement
(define-public (liquidate-loan (loan-id uint))
  (let ((loan (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get lender loan)) ERR_UNAUTHORIZED_CALLER)
    (asserts! (is-eq (get status loan) "active") ERR_LOAN_NOT_ACTIVE)
    (asserts! (> stacks-block-height (get maturity-at loan)) ERR_LIQUIDATION_BLOCKED)
    ;; Update loan status to liquidated
    (map-set loans { loan-id: loan-id }
      (merge loan { status: "liquidated" })
    )
    (ok true)
  )
)

;; Fixed update-interest: Now returns correct type
(define-public (update-interest (loan-id uint))
  (let (
    (loan (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
    (accrual (unwrap! (map-get? interest-accrual { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
  )
    (asserts! (is-eq (get status loan) "active") ERR_LOAN_NOT_ACTIVE)
    (let (
      (blocks-passed (- stacks-block-height (get last-accrual-block accrual)))
      (new-interest (calculate-interest (get principal-amount loan) blocks-passed))
    )
      (map-set interest-accrual { loan-id: loan-id }
        { last-accrual-block: stacks-block-height, accrued-interest: (+ (get accrued-interest accrual) new-interest) }
      )
      (ok new-interest)
    )
  )
)

;; Read-Only Functions
(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-collateral (loan-id uint))
  (map-get? collateral-registry { loan-id: loan-id })
)

(define-read-only (get-total-loans)
  (var-get total-loans)
)
