;; title: reward-core
;; version: 1.0.0
;; summary: Crowdsourced research reward protocol for scientific questions and bounties
;; description: This contract manages research challenges, escrows rewards, handles submissions,
;;              verifies research, and distributes prizes to contributors.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CHALLENGE-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-FUNDS (err u102))
(define-constant ERR-CHALLENGE-CLOSED (err u103))
(define-constant ERR-CHALLENGE-ACTIVE (err u104))
(define-constant ERR-SUBMISSION-NOT-FOUND (err u105))
(define-constant ERR-ALREADY-VERIFIED (err u106))
(define-constant ERR-DEADLINE-PASSED (err u107))
(define-constant ERR-INVALID-DEADLINE (err u108))
(define-constant ERR-ZERO-REWARD (err u109))
(define-constant ERR-ALREADY-SUBMITTED (err u110))

(define-constant MIN-REWARD-AMOUNT u1000000) ;; 1 STX minimum
(define-constant MAX-TITLE-LENGTH u256)
(define-constant MAX-CONTENT-LENGTH u256)

;; Data Variables
(define-data-var challenge-nonce uint u0)
(define-data-var submission-nonce uint u0)

;; Data Maps

;; Challenge storage: tracks all research challenges
(define-map challenges
  { challenge-id: uint }
  {
    creator: principal,
    title: (string-utf8 256),
    content-hash: (string-utf8 256),
    reward: uint,
    deadline: uint,
    is-active: bool,
    total-submissions: uint,
    verified-submission: (optional uint),
    created-at: uint
  }
)

;; Submission storage: tracks all research submissions
(define-map submissions
  { submission-id: uint }
  {
    challenge-id: uint,
    researcher: principal,
    content-hash: (string-utf8 256),
    submitted-at: uint,
    is-verified: bool,
    reward-claimed: bool
  }
)

;; Track user submissions per challenge to prevent duplicates
(define-map user-challenge-submissions
  { user: principal, challenge-id: uint }
  { submission-id: uint }
)

;; Challenge escrow: holds rewards until distribution
(define-map challenge-escrow
  { challenge-id: uint }
  { amount: uint }
)

;; Public Functions

;; Create a new research challenge with reward escrow
(define-public (create-challenge (title (string-utf8 256)) (content-hash (string-utf8 256)) (reward uint) (deadline uint))
  (let
    (
      (challenge-id (var-get challenge-nonce))
    )
    ;; Validations
    (asserts! (> reward u0) ERR-ZERO-REWARD)
    (asserts! (>= reward MIN-REWARD-AMOUNT) ERR-INSUFFICIENT-FUNDS)
    (asserts! (> deadline stacks-block-height) ERR-INVALID-DEADLINE)
    
    ;; Transfer reward to contract escrow
    (try! (stx-transfer? reward tx-sender (as-contract tx-sender)))
    
    ;; Store challenge data
    (map-set challenges
      { challenge-id: challenge-id }
      {
        creator: tx-sender,
        title: title,
        content-hash: content-hash,
        reward: reward,
        deadline: deadline,
        is-active: true,
        total-submissions: u0,
        verified-submission: none,
        created-at: stacks-block-height
      }
    )
    
    ;; Store escrow amount
    (map-set challenge-escrow
      { challenge-id: challenge-id }
      { amount: reward }
    )
    
    ;; Increment nonce
    (var-set challenge-nonce (+ challenge-id u1))
    
    (ok challenge-id)
  )
)

;; Submit research for a challenge
(define-public (submit-research (challenge-id uint) (content-hash (string-utf8 256)))
  (let
    (
      (challenge (unwrap! (map-get? challenges { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
      (submission-id (var-get submission-nonce))
    )
    ;; Validations
    (asserts! (get is-active challenge) ERR-CHALLENGE-CLOSED)
    (asserts! (<= stacks-block-height (get deadline challenge)) ERR-DEADLINE-PASSED)
    (asserts! (is-none (map-get? user-challenge-submissions { user: tx-sender, challenge-id: challenge-id })) 
              ERR-ALREADY-SUBMITTED)
    
    ;; Store submission
    (map-set submissions
      { submission-id: submission-id }
      {
        challenge-id: challenge-id,
        researcher: tx-sender,
        content-hash: content-hash,
        submitted-at: stacks-block-height,
        is-verified: false,
        reward-claimed: false
      }
    )
    
    ;; Track user submission
    (map-set user-challenge-submissions
      { user: tx-sender, challenge-id: challenge-id }
      { submission-id: submission-id }
    )
    
    ;; Update challenge submission count
    (map-set challenges
      { challenge-id: challenge-id }
      (merge challenge { total-submissions: (+ (get total-submissions challenge) u1) })
    )
    
    ;; Increment submission nonce
    (var-set submission-nonce (+ submission-id u1))
    
    (ok submission-id)
  )
)

;; Verify submission and distribute reward
(define-public (verify-submission (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? submissions { submission-id: submission-id }) ERR-SUBMISSION-NOT-FOUND))
      (challenge-id (get challenge-id submission))
      (challenge (unwrap! (map-get? challenges { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
      (escrow (unwrap! (map-get? challenge-escrow { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
      (researcher (get researcher submission))
      (reward (get amount escrow))
    )
    ;; Validations
    (asserts! (is-eq tx-sender (get creator challenge)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active challenge) ERR-CHALLENGE-CLOSED)
    (asserts! (not (get is-verified submission)) ERR-ALREADY-VERIFIED)
    
    ;; Update submission as verified
    (map-set submissions
      { submission-id: submission-id }
      (merge submission { is-verified: true, reward-claimed: true })
    )
    
    ;; Close challenge and mark verified submission
    (map-set challenges
      { challenge-id: challenge-id }
      (merge challenge { is-active: false, verified-submission: (some submission-id) })
    )
    
    ;; Transfer reward from escrow to researcher
    (try! (as-contract (stx-transfer? reward tx-sender researcher)))
    
    ;; Clear escrow
    (map-delete challenge-escrow { challenge-id: challenge-id })
    
    (ok true)
  )
)

;; Cancel challenge and refund (only if no submissions)
(define-public (cancel-challenge (challenge-id uint))
  (let
    (
      (challenge (unwrap! (map-get? challenges { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
      (escrow (unwrap! (map-get? challenge-escrow { challenge-id: challenge-id }) ERR-CHALLENGE-NOT-FOUND))
      (refund-amount (get amount escrow))
    )
    ;; Validations
    (asserts! (is-eq tx-sender (get creator challenge)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active challenge) ERR-CHALLENGE-CLOSED)
    (asserts! (is-eq (get total-submissions challenge) u0) ERR-CHALLENGE-ACTIVE)
    
    ;; Mark challenge as inactive
    (map-set challenges
      { challenge-id: challenge-id }
      (merge challenge { is-active: false })
    )
    
    ;; Refund creator
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get creator challenge))))
    
    ;; Clear escrow
    (map-delete challenge-escrow { challenge-id: challenge-id })
    
    (ok refund-amount)
  )
)

;; Read-only Functions

;; Get challenge details
(define-read-only (get-challenge (challenge-id uint))
  (map-get? challenges { challenge-id: challenge-id })
)

;; Get submission details
(define-read-only (get-submission (submission-id uint))
  (map-get? submissions { submission-id: submission-id })
)

;; Get escrow amount for a challenge
(define-read-only (get-challenge-escrow (challenge-id uint))
  (map-get? challenge-escrow { challenge-id: challenge-id })
)

;; Get user submission for a specific challenge
(define-read-only (get-user-submission (user principal) (challenge-id uint))
  (map-get? user-challenge-submissions { user: user, challenge-id: challenge-id })
)

;; Get current challenge nonce (total challenges created)
(define-read-only (get-challenge-count)
  (ok (var-get challenge-nonce))
)

;; Get current submission nonce (total submissions)
(define-read-only (get-submission-count)
  (ok (var-get submission-nonce))
)

;; Check if challenge is active and accepting submissions
(define-read-only (is-challenge-active (challenge-id uint))
  (match (map-get? challenges { challenge-id: challenge-id })
    challenge (ok (and (get is-active challenge) (<= stacks-block-height (get deadline challenge))))
    (err ERR-CHALLENGE-NOT-FOUND)
  )
)

