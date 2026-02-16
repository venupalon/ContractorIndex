;; title: ContractorIndex
;; version: 1.0.0
;; summary: Independent contractor reputation contract tracking delivery reliability, quality ratings, and client satisfaction
;; description: This contract manages contractor profiles, client reviews, escrow-based attestations, and dispute resolution

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-RATING (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-ALREADY-ATTESTED (err u105))
(define-constant ERR-ESCROW-NOT-FOUND (err u106))
(define-constant ERR-DISPUTE-ALREADY-EXISTS (err u107))
(define-constant ERR-INVALID-STATUS (err u108))
(define-constant ERR-DISPUTE-NOT-FOUND (err u109))
(define-constant ERR-CANNOT-DISPUTE (err u110))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u5)
(define-constant DISPUTE-FEE u1000000) ;; 1 STX in micro-STX

;; Data variables
(define-data-var next-job-id uint u0)
(define-data-var next-dispute-id uint u0)

;; Data maps

;; Contractor profiles
(define-map contractors
  principal
  {
    total-jobs: uint,
    completed-jobs: uint,
    total-rating-points: uint,
    registration-block: uint,
    is-active: bool
  }
)

;; Job/Escrow records
(define-map jobs
  uint
  {
    contractor: principal,
    client: principal,
    amount: uint,
    description: (string-ascii 256),
    created-at: uint,
    completed-at: (optional uint),
    status: (string-ascii 20), ;; "pending", "completed", "disputed", "resolved"
    delivery-rating: (optional uint),
    quality-rating: (optional uint),
    satisfaction-rating: (optional uint),
    attested: bool
  }
)

;; Client attestations for each job
(define-map attestations
  uint ;; job-id
  {
    client: principal,
    delivery-score: uint,
    quality-score: uint,
    satisfaction-score: uint,
    comments: (string-ascii 500),
    attested-at: uint
  }
)

;; Disputes
(define-map disputes
  uint
  {
    job-id: uint,
    raised-by: principal,
    reason: (string-ascii 500),
    status: (string-ascii 20), ;; "open", "resolved-client", "resolved-contractor", "resolved-split"
    created-at: uint,
    resolved-at: (optional uint),
    resolution-notes: (optional (string-ascii 500))
  }
)

;; Job to dispute mapping
(define-map job-disputes
  uint ;; job-id
  uint ;; dispute-id
)

;; Read-only functions

;; Get contractor profile
(define-read-only (get-contractor (contractor principal))
  (map-get? contractors contractor)
)

;; Get job details
(define-read-only (get-job (job-id uint))
  (map-get? jobs job-id)
)

;; Get attestation for a job
(define-read-only (get-attestation (job-id uint))
  (map-get? attestations job-id)
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

;; Calculate average rating for a contractor
(define-read-only (get-contractor-average-rating (contractor principal))
  (let
    (
      (profile (unwrap! (map-get? contractors contractor) (err u0)))
    )
    (if (> (get completed-jobs profile) u0)
      (ok (/ (get total-rating-points profile) (get completed-jobs profile)))
      (ok u0)
    )
  )
)

;; Get contractor reputation score (0-100)
(define-read-only (get-contractor-reputation-score (contractor principal))
  (let
    (
      (profile (unwrap! (map-get? contractors contractor) (err u0)))
      (completion-rate (if (> (get total-jobs profile) u0)
                         (/ (* (get completed-jobs profile) u100) (get total-jobs profile))
                         u0))
      (avg-rating-result (unwrap! (get-contractor-average-rating contractor) (err u0)))
      (rating-score (/ (* avg-rating-result u100) MAX-RATING))
    )
    (ok (/ (+ completion-rate rating-score) u2))
  )
)

;; Public functions

;; Register as a contractor
(define-public (register-contractor)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? contractors caller)) ERR-ALREADY-EXISTS)
    (ok (map-set contractors caller {
      total-jobs: u0,
      completed-jobs: u0,
      total-rating-points: u0,
      registration-block: burn-block-height,
      is-active: true
    }))
  )
)

;; Create a new job with escrow
(define-public (create-job (contractor principal) (amount uint) (description (string-ascii 256)))
  (let
    (
      (job-id (var-get next-job-id))
      (caller tx-sender)
    )
    ;; Ensure contractor is registered
    (asserts! (is-some (map-get? contractors contractor)) ERR-NOT-FOUND)

    ;; Transfer funds to contract as escrow
    (try! (stx-transfer? amount caller (as-contract tx-sender)))

    ;; Create job record
    (map-set jobs job-id {
      contractor: contractor,
      client: caller,
      amount: amount,
      description: description,
      created-at: burn-block-height,
      completed-at: none,
      status: "pending",
      delivery-rating: none,
      quality-rating: none,
      satisfaction-rating: none,
      attested: false
    })

    ;; Increment contractor's total jobs
    (match (map-get? contractors contractor)
      profile (map-set contractors contractor (merge profile {
        total-jobs: (+ (get total-jobs profile) u1)
      }))
      false
    )

    ;; Increment job counter
    (var-set next-job-id (+ job-id u1))
    (ok job-id)
  )
)

;; Attest to job completion with ratings (client only)
(define-public (attest-job (job-id uint) (delivery-score uint) (quality-score uint) (satisfaction-score uint) (comments (string-ascii 500)))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Validate caller is the client
    (asserts! (is-eq caller (get client job)) ERR-NOT-AUTHORIZED)

    ;; Ensure not already attested
    (asserts! (is-eq (get attested job) false) ERR-ALREADY-ATTESTED)

    ;; Validate ratings
    (asserts! (and (>= delivery-score MIN-RATING) (<= delivery-score MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (and (>= quality-score MIN-RATING) (<= quality-score MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (and (>= satisfaction-score MIN-RATING) (<= satisfaction-score MAX-RATING)) ERR-INVALID-RATING)

    ;; Calculate average rating
    (let
      (
        (avg-rating (/ (+ delivery-score (+ quality-score satisfaction-score)) u3))
      )
      ;; Create attestation record
      (map-set attestations job-id {
        client: caller,
        delivery-score: delivery-score,
        quality-score: quality-score,
        satisfaction-score: satisfaction-score,
        comments: comments,
        attested-at: burn-block-height
      })

      ;; Update job with ratings
      (map-set jobs job-id (merge job {
        delivery-rating: (some delivery-score),
        quality-rating: (some quality-score),
        satisfaction-rating: (some satisfaction-score),
        attested: true,
        status: "completed",
        completed-at: (some burn-block-height)
      }))

      ;; Update contractor stats
      (match (map-get? contractors (get contractor job))
        profile (map-set contractors (get contractor job) (merge profile {
          completed-jobs: (+ (get completed-jobs profile) u1),
          total-rating-points: (+ (get total-rating-points profile) avg-rating)
        }))
        false
      )

      ;; Release escrow to contractor
      (try! (as-contract (stx-transfer? (get amount job) tx-sender (get contractor job))))

      (ok true)
    )
  )
)

;; Raise a dispute
(define-public (raise-dispute (job-id uint) (reason (string-ascii 500)))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-NOT-FOUND))
      (caller tx-sender)
      (dispute-id (var-get next-dispute-id))
    )
    ;; Ensure caller is either client or contractor
    (asserts! (or (is-eq caller (get client job)) (is-eq caller (get contractor job))) ERR-NOT-AUTHORIZED)

    ;; Ensure no existing dispute
    (asserts! (is-none (map-get? job-disputes job-id)) ERR-DISPUTE-ALREADY-EXISTS)

    ;; Ensure job is not already completed
    (asserts! (not (is-eq (get status job) "completed")) ERR-CANNOT-DISPUTE)

    ;; Charge dispute fee
    (try! (stx-transfer? DISPUTE-FEE caller (as-contract tx-sender)))

    ;; Create dispute record
    (map-set disputes dispute-id {
      job-id: job-id,
      raised-by: caller,
      reason: reason,
      status: "open",
      created-at: burn-block-height,
      resolved-at: none,
      resolution-notes: none
    })

    ;; Link job to dispute
    (map-set job-disputes job-id dispute-id)

    ;; Update job status
    (map-set jobs job-id (merge job {
      status: "disputed"
    }))

    ;; Increment dispute counter
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

;; Resolve dispute (contract owner only)
(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 20)) (resolution-notes (string-ascii 500)))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) ERR-DISPUTE-NOT-FOUND))
      (job (unwrap! (map-get? jobs (get job-id dispute)) ERR-NOT-FOUND))
    )
    ;; Only contract owner can resolve
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Ensure dispute is open
    (asserts! (is-eq (get status dispute) "open") ERR-INVALID-STATUS)

    ;; Update dispute
    (map-set disputes dispute-id (merge dispute {
      status: resolution,
      resolved-at: (some burn-block-height),
      resolution-notes: (some resolution-notes)
    }))

    ;; Handle escrow based on resolution
    (if (is-eq resolution "resolved-client")
      ;; Return funds to client
      (try! (as-contract (stx-transfer? (get amount job) tx-sender (get client job))))
      (if (is-eq resolution "resolved-contractor")
        ;; Pay contractor
        (try! (as-contract (stx-transfer? (get amount job) tx-sender (get contractor job))))
        ;; Split payment (if resolved-split)
        (if (is-eq resolution "resolved-split")
          (begin
            (try! (as-contract (stx-transfer? (/ (get amount job) u2) tx-sender (get client job))))
            (try! (as-contract (stx-transfer? (/ (get amount job) u2) tx-sender (get contractor job))))
          )
          false
        )
      )
    )

    ;; Update job status
    (map-set jobs (get job-id dispute) (merge job {
      status: "resolved"
    }))

    (ok true)
  )
)

;; Deactivate contractor account
(define-public (deactivate-contractor)
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? contractors caller) ERR-NOT-FOUND))
    )
    (ok (map-set contractors caller (merge profile {
      is-active: false
    })))
  )
)

;; Reactivate contractor account
(define-public (reactivate-contractor)
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? contractors caller) ERR-NOT-FOUND))
    )
    (ok (map-set contractors caller (merge profile {
      is-active: true
    })))
  )
)
