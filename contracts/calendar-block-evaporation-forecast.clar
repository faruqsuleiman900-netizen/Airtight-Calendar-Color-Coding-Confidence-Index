;; title: calendar-block-evaporation-forecast
;; version: 1.0.0
;; summary: Predicts the half-life of focus blocks under stakeholder pressure
;; description: Tracks and forecasts calendar block evaporation rates based on interruption patterns

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-block-not-found (err u201))
(define-constant err-invalid-parameters (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-block-already-completed (err u204))
(define-constant err-block-not-started (err u205))
(define-constant err-insufficient-data (err u206))

;; Priority level constants
(define-constant priority-low u1)
(define-constant priority-medium u2)
(define-constant priority-high u3)
(define-constant priority-critical u4)

;; Interruption severity constants
(define-constant interruption-minor u1)
(define-constant interruption-moderate u2)
(define-constant interruption-major u3)
(define-constant interruption-critical u4)

;; Block status constants
(define-constant status-scheduled u1)
(define-constant status-active u2)
(define-constant status-completed u3)
(define-constant status-evaporated u4)

;; data vars
(define-data-var block-counter uint u0)
(define-data-var total-blocks-created uint u0)
(define-data-var total-blocks-evaporated uint u0)
(define-data-var global-evaporation-rate uint u0)
(define-data-var platform-active bool true)

;; data maps
(define-map focus-blocks
  { block-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    scheduled-duration: uint,
    actual-duration: uint,
    priority-level: uint,
    status: uint,
    created-at: uint,
    started-at: uint,
    completed-at: uint,
    interruption-count: uint,
    stakeholder-pressure: uint
  }
)

(define-map block-interruptions
  { block-id: uint, interruption-id: uint }
  {
    severity: uint,
    duration-lost: uint,
    stakeholder: principal,
    timestamp: uint,
    reason: (string-ascii 100)
  }
)

(define-map user-block-stats
  { user: principal }
  {
    total-blocks-created: uint,
    total-blocks-completed: uint,
    total-blocks-evaporated: uint,
    total-interruptions: uint,
    average-evaporation-rate: uint,
    focus-score: uint
  }
)

(define-map block-evaporation-data
  { block-id: uint }
  {
    evaporation-rate: uint,
    half-life-minutes: uint,
    predicted-completion: uint,
    actual-completion: uint,
    accuracy-score: uint
  }
)

(define-map stakeholder-pressure-index
  { stakeholder: principal }
  {
    total-interruptions: uint,
    average-severity: uint,
    reputation-score: uint
  }
)

;; private functions
(define-private (calculate-evaporation-rate (scheduled-duration uint) (actual-duration uint) (interruption-count uint))
  (let
    (
      (duration-loss (if (>= scheduled-duration actual-duration)
                       (- scheduled-duration actual-duration)
                       u0))
      (base-rate (if (> scheduled-duration u0)
                   (/ (* duration-loss u100) scheduled-duration)
                   u0))
      (interruption-multiplier (+ u100 (* interruption-count u10)))
    )
    (/ (* base-rate interruption-multiplier) u100)
  )
)

(define-private (calculate-half-life (evaporation-rate uint) (initial-duration uint))
  (if (> evaporation-rate u0)
    (/ (* initial-duration u50) evaporation-rate)
    initial-duration
  )
)

(define-private (update-user-stats (user principal) (evaporated bool) (interruptions uint))
  (let
    (
      (current-stats (default-to
        { total-blocks-created: u0, total-blocks-completed: u0, total-blocks-evaporated: u0, total-interruptions: u0, average-evaporation-rate: u0, focus-score: u100 }
        (map-get? user-block-stats { user: user })
      ))
    )
    (map-set user-block-stats
      { user: user }
      {
        total-blocks-created: (+ (get total-blocks-created current-stats) u1),
        total-blocks-completed: (+ (get total-blocks-completed current-stats) (if evaporated u0 u1)),
        total-blocks-evaporated: (+ (get total-blocks-evaporated current-stats) (if evaporated u1 u0)),
        total-interruptions: (+ (get total-interruptions current-stats) interruptions),
        average-evaporation-rate: (get average-evaporation-rate current-stats),
        focus-score: (if (> (get total-blocks-created current-stats) u0)
                       (/ (* (get total-blocks-completed current-stats) u100) (get total-blocks-created current-stats))
                       u100)
      }
    )
  )
)

(define-private (update-stakeholder-pressure (stakeholder principal) (severity uint))
  (let
    (
      (current-data (default-to
        { total-interruptions: u0, average-severity: u0, reputation-score: u100 }
        (map-get? stakeholder-pressure-index { stakeholder: stakeholder })
      ))
      (new-interruption-count (+ (get total-interruptions current-data) u1))
      (new-avg-severity (/ (+ (* (get average-severity current-data) (get total-interruptions current-data)) severity)
                          new-interruption-count))
    )
    (map-set stakeholder-pressure-index
      { stakeholder: stakeholder }
      {
        total-interruptions: new-interruption-count,
        average-severity: new-avg-severity,
        reputation-score: (if (> new-avg-severity interruption-moderate)
                            (- (get reputation-score current-data) u5)
                            (get reputation-score current-data))
      }
    )
  )
)

;; public functions
(define-public (create-focus-block (title (string-ascii 100)) (duration-minutes uint) (priority-level uint))
  (let
    (
      (block-id (+ (var-get block-counter) u1))
    )
    (asserts! (var-get platform-active) (err u207))
    (asserts! (> duration-minutes u0) err-invalid-parameters)
    (asserts! (<= duration-minutes u480) err-invalid-parameters)
    (asserts! (and (>= priority-level priority-low) (<= priority-level priority-critical)) err-invalid-parameters)
    
    (map-set focus-blocks
      { block-id: block-id }
      {
        owner: tx-sender,
        title: title,
        scheduled-duration: duration-minutes,
        actual-duration: u0,
        priority-level: priority-level,
        status: status-scheduled,
        created-at: stacks-block-height,
        started-at: u0,
        completed-at: u0,
        interruption-count: u0,
        stakeholder-pressure: u0
      }
    )
    
    (var-set block-counter block-id)
    (var-set total-blocks-created (+ (var-get total-blocks-created) u1))
    (ok block-id)
  )
)

(define-public (start-focus-block (block-id uint))
  (let
    (
      (block (unwrap! (map-get? focus-blocks { block-id: block-id }) err-block-not-found))
    )
    (asserts! (var-get platform-active) (err u207))
    (asserts! (is-eq tx-sender (get owner block)) err-unauthorized)
    (asserts! (is-eq (get status block) status-scheduled) err-invalid-parameters)
    
    (map-set focus-blocks
      { block-id: block-id }
      (merge block { status: status-active, started-at: stacks-block-height })
    )
    
    (ok true)
  )
)

(define-public (record-interruption (block-id uint) (severity uint) (duration-lost uint) (stakeholder principal) (reason (string-ascii 100)))
  (let
    (
      (block (unwrap! (map-get? focus-blocks { block-id: block-id }) err-block-not-found))
      (current-interruption-id (+ (get interruption-count block) u1))
    )
    (asserts! (var-get platform-active) (err u207))
    (asserts! (is-eq tx-sender (get owner block)) err-unauthorized)
    (asserts! (is-eq (get status block) status-active) err-block-not-started)
    (asserts! (and (>= severity interruption-minor) (<= severity interruption-critical)) err-invalid-parameters)
    
    (map-set block-interruptions
      { block-id: block-id, interruption-id: current-interruption-id }
      {
        severity: severity,
        duration-lost: duration-lost,
        stakeholder: stakeholder,
        timestamp: stacks-block-height,
        reason: reason
      }
    )
    
    (map-set focus-blocks
      { block-id: block-id }
      (merge block {
        interruption-count: current-interruption-id,
        stakeholder-pressure: (+ (get stakeholder-pressure block) severity)
      })
    )
    
    (update-stakeholder-pressure stakeholder severity)
    (ok current-interruption-id)
  )
)

(define-public (complete-focus-block (block-id uint) (actual-duration uint))
  (let
    (
      (block (unwrap! (map-get? focus-blocks { block-id: block-id }) err-block-not-found))
    )
    (asserts! (var-get platform-active) (err u207))
    (asserts! (is-eq tx-sender (get owner block)) err-unauthorized)
    (asserts! (is-eq (get status block) status-active) err-block-not-started)
    (asserts! (is-eq u0 (get started-at block)) err-block-not-started)
    
    (let
      (
        (evaporation-rate (calculate-evaporation-rate 
                            (get scheduled-duration block) 
                            actual-duration 
                            (get interruption-count block)))
        (half-life (calculate-half-life evaporation-rate (get scheduled-duration block)))
        (is-evaporated (< actual-duration (/ (get scheduled-duration block) u2)))
      )
      (map-set focus-blocks
        { block-id: block-id }
        (merge block {
          actual-duration: actual-duration,
          status: (if is-evaporated status-evaporated status-completed),
          completed-at: stacks-block-height
        })
      )
      
      (map-set block-evaporation-data
        { block-id: block-id }
        {
          evaporation-rate: evaporation-rate,
          half-life-minutes: half-life,
          predicted-completion: (get scheduled-duration block),
          actual-completion: actual-duration,
          accuracy-score: (if (> (get scheduled-duration block) u0)
                            (/ (* actual-duration u100) (get scheduled-duration block))
                            u0)
        }
      )
      
      (if is-evaporated
        (var-set total-blocks-evaporated (+ (var-get total-blocks-evaporated) u1))
        true
      )
      
      (update-user-stats tx-sender is-evaporated (get interruption-count block))
      (ok evaporation-rate)
    )
  )
)

(define-public (toggle-platform-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-active (not (var-get platform-active)))
    (ok (var-get platform-active))
  )
)

;; read only functions
(define-read-only (get-focus-block (block-id uint))
  (map-get? focus-blocks { block-id: block-id })
)

(define-read-only (get-block-evaporation-data (block-id uint))
  (map-get? block-evaporation-data { block-id: block-id })
)

(define-read-only (get-interruption (block-id uint) (interruption-id uint))
  (map-get? block-interruptions { block-id: block-id, interruption-id: interruption-id })
)

(define-read-only (get-user-block-stats (user principal))
  (map-get? user-block-stats { user: user })
)

(define-read-only (get-stakeholder-pressure (stakeholder principal))
  (map-get? stakeholder-pressure-index { stakeholder: stakeholder })
)

(define-read-only (get-platform-stats)
  (ok {
    total-blocks-created: (var-get total-blocks-created),
    total-blocks-evaporated: (var-get total-blocks-evaporated),
    evaporation-percentage: (if (> (var-get total-blocks-created) u0)
                              (/ (* (var-get total-blocks-evaporated) u100) (var-get total-blocks-created))
                              u0),
    platform-active: (var-get platform-active)
  })
)

(define-read-only (forecast-block-survival (block-id uint))
  (let
    (
      (block (unwrap! (map-get? focus-blocks { block-id: block-id }) err-block-not-found))
      (evap-data (map-get? block-evaporation-data { block-id: block-id }))
    )
    (if (is-some evap-data)
      (ok {
        half-life: (get half-life-minutes (unwrap-panic evap-data)),
        evaporation-rate: (get evaporation-rate (unwrap-panic evap-data)),
        survival-probability: (if (is-eq (get status block) status-completed) u100 u0)
      })
      (ok {
        half-life: (get scheduled-duration block),
        evaporation-rate: u0,
        survival-probability: u50
      })
    )
  )
)

(define-read-only (calculate-pressure-impact (block-id uint))
  (let
    (
      (block (unwrap! (map-get? focus-blocks { block-id: block-id }) err-block-not-found))
    )
    (ok {
      total-interruptions: (get interruption-count block),
      stakeholder-pressure: (get stakeholder-pressure block),
      pressure-per-minute: (if (> (get scheduled-duration block) u0)
                             (/ (get stakeholder-pressure block) (get scheduled-duration block))
                             u0),
      risk-level: (if (> (get stakeholder-pressure block) u10)
                   "high"
                   (if (> (get stakeholder-pressure block) u5)
                     "medium"
                     "low"))
    })
  )
)

