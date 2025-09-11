(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_INSUFFICIENT_PREMIUM (err u201))
(define-constant ERR_CLAIM_NOT_FOUND (err u202))
(define-constant ERR_ALREADY_CLAIMED (err u203))
(define-constant ERR_CLAIM_EXPIRED (err u204))
(define-constant ERR_INSUFFICIENT_POOL (err u205))

(define-data-var insurance-pool uint u0)
(define-data-var premium-rate uint u50)
(define-data-var claim-id-nonce uint u0)

(define-map insurance-policies
  uint
  {
    wager-id: uint,
    creator-premium: uint,
    opponent-premium: uint,
    total-coverage: uint,
    expiry-height: uint,
    is-active: bool
  }
)

(define-map insurance-claims
  uint
  {
    policy-id: uint,
    claimant: principal,
    disputed-outcome: bool,
    claim-amount: uint,
    created-height: uint,
    is-processed: bool,
    is-approved: bool
  }
)

(define-private (get-next-claim-id)
  (let ((current-id (var-get claim-id-nonce)))
    (var-set claim-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (calculate-premium (wager-amount uint))
  (/ (* wager-amount (var-get premium-rate)) u1000)
)

(define-public (create-insurance-policy (wager-id uint) (wager-amount uint) (coverage-blocks uint))
  (let ((premium (calculate-premium wager-amount))
        (policy-id wager-id)
        (expiry-height (+ stacks-block-height coverage-blocks)))
    (asserts! (>= (stx-get-balance tx-sender) premium) ERR_INSUFFICIENT_PREMIUM)
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) premium))
    (map-set insurance-policies policy-id
      {
        wager-id: wager-id,
        creator-premium: premium,
        opponent-premium: u0,
        total-coverage: (* wager-amount u2),
        expiry-height: expiry-height,
        is-active: true
      }
    )
    (ok policy-id)
  )
)

(define-public (join-insurance-policy (policy-id uint))
  (let ((policy (unwrap! (map-get? insurance-policies policy-id) ERR_CLAIM_NOT_FOUND)))
    (asserts! (is-eq (get opponent-premium policy) u0) ERR_ALREADY_CLAIMED)
    (asserts! (< stacks-block-height (get expiry-height policy)) ERR_CLAIM_EXPIRED)
    (let ((premium (get creator-premium policy)))
      (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
      (var-set insurance-pool (+ (var-get insurance-pool) premium))
      (map-set insurance-policies policy-id
        (merge policy {opponent-premium: premium})
      )
      (ok true)
    )
  )
)

(define-public (file-insurance-claim (policy-id uint) (disputed-outcome bool))
  (let ((policy (unwrap! (map-get? insurance-policies policy-id) ERR_CLAIM_NOT_FOUND))
        (claim-id (get-next-claim-id))
        (coverage-per-party (/ (get total-coverage policy) u4)))
    (asserts! (get is-active policy) ERR_CLAIM_EXPIRED)
    (asserts! (< stacks-block-height (get expiry-height policy)) ERR_CLAIM_EXPIRED)
    (asserts! (>= (var-get insurance-pool) coverage-per-party) ERR_INSUFFICIENT_POOL)
    (map-set insurance-claims claim-id
      {
        policy-id: policy-id,
        claimant: tx-sender,
        disputed-outcome: disputed-outcome,
        claim-amount: coverage-per-party,
        created-height: stacks-block-height,
        is-processed: false,
        is-approved: false
      }
    )
    (ok claim-id)
  )
)

(define-read-only (get-insurance-policy (policy-id uint))
  (map-get? insurance-policies policy-id)
)

(define-read-only (get-insurance-claim (claim-id uint))
  (map-get? insurance-claims claim-id)
)

(define-read-only (get-premium-quote (wager-amount uint))
  (calculate-premium wager-amount)
)

(define-read-only (get-insurance-pool-balance)
  (var-get insurance-pool)
)
