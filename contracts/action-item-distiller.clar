;; title: action-item-distiller
;; version: 1.0.0
;; summary: Extracts 3 real tasks from 60 minutes of nodding
;; description: Parses meeting notes and distills concrete, actionable tasks with ownership

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-status (err u205))
(define-constant err-max-items-reached (err u206))

;; Action item priority levels
(define-constant priority-low u1)
(define-constant priority-medium u2)
(define-constant priority-high u3)
(define-constant priority-critical u4)

;; Action item status
(define-constant status-pending u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-blocked u4)
(define-constant status-cancelled u5)

;; Max action items per meeting
(define-constant max-items-per-meeting u10)

;; data vars
(define-data-var item-nonce uint u0)
(define-data-var total-items-created uint u0)
(define-data-var total-items-completed uint u0)
(define-data-var total-meetings-processed uint u0)

;; data maps
(define-map action-items
  { item-id: uint }
  {
    meeting-id: uint,
    description: (string-ascii 512),
    assigned-to: principal,
    created-by: principal,
    priority: uint,
    status: uint,
    created-at: uint,
    updated-at: uint,
    completed-at: (optional uint),
    estimated-hours: uint,
    tags: (string-ascii 128),
    notes: (string-ascii 512)
  }
)

(define-map meeting-summaries
  { meeting-id: uint }
  {
    creator: principal,
    title: (string-ascii 256),
    notes: (string-ascii 2048),
    total-items: uint,
    completed-items: uint,
    created-at: uint,
    duration-minutes: uint,
    participant-count: uint
  }
)

(define-map user-assignments
  { user: principal, item-id: uint }
  { accepted: bool, acceptance-date: (optional uint) }
)

(define-map meeting-item-index
  { meeting-id: uint, index: uint }
  { item-id: uint }
)

(define-map user-stats
  { user: principal }
  {
    total-assigned: uint,
    total-completed: uint,
    total-created: uint,
    completion-rate: uint,
    active-items: uint
  }
)

;; private functions
(define-private (calculate-completion-rate (completed uint) (total uint))
  (if (is-eq total u0)
    u0
    (/ (* completed u100) total)
  )
)

(define-private (update-user-stats 
  (user principal) 
  (action (string-ascii 20))
  (is-completion bool))
  (let
    (
      (current-stats (default-to
        { total-assigned: u0, total-completed: u0, total-created: u0, 
          completion-rate: u0, active-items: u0 }
        (map-get? user-stats { user: user })))
    )
    (if (is-eq action "assigned")
      (map-set user-stats
        { user: user }
        (merge current-stats 
          { total-assigned: (+ (get total-assigned current-stats) u1),
            active-items: (+ (get active-items current-stats) u1) }))
      (if (is-eq action "completed")
        (let
          (
            (new-completed (+ (get total-completed current-stats) u1))
            (new-rate (calculate-completion-rate new-completed (get total-assigned current-stats)))
          )
          (map-set user-stats
            { user: user }
            (merge current-stats 
              { total-completed: new-completed,
                completion-rate: new-rate,
                active-items: (if (> (get active-items current-stats) u0) 
                  (- (get active-items current-stats) u1) u0) }))
        )
        (if (is-eq action "created")
          (map-set user-stats
            { user: user }
            (merge current-stats 
              { total-created: (+ (get total-created current-stats) u1) }))
          true
        )
      )
    )
  )
)

;; public functions
(define-public (create-meeting-summary
  (meeting-id uint)
  (title (string-ascii 256))
  (notes (string-ascii 2048))
  (duration-minutes uint)
  (participant-count uint))
  (begin
    (asserts! (is-none (map-get? meeting-summaries { meeting-id: meeting-id })) err-already-exists)
    (asserts! (> (len title) u0) err-invalid-input)
    
    (map-set meeting-summaries
      { meeting-id: meeting-id }
      {
        creator: tx-sender,
        title: title,
        notes: notes,
        total-items: u0,
        completed-items: u0,
        created-at: stacks-block-height,
        duration-minutes: duration-minutes,
        participant-count: participant-count
      }
    )
    
    (var-set total-meetings-processed (+ (var-get total-meetings-processed) u1))
    (ok meeting-id)
  )
)

(define-public (create-action-item
  (meeting-id uint)
  (description (string-ascii 512))
  (assigned-to principal)
  (priority uint)
  (estimated-hours uint)
  (tags (string-ascii 128)))
  (let
    (
      (item-id (+ (var-get item-nonce) u1))
      (meeting (unwrap! (map-get? meeting-summaries { meeting-id: meeting-id }) err-not-found))
      (current-items (get total-items meeting))
    )
    (asserts! (< current-items max-items-per-meeting) err-max-items-reached)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (and (>= priority priority-low) (<= priority priority-critical)) err-invalid-input)
    
    (map-set action-items
      { item-id: item-id }
      {
        meeting-id: meeting-id,
        description: description,
        assigned-to: assigned-to,
        created-by: tx-sender,
        priority: priority,
        status: status-pending,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        completed-at: none,
        estimated-hours: estimated-hours,
        tags: tags,
        notes: ""
      }
    )
    
    (map-set meeting-item-index
      { meeting-id: meeting-id, index: current-items }
      { item-id: item-id }
    )
    
    (map-set user-assignments
      { user: assigned-to, item-id: item-id }
      { accepted: false, acceptance-date: none }
    )
    
    (map-set meeting-summaries
      { meeting-id: meeting-id }
      (merge meeting { total-items: (+ current-items u1) })
    )
    
    (var-set item-nonce item-id)
    (var-set total-items-created (+ (var-get total-items-created) u1))
    
    (update-user-stats assigned-to "assigned" false)
    (update-user-stats tx-sender "created" false)
    (ok item-id)
  )
)

(define-public (update-item-status (item-id uint) (new-status uint))
  (let
    (
      (item (unwrap! (map-get? action-items { item-id: item-id }) err-not-found))
      (meeting (unwrap! (map-get? meeting-summaries { meeting-id: (get meeting-id item) }) err-not-found))
    )
    (asserts! (or (is-eq (get assigned-to item) tx-sender) 
                  (is-eq (get created-by item) tx-sender)) err-unauthorized)
    (asserts! (and (>= new-status status-pending) (<= new-status status-cancelled)) err-invalid-status)
    
    (map-set action-items
      { item-id: item-id }
      (merge item 
        { status: new-status,
          updated-at: stacks-block-height,
          completed-at: (if (is-eq new-status status-completed) (some stacks-block-height) none) })
    )
    
    (if (is-eq new-status status-completed)
      (begin
        (var-set total-items-completed (+ (var-get total-items-completed) u1))
        (map-set meeting-summaries
          { meeting-id: (get meeting-id item) }
          (merge meeting 
            { completed-items: (+ (get completed-items meeting) u1) }))
        (update-user-stats (get assigned-to item) "completed" true)
      )
      true
    )
    (ok true)
  )
)

(define-public (add-item-notes (item-id uint) (notes (string-ascii 512)))
  (let
    (
      (item (unwrap! (map-get? action-items { item-id: item-id }) err-not-found))
    )
    (asserts! (or (is-eq (get assigned-to item) tx-sender) 
                  (is-eq (get created-by item) tx-sender)) err-unauthorized)
    
    (map-set action-items
      { item-id: item-id }
      (merge item { notes: notes, updated-at: stacks-block-height })
    )
    (ok true)
  )
)

(define-public (accept-assignment (item-id uint))
  (let
    (
      (item (unwrap! (map-get? action-items { item-id: item-id }) err-not-found))
    )
    (asserts! (is-eq (get assigned-to item) tx-sender) err-unauthorized)
    
    (map-set user-assignments
      { user: tx-sender, item-id: item-id }
      { accepted: true, acceptance-date: (some stacks-block-height) }
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-action-item (item-id uint))
  (ok (map-get? action-items { item-id: item-id }))
)

(define-read-only (get-meeting-summary (meeting-id uint))
  (ok (map-get? meeting-summaries { meeting-id: meeting-id }))
)

(define-read-only (get-meeting-item (meeting-id uint) (index uint))
  (ok (map-get? meeting-item-index { meeting-id: meeting-id, index: index }))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats { user: user }))
)

(define-read-only (get-assignment-status (user principal) (item-id uint))
  (ok (map-get? user-assignments { user: user, item-id: item-id }))
)

(define-read-only (get-total-items)
  (ok (var-get total-items-created))
)

(define-read-only (get-total-completed)
  (ok (var-get total-items-completed))
)

(define-read-only (get-total-meetings)
  (ok (var-get total-meetings-processed))
)

(define-read-only (get-completion-percentage)
  (ok (calculate-completion-rate 
    (var-get total-items-completed) 
    (var-get total-items-created)))
)

