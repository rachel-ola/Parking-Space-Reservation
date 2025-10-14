;; Parking Space Reservation Smart Contract
;; A decentralized system for managing parking space reservations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-time (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-space-occupied (err u106))
(define-constant err-invalid-space (err u107))
(define-constant err-already-ended (err u108))
(define-constant err-too-early (err u109))

;; Data Variables
(define-data-var space-counter uint u0)
(define-data-var reservation-counter uint u0)
(define-data-var platform-fee-percent uint u5) ;; 5% fee

;; Data Maps
(define-map parking-spaces
  { space-id: uint }
  {
    owner: principal,
    location: (string-ascii 100),
    price-per-hour: uint,
    is-active: bool,
    total-earnings: uint
  }
)

(define-map reservations
  { reservation-id: uint }
  {
    space-id: uint,
    renter: principal,
    start-time: uint,
    end-time: uint,
    total-cost: uint,
    is-active: bool,
    is-completed: bool
  }
)

(define-map space-availability
  { space-id: uint, time-slot: uint }
  { is-available: bool }
)

(define-map user-reservations
  { user: principal, index: uint }
  { reservation-id: uint }
)

(define-map user-reservation-count
  { user: principal }
  { count: uint }
)

;; Read-only functions
(define-read-only (get-parking-space (space-id uint))
  (map-get? parking-spaces { space-id: space-id })
)

(define-read-only (get-reservation (reservation-id uint))
  (map-get? reservations { reservation-id: reservation-id })
)

(define-read-only (check-availability (space-id uint) (time-slot uint))
  (default-to true (get is-available (map-get? space-availability { space-id: space-id, time-slot: time-slot })))
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percent)
)

(define-read-only (calculate-cost (price-per-hour uint) (hours uint))
  (* price-per-hour hours)
)

(define-read-only (get-user-reservation (user principal) (index uint))
  (map-get? user-reservations { user: user, index: index })
)

(define-read-only (get-user-reservation-count (user principal))
  (default-to u0 (get count (map-get? user-reservation-count { user: user })))
)

;; Public functions

;; Register a new parking space
(define-public (register-space (location (string-ascii 100)) (price-per-hour uint))
  (let
    (
      (new-space-id (+ (var-get space-counter) u1))
    )
    (asserts! (> price-per-hour u0) err-invalid-space)
    (map-set parking-spaces
      { space-id: new-space-id }
      {
        owner: tx-sender,
        location: location,
        price-per-hour: price-per-hour,
        is-active: true,
        total-earnings: u0
      }
    )
    (var-set space-counter new-space-id)
    (ok new-space-id)
  )
)

;; Update parking space details
(define-public (update-space (space-id uint) (price-per-hour uint) (is-active bool))
  (let
    (
      (space (unwrap! (get-parking-space space-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner space)) err-unauthorized)
    (asserts! (> price-per-hour u0) err-invalid-space)
    (map-set parking-spaces
      { space-id: space-id }
      (merge space { price-per-hour: price-per-hour, is-active: is-active })
    )
    (ok true)
  )
)

;; Create a reservation
(define-public (create-reservation (space-id uint) (start-time uint) (end-time uint))
  (let
    (
      (space (unwrap! (get-parking-space space-id) err-not-found))
      (duration (- end-time start-time))
      (hours (/ duration u3600))
      (total-cost (calculate-cost (get price-per-hour space) hours))
      (platform-fee (/ (* total-cost (var-get platform-fee-percent)) u100))
      (owner-payment (- total-cost platform-fee))
      (new-reservation-id (+ (var-get reservation-counter) u1))
      (user-count (get-user-reservation-count tx-sender))
    )
    (asserts! (get is-active space) err-invalid-space)
    (asserts! (> end-time start-time) err-invalid-time)
    (asserts! (> hours u0) err-invalid-time)
    (asserts! (check-availability space-id start-time) err-space-occupied)
    
    ;; Transfer payment
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Create reservation
    (map-set reservations
      { reservation-id: new-reservation-id }
      {
        space-id: space-id,
        renter: tx-sender,
        start-time: start-time,
        end-time: end-time,
        total-cost: total-cost,
        is-active: true,
        is-completed: false
      }
    )
    
    ;; Mark time slot as unavailable
    (map-set space-availability
      { space-id: space-id, time-slot: start-time }
      { is-available: false }
    )
    
    ;; Track user reservation
    (map-set user-reservations
      { user: tx-sender, index: user-count }
      { reservation-id: new-reservation-id }
    )
    (map-set user-reservation-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    ;; Update space earnings and pay owner
    (map-set parking-spaces
      { space-id: space-id }
      (merge space { total-earnings: (+ (get total-earnings space) owner-payment) })
    )
    
    (try! (as-contract (stx-transfer? owner-payment tx-sender (get owner space))))
    (var-set reservation-counter new-reservation-id)
    (ok new-reservation-id)
  )
)

;; Complete reservation
(define-public (complete-reservation (reservation-id uint))
  (let
    (
      (reservation (unwrap! (get-reservation reservation-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get renter reservation)) 
                  (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (get is-active reservation) err-already-ended)
    (asserts! (>= block-height (get end-time reservation)) err-too-early)
    
    (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation { is-active: false, is-completed: true })
    )
    
    ;; Free up the time slot
    (map-set space-availability
      { space-id: (get space-id reservation), time-slot: (get start-time reservation) }
      { is-available: true }
    )
    (ok true)
  )
)

;; Cancel reservation (before start time)
(define-public (cancel-reservation (reservation-id uint))
  (let
    (
      (reservation (unwrap! (get-reservation reservation-id) err-not-found))
      (refund-amount (/ (* (get total-cost reservation) u90) u100)) ;; 90% refund
    )
    (asserts! (is-eq tx-sender (get renter reservation)) err-unauthorized)
    (asserts! (get is-active reservation) err-already-ended)
    (asserts! (< block-height (get start-time reservation)) err-invalid-time)
    
    ;; Refund to renter
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get renter reservation))))
    
    (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation { is-active: false, is-completed: false })
    )
    
    ;; Free up the time slot
    (map-set space-availability
      { space-id: (get space-id reservation), time-slot: (get start-time reservation) }
      { is-available: true }
    )
    (ok true)
  )
)

;; Admin: Update platform fee
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-space) ;; Max 20%
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)

;; Admin: Withdraw platform fees
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (as-contract (stx-transfer? amount tx-sender contract-owner))
  )
)