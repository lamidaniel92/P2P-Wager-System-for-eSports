(define-constant ERR_INVALID_AMOUNT (err u300))
(define-constant ERR_USER_NOT_FOUND (err u301))
(define-constant ERR_UNAUTHORIZED (err u302))

(define-constant TIER_BRONZE u0)
(define-constant TIER_SILVER u1)
(define-constant TIER_GOLD u2)
(define-constant TIER_PLATINUM u3)

(define-constant BADGE_FIRST_WIN u0)
(define-constant BADGE_WIN_STREAK_5 u1)
(define-constant BADGE_HIGH_ROLLER u2)
(define-constant BADGE_VETERAN u3)

(define-map reputation-scores
  principal
  {
    trust-score: uint,
    win-rate: uint,
    total-matches: uint,
    current-streak: uint,
    highest-streak: uint,
    tier: uint,
    last-active: uint,
    total-volume: uint
  }
)

(define-map user-badges
  {user: principal, badge-id: uint}
  {earned-at: uint, is-active: bool}
)

(define-private (calculate-trust-score (win-rate uint) (total-matches uint) (streak uint))
  (let ((base-score (/ (* win-rate u50) u100))
        (match-bonus (if (> total-matches u10) u20 (/ (* total-matches u20) u10)))
        (streak-bonus (if (> streak u5) u30 (/ (* streak u30) u5))))
    (+ base-score (+ match-bonus streak-bonus))
  )
)

(define-private (get-tier (total-volume uint))
  (if (>= total-volume u10000000)
    TIER_PLATINUM
    (if (>= total-volume u5000000)
      TIER_GOLD
      (if (>= total-volume u1000000)
        TIER_SILVER
        TIER_BRONZE
      )
    )
  )
)

(define-public (update-reputation (user principal) (won bool) (wager-amount uint))
  (let ((current-rep (default-to {trust-score: u50, win-rate: u0, total-matches: u0, current-streak: u0, highest-streak: u0, tier: TIER_BRONZE, last-active: u0, total-volume: u0} (map-get? reputation-scores user))))
    (let ((new-total (+ (get total-matches current-rep) u1))
          (new-wins (if won (+ (* (get win-rate current-rep) (get total-matches current-rep)) u100) (* (get win-rate current-rep) (get total-matches current-rep))))
          (new-streak (if won (+ (get current-streak current-rep) u1) u0))
          (new-volume (+ (get total-volume current-rep) wager-amount)))
      (let ((new-win-rate (/ new-wins new-total))
            (new-highest (if (> new-streak (get highest-streak current-rep)) new-streak (get highest-streak current-rep)))
            (new-tier (get-tier new-volume))
            (new-trust (calculate-trust-score (/ new-wins new-total) new-total new-streak)))
        (map-set reputation-scores user
          {trust-score: new-trust, win-rate: new-win-rate, total-matches: new-total, current-streak: new-streak, highest-streak: new-highest, tier: new-tier, last-active: stacks-block-height, total-volume: new-volume}
        )
        (if (and won (is-eq (get total-matches current-rep) u0))
          (map-set user-badges {user: user, badge-id: BADGE_FIRST_WIN} {earned-at: stacks-block-height, is-active: true})
          true
        )
        (if (is-eq new-streak u5)
          (map-set user-badges {user: user, badge-id: BADGE_WIN_STREAK_5} {earned-at: stacks-block-height, is-active: true})
          true
        )
        (ok true)
      )
    )
  )
)

(define-read-only (get-reputation (user principal))
  (default-to {trust-score: u50, win-rate: u0, total-matches: u0, current-streak: u0, highest-streak: u0, tier: TIER_BRONZE, last-active: u0, total-volume: u0} (map-get? reputation-scores user))
)

(define-read-only (get-badge (user principal) (badge-id uint))
  (map-get? user-badges {user: user, badge-id: badge-id})
)

(define-read-only (get-trust-level (user principal))
  (let ((rep (get-reputation user)))
    (get trust-score rep)
  )
)
