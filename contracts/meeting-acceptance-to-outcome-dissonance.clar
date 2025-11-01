;; title: meeting-acceptance-to-outcome-dissonance
;; version: 1.0.0
;; summary: Models how optional meetings consume mandatory energy
;; description: Tracks meeting acceptance rates and calculates dissonance between perceived and actual meeting value

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-meeting-not-found (err u101))
(define-constant err-invalid-rating (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-already-rated (err u104))
(define-constant err-invalid-duration (err u105))

;; Meeting type constants
(define-constant meeting-type-optional u1)
(define-constant meeting-type-mandatory u2)
(define-constant meeting-type-hybrid u3)

;; Energy level constants
(define-constant energy-level-low u1)
(define-constant energy-level-medium u2)
(define-constant energy-level-high u3)
(define-constant energy-level-critical u4)

;; data vars
(define-data-var meeting-counter uint u0)
(define-data-var total-meetings uint u0)
(define-data-var total-dissonance-score uint u0)
(define-data-var platform-paused bool false)

;; data maps
(define-map meetings
  { meeting-id: uint }
  {
    organizer: principal,
    meeting-type: uint,
    duration-minutes: uint,
    expected-attendees: uint,
    actual-attendees: uint,
    expected-value: uint,
    actual-value: uint,
    energy-cost: uint,
    created-at: uint,
    completed: bool
  }
)

(define-map user-meeting-history
  { user: principal, meeting-id: uint }
  {
    attended: bool,
    energy-spent: uint,
    satisfaction-rating: uint,
    rated: bool
  }
)

(define-map user-stats
  { user: principal }
  {
    total-meetings-attended: uint,
    total-energy-spent: uint,
    average-satisfaction: uint,
    total-optional-meetings: uint,
    total-mandatory-meetings: uint
  }
)

(define-map meeting-dissonance-scores
  { meeting-id: uint }
  {
    dissonance-score: uint,
    calculated: bool,
    total-ratings: uint
  }
)

;; private functions
(define-private (calculate-dissonance-value (expected uint) (actual uint))
  (if (>= actual expected)
    u0
    (- expected actual)
  )
)

(define-private (update-user-stats (user principal) (energy uint) (satisfaction uint) (meeting-type uint))
  (let
    (
      (current-stats (default-to
        { total-meetings-attended: u0, total-energy-spent: u0, average-satisfaction: u0, total-optional-meetings: u0, total-mandatory-meetings: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      {
        total-meetings-attended: (+ (get total-meetings-attended current-stats) u1),
        total-energy-spent: (+ (get total-energy-spent current-stats) energy),
        average-satisfaction: (/ (+ (* (get average-satisfaction current-stats) (get total-meetings-attended current-stats)) satisfaction) 
                                 (+ (get total-meetings-attended current-stats) u1)),
        total-optional-meetings: (+ (get total-optional-meetings current-stats) 
                                   (if (is-eq meeting-type meeting-type-optional) u1 u0)),
        total-mandatory-meetings: (+ (get total-mandatory-meetings current-stats)
                                    (if (is-eq meeting-type meeting-type-mandatory) u1 u0))
      }
    )
  )
)

;; public functions
(define-public (register-meeting (meeting-type uint) (duration-minutes uint) (expected-attendees uint) (expected-value uint))
  (let
    (
      (meeting-id (+ (var-get meeting-counter) u1))
    )
    (asserts! (not (var-get platform-paused)) (err u106))
    (asserts! (> duration-minutes u0) err-invalid-duration)
    (asserts! (<= duration-minutes u480) err-invalid-duration)
    (asserts! (or (is-eq meeting-type meeting-type-optional)
                  (is-eq meeting-type meeting-type-mandatory)
                  (is-eq meeting-type meeting-type-hybrid)) (err u107))
    
    (map-set meetings
      { meeting-id: meeting-id }
      {
        organizer: tx-sender,
        meeting-type: meeting-type,
        duration-minutes: duration-minutes,
        expected-attendees: expected-attendees,
        actual-attendees: u0,
        expected-value: expected-value,
        actual-value: u0,
        energy-cost: u0,
        created-at: stacks-block-height,
        completed: false
      }
    )
    
    (var-set meeting-counter meeting-id)
    (var-set total-meetings (+ (var-get total-meetings) u1))
    (ok meeting-id)
  )
)

(define-public (log-attendance (meeting-id uint) (energy-spent uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-meeting-not-found))
    )
    (asserts! (not (var-get platform-paused)) (err u106))
    (asserts! (not (get completed meeting)) (err u108))
    (asserts! (<= energy-spent energy-level-critical) err-invalid-rating)
    
    (map-set user-meeting-history
      { user: tx-sender, meeting-id: meeting-id }
      {
        attended: true,
        energy-spent: energy-spent,
        satisfaction-rating: u0,
        rated: false
      }
    )
    
    (map-set meetings
      { meeting-id: meeting-id }
      (merge meeting { actual-attendees: (+ (get actual-attendees meeting) u1) })
    )
    
    (ok true)
  )
)

(define-public (rate-meeting (meeting-id uint) (satisfaction-rating uint) (actual-value uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-meeting-not-found))
      (attendance (unwrap! (map-get? user-meeting-history { user: tx-sender, meeting-id: meeting-id }) err-unauthorized))
    )
    (asserts! (not (var-get platform-paused)) (err u106))
    (asserts! (get attended attendance) err-unauthorized)
    (asserts! (not (get rated attendance)) err-already-rated)
    (asserts! (<= satisfaction-rating u10) err-invalid-rating)
    (asserts! (<= actual-value u10) err-invalid-rating)
    
    (map-set user-meeting-history
      { user: tx-sender, meeting-id: meeting-id }
      (merge attendance { satisfaction-rating: satisfaction-rating, rated: true })
    )
    
    (update-user-stats tx-sender (get energy-spent attendance) satisfaction-rating (get meeting-type meeting))
    
    (ok true)
  )
)

(define-public (complete-meeting (meeting-id uint) (actual-value uint) (total-energy-cost uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-meeting-not-found))
    )
    (asserts! (not (var-get platform-paused)) (err u106))
    (asserts! (is-eq tx-sender (get organizer meeting)) err-owner-only)
    (asserts! (not (get completed meeting)) (err u108))
    (asserts! (<= actual-value u10) err-invalid-rating)
    
    (let
      (
        (dissonance (calculate-dissonance-value (get expected-value meeting) actual-value))
      )
      (map-set meetings
        { meeting-id: meeting-id }
        (merge meeting {
          actual-value: actual-value,
          energy-cost: total-energy-cost,
          completed: true
        })
      )
      
      (map-set meeting-dissonance-scores
        { meeting-id: meeting-id }
        {
          dissonance-score: dissonance,
          calculated: true,
          total-ratings: (get actual-attendees meeting)
        }
      )
      
      (var-set total-dissonance-score (+ (var-get total-dissonance-score) dissonance))
      (ok dissonance)
    )
  )
)

(define-public (toggle-platform-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-paused (not (var-get platform-paused)))
    (ok (var-get platform-paused))
  )
)

;; read only functions
(define-read-only (get-meeting (meeting-id uint))
  (map-get? meetings { meeting-id: meeting-id })
)

(define-read-only (get-meeting-dissonance (meeting-id uint))
  (map-get? meeting-dissonance-scores { meeting-id: meeting-id })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

(define-read-only (get-user-meeting-history (user principal) (meeting-id uint))
  (map-get? user-meeting-history { user: user, meeting-id: meeting-id })
)

(define-read-only (get-platform-stats)
  (ok {
    total-meetings: (var-get total-meetings),
    total-dissonance-score: (var-get total-dissonance-score),
    average-dissonance: (if (> (var-get total-meetings) u0)
                          (/ (var-get total-dissonance-score) (var-get total-meetings))
                          u0),
    platform-paused: (var-get platform-paused)
  })
)

(define-read-only (calculate-meeting-efficiency (meeting-id uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-meeting-not-found))
      (dissonance (unwrap! (map-get? meeting-dissonance-scores { meeting-id: meeting-id }) err-meeting-not-found))
    )
    (asserts! (get completed meeting) (err u109))
    (ok {
      expected-value: (get expected-value meeting),
      actual-value: (get actual-value meeting),
      dissonance-score: (get dissonance-score dissonance),
      efficiency-percentage: (if (> (get expected-value meeting) u0)
                               (/ (* (get actual-value meeting) u100) (get expected-value meeting))
                               u0)
    })
  )
)

