(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_WAGER_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_ACCEPTED (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_WAGER_EXPIRED (err u104))
(define-constant ERR_NOT_PARTICIPANT (err u105))
(define-constant ERR_ALREADY_RESOLVED (err u106))
(define-constant ERR_CANNOT_ACCEPT_OWN (err u107))
(define-constant ERR_WAGER_ACTIVE (err u108))


(define-constant ERR_INVALID_FEE (err u109))
(define-constant FEE_BASIS_POINTS_MAX u500)
(define-constant FEE_BASIS_POINTS_MIN u10)

(define-data-var platform-fee-basis-points uint u25)
(define-data-var treasury-balance uint u0)

(define-data-var wager-id-nonce uint u0)

(define-map wagers
  uint
  {
    creator: principal,
    opponent: (optional principal),
    amount: uint,
    description: (string-ascii 256),
    expiry-height: uint,
    is-resolved: bool,
    winner: (optional principal),
    created-at: uint
  }
)

(define-map user-stats
  principal
  {
    total-wagers: uint,
    wins: uint,
    losses: uint,
    total-wagered: uint
  }
)

(define-private (get-next-wager-id)
  (let ((current-id (var-get wager-id-nonce)))
    (var-set wager-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (update-user-stats (user principal) (wagered uint) (won bool))
  (let ((current-stats (default-to {total-wagers: u0, wins: u0, losses: u0, total-wagered: u0} 
                                   (map-get? user-stats user))))
    (map-set user-stats user
      {
        total-wagers: (+ (get total-wagers current-stats) u1),
        wins: (if won (+ (get wins current-stats) u1) (get wins current-stats)),
        losses: (if won (get losses current-stats) (+ (get losses current-stats) u1)),
        total-wagered: (+ (get total-wagered current-stats) wagered)
      }
    )
  )
)

(define-public (create-wager (amount uint) (description (string-ascii 256)) (expiry-blocks uint))
  (let ((wager-id (get-next-wager-id))
        (expiry-height (+ stacks-block-height expiry-blocks)))
    (asserts! (> amount u0) ERR_INSUFFICIENT_FUNDS)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set wagers wager-id
      {
        creator: tx-sender,
        opponent: none,
        amount: amount,
        description: description,
        expiry-height: expiry-height,
        is-resolved: false,
        winner: none,
        created-at: stacks-block-height
      }
    )
    (ok wager-id)
  )
)

(define-public (accept-wager (wager-id uint))
  (let ((wager (unwrap! (map-get? wagers wager-id) ERR_WAGER_NOT_FOUND)))
    (asserts! (is-none (get opponent wager)) ERR_ALREADY_ACCEPTED)
    (asserts! (not (is-eq tx-sender (get creator wager))) ERR_CANNOT_ACCEPT_OWN)
    (asserts! (< stacks-block-height (get expiry-height wager)) ERR_WAGER_EXPIRED)
    (asserts! (not (get is-resolved wager)) ERR_ALREADY_RESOLVED)
    (try! (stx-transfer? (get amount wager) tx-sender (as-contract tx-sender)))
    (map-set wagers wager-id
      (merge wager {opponent: (some tx-sender)})
    )
    (ok true)
  )
)

(define-public (resolve-wager (wager-id uint) (winner-is-creator bool))
  (let ((wager (unwrap! (map-get? wagers wager-id) ERR_WAGER_NOT_FOUND)))
    (asserts! (or (is-eq tx-sender (get creator wager))
                  (is-eq tx-sender (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT)))
              ERR_NOT_PARTICIPANT)
    (asserts! (is-some (get opponent wager)) ERR_ALREADY_ACCEPTED)
    (asserts! (not (get is-resolved wager)) ERR_ALREADY_RESOLVED)
    
    (let ((winner (if winner-is-creator (get creator wager) (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT)))
          (loser (if winner-is-creator (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT) (get creator wager)))
          (payout (* (get amount wager) u2)))
      
      (try! (as-contract (stx-transfer? payout tx-sender winner)))
      (update-user-stats winner (get amount wager) true)
      (update-user-stats loser (get amount wager) false)
      
      (map-set wagers wager-id
        (merge wager {is-resolved: true, winner: (some winner)})
      )
      (ok winner)
    )
  )
)

(define-public (cancel-wager (wager-id uint))
  (let ((wager (unwrap! (map-get? wagers wager-id) ERR_WAGER_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get creator wager)) ERR_UNAUTHORIZED)
    (asserts! (is-none (get opponent wager)) ERR_WAGER_ACTIVE)
    (asserts! (not (get is-resolved wager)) ERR_ALREADY_RESOLVED)
    
    (try! (as-contract (stx-transfer? (get amount wager) tx-sender (get creator wager))))
    (map-delete wagers wager-id)
    (ok true)
  )
)

(define-public (emergency-resolve (wager-id uint) (winner-is-creator bool))
  (let ((wager (unwrap! (map-get? wagers wager-id) ERR_WAGER_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-some (get opponent wager)) ERR_ALREADY_ACCEPTED)
    (asserts! (not (get is-resolved wager)) ERR_ALREADY_RESOLVED)
    
    (let ((winner (if winner-is-creator (get creator wager) (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT)))
          (loser (if winner-is-creator (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT) (get creator wager)))
          (payout (* (get amount wager) u2)))
      
      (try! (as-contract (stx-transfer? payout tx-sender winner)))
      (update-user-stats winner (get amount wager) true)
      (update-user-stats loser (get amount wager) false)
      
      (map-set wagers wager-id
        (merge wager {is-resolved: true, winner: (some winner)})
      )
      (ok winner)
    )
  )
)

(define-read-only (get-wager (wager-id uint))
  (map-get? wagers wager-id)
)

(define-read-only (get-user-stats (user principal))
  (default-to {total-wagers: u0, wins: u0, losses: u0, total-wagered: u0} 
              (map-get? user-stats user))
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (get-wager-count)
  (var-get wager-id-nonce)
)

(define-read-only (is-wager-expired (wager-id uint))
  (match (map-get? wagers wager-id)
    wager (> stacks-block-height (get expiry-height wager))
    false
  )
)

(define-private (calculate-fee (amount uint))
  (/ (* amount (var-get platform-fee-basis-points)) u10000)
)

(define-public (resolve-wager-with-fee (wager-id uint) (winner-is-creator bool))
  (let ((wager (unwrap! (map-get? wagers wager-id) ERR_WAGER_NOT_FOUND)))
    (asserts! (or (is-eq tx-sender (get creator wager))
                  (is-eq tx-sender (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT)))
              ERR_NOT_PARTICIPANT)
    (asserts! (is-some (get opponent wager)) ERR_ALREADY_ACCEPTED)
    (asserts! (not (get is-resolved wager)) ERR_ALREADY_RESOLVED)
    
    (let ((winner (if winner-is-creator (get creator wager) (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT)))
          (loser (if winner-is-creator (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT) (get creator wager)))
          (total-payout (* (get amount wager) u2))
          (fee-amount (calculate-fee total-payout))
          (winner-payout (- total-payout fee-amount)))
      
      (var-set treasury-balance (+ (var-get treasury-balance) fee-amount))
      (try! (as-contract (stx-transfer? winner-payout tx-sender winner)))
      (update-user-stats winner (get amount wager) true)
      (update-user-stats loser (get amount wager) false)
      
      (map-set wagers wager-id
        (merge wager {is-resolved: true, winner: (some winner)})
      )
      (ok winner)
    )
  )
)

(define-public (emergency-resolve-with-fee (wager-id uint) (winner-is-creator bool))
  (let ((wager (unwrap! (map-get? wagers wager-id) ERR_WAGER_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-some (get opponent wager)) ERR_ALREADY_ACCEPTED)
    (asserts! (not (get is-resolved wager)) ERR_ALREADY_RESOLVED)
    
    (let ((winner (if winner-is-creator (get creator wager) (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT)))
          (loser (if winner-is-creator (unwrap! (get opponent wager) ERR_NOT_PARTICIPANT) (get creator wager)))
          (total-payout (* (get amount wager) u2))
          (fee-amount (calculate-fee total-payout))
          (winner-payout (- total-payout fee-amount)))
      
      (var-set treasury-balance (+ (var-get treasury-balance) fee-amount))
      (try! (as-contract (stx-transfer? winner-payout tx-sender winner)))
      (update-user-stats winner (get amount wager) true)
      (update-user-stats loser (get amount wager) false)
      
      (map-set wagers wager-id
        (merge wager {is-resolved: true, winner: (some winner)})
      )
      (ok winner)
    )
  )
)

(define-public (withdraw-treasury (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= amount (var-get treasury-balance)) ERR_INSUFFICIENT_FUNDS)
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER))
  )
)

(define-public (set-platform-fee (new-fee-basis-points uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= new-fee-basis-points FEE_BASIS_POINTS_MIN) 
                   (<= new-fee-basis-points FEE_BASIS_POINTS_MAX)) 
              ERR_INVALID_FEE)
    (ok (var-set platform-fee-basis-points new-fee-basis-points))
  )
)

(define-read-only (get-treasury-info)
  {
    treasury-balance: (var-get treasury-balance),
    fee-basis-points: (var-get platform-fee-basis-points),
    fee-percentage: (/ (var-get platform-fee-basis-points) u100)
  }
)