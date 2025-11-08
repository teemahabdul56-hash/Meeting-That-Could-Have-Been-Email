;; title: agenda-entropy-analyzer
;; version: 1.0.0
;; summary: Detects when meeting goals dissolve into vibes
;; description: Analyzes meeting agendas and assigns entropy scores based on goal clarity

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-score (err u105))

;; Entropy score thresholds
(define-constant entropy-low u25)
(define-constant entropy-medium u50)
(define-constant entropy-high u75)
(define-constant entropy-critical u90)

;; Meeting status constants
(define-constant status-scheduled u1)
(define-constant status-completed u2)
(define-constant status-cancelled u3)
(define-constant status-declined u4)

;; data vars
(define-data-var meeting-nonce uint u0)
(define-data-var total-meetings-analyzed uint u0)
(define-data-var total-high-entropy-meetings uint u0)

;; data maps
(define-map meetings
  { meeting-id: uint }
  {
    organizer: principal,
    title: (string-ascii 256),
    agenda: (string-ascii 1024),
    entropy-score: uint,
    participant-count: uint,
    timestamp: uint,
    status: uint,
    duration-minutes: uint,
    has-clear-objectives: bool,
    action-items-count: uint
  }
)

(define-map meeting-ratings
  { meeting-id: uint, rater: principal }
  {
    clarity-score: uint,
    usefulness-score: uint,
    feedback: (string-ascii 512),
    rated-at: uint
  }
)

(define-map organizer-stats
  { organizer: principal }
  {
    total-meetings: uint,
    average-entropy: uint,
    high-entropy-count: uint,
    total-participants: uint,
    cancelled-count: uint
  }
)

(define-map meeting-participants
  { meeting-id: uint, participant: principal }
  { joined-at: uint, has-rated: bool }
)

;; private functions
(define-private (calculate-entropy-score 
  (title-length uint) 
  (agenda-length uint) 
  (has-objectives bool)
  (action-count uint))
  (let
    (
      (base-score u50)
      (title-penalty (if (< title-length u10) u15 u0))
      (agenda-penalty (if (< agenda-length u50) u20 u0))
      (objective-bonus (if has-objectives u0 u25))
      (action-bonus (if (> action-count u0) u0 u10))
    )
    (+ base-score title-penalty agenda-penalty objective-bonus action-bonus)
  )
)

(define-private (update-organizer-stats 
  (organizer principal) 
  (entropy uint) 
  (participant-count uint)
  (is-cancelled bool))
  (let
    (
      (current-stats (default-to 
        { total-meetings: u0, average-entropy: u0, high-entropy-count: u0, 
          total-participants: u0, cancelled-count: u0 }
        (map-get? organizer-stats { organizer: organizer })))
      (new-total (+ (get total-meetings current-stats) u1))
      (new-high-count (if (>= entropy entropy-high) 
        (+ (get high-entropy-count current-stats) u1)
        (get high-entropy-count current-stats)))
      (new-cancelled (if is-cancelled
        (+ (get cancelled-count current-stats) u1)
        (get cancelled-count current-stats)))
      (new-avg (/ (+ (* (get average-entropy current-stats) (get total-meetings current-stats)) entropy) new-total))
    )
    (map-set organizer-stats
      { organizer: organizer }
      {
        total-meetings: new-total,
        average-entropy: new-avg,
        high-entropy-count: new-high-count,
        total-participants: (+ (get total-participants current-stats) participant-count),
        cancelled-count: new-cancelled
      }
    )
  )
)

;; public functions
(define-public (create-meeting 
  (title (string-ascii 256))
  (agenda (string-ascii 1024))
  (participant-count uint)
  (duration-minutes uint)
  (has-objectives bool)
  (action-count uint))
  (let
    (
      (meeting-id (+ (var-get meeting-nonce) u1))
      (entropy (calculate-entropy-score 
        (len title) 
        (len agenda) 
        has-objectives
        action-count))
    )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len agenda) u0) err-invalid-input)
    (asserts! (> participant-count u0) err-invalid-input)
    
    (map-set meetings
      { meeting-id: meeting-id }
      {
        organizer: tx-sender,
        title: title,
        agenda: agenda,
        entropy-score: entropy,
        participant-count: participant-count,
        timestamp: stacks-block-height,
        status: status-scheduled,
        duration-minutes: duration-minutes,
        has-clear-objectives: has-objectives,
        action-items-count: action-count
      }
    )
    
    (var-set meeting-nonce meeting-id)
    (var-set total-meetings-analyzed (+ (var-get total-meetings-analyzed) u1))
    
    (if (>= entropy entropy-high)
      (var-set total-high-entropy-meetings (+ (var-get total-high-entropy-meetings) u1))
      true
    )
    
    (update-organizer-stats tx-sender entropy participant-count false)
    (ok meeting-id)
  )
)

(define-public (update-meeting-status (meeting-id uint) (new-status uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
    )
    (asserts! (is-eq (get organizer meeting) tx-sender) err-unauthorized)
    (asserts! (<= new-status u4) err-invalid-input)
    
    (map-set meetings
      { meeting-id: meeting-id }
      (merge meeting { status: new-status })
    )
    
    (if (is-eq new-status status-cancelled)
      (update-organizer-stats tx-sender (get entropy-score meeting) u0 true)
      true
    )
    (ok true)
  )
)

(define-public (rate-meeting 
  (meeting-id uint)
  (clarity-score uint)
  (usefulness-score uint)
  (feedback (string-ascii 512)))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
    )
    (asserts! (<= clarity-score u100) err-invalid-score)
    (asserts! (<= usefulness-score u100) err-invalid-score)
    (asserts! (not (is-eq (get organizer meeting) tx-sender)) err-unauthorized)
    
    (map-set meeting-ratings
      { meeting-id: meeting-id, rater: tx-sender }
      {
        clarity-score: clarity-score,
        usefulness-score: usefulness-score,
        feedback: feedback,
        rated-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (join-meeting (meeting-id uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
    )
    (asserts! (is-eq (get status meeting) status-scheduled) err-invalid-input)
    
    (map-set meeting-participants
      { meeting-id: meeting-id, participant: tx-sender }
      { joined-at: stacks-block-height, has-rated: false }
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-meeting (meeting-id uint))
  (ok (map-get? meetings { meeting-id: meeting-id }))
)

(define-read-only (get-meeting-rating (meeting-id uint) (rater principal))
  (ok (map-get? meeting-ratings { meeting-id: meeting-id, rater: rater }))
)

(define-read-only (get-organizer-stats (organizer principal))
  (ok (map-get? organizer-stats { organizer: organizer }))
)

(define-read-only (get-total-meetings)
  (ok (var-get total-meetings-analyzed))
)

(define-read-only (get-high-entropy-count)
  (ok (var-get total-high-entropy-meetings))
)

(define-read-only (is-high-entropy (entropy-score uint))
  (ok (>= entropy-score entropy-high))
)

(define-read-only (get-entropy-level (entropy-score uint))
  (ok
    (if (>= entropy-score entropy-critical)
      "critical"
      (if (>= entropy-score entropy-high)
        "high"
        (if (>= entropy-score entropy-medium)
          "medium"
          "low"
        )
      )
    )
  )
)

(define-read-only (get-participant-info (meeting-id uint) (participant principal))
  (ok (map-get? meeting-participants { meeting-id: meeting-id, participant: participant }))
)

