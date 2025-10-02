;; car-registry
;; Smart contract to register vehicles and manage availability for P2P car sharing

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_VEHICLE_NOT_FOUND (err u101))
(define-constant ERR_VEHICLE_EXISTS (err u102))
(define-constant ERR_INVALID_VEHICLE_DATA (err u103))
(define-constant ERR_VEHICLE_NOT_AVAILABLE (err u104))
(define-constant ERR_INVALID_RATING (err u105))
(define-constant ERR_RENTAL_IN_PROGRESS (err u106))

;; data vars
(define-data-var next-vehicle-id uint u1)
(define-data-var platform-fee uint u500) ;; 5% platform fee

;; data maps
(define-map vehicles
  { vehicle-id: uint }
  {
    owner: principal,
    make: (string-ascii 50),
    model: (string-ascii 50),
    year: uint,
    license-plate: (string-ascii 20),
    daily-rate: uint,
    location: (string-ascii 100),
    is-available: bool,
    rating: uint,
    total-rentals: uint,
    created-at: uint,
    updated-at: uint
  }
)

(define-map vehicle-availability
  { vehicle-id: uint, date: uint }
  { is-available: bool }
)

(define-map owner-vehicles
  { owner: principal }
  { vehicle-ids: (list 100 uint) }
)

(define-map vehicle-ratings
  { vehicle-id: uint, renter: principal }
  { rating: uint, review: (string-ascii 500) }
)

;; public functions

;; Register a new vehicle for car sharing
(define-public (register-vehicle 
  (make (string-ascii 50))
  (model (string-ascii 50))
  (year uint)
  (license-plate (string-ascii 20))
  (daily-rate uint)
  (location (string-ascii 100))
)
  (let (
    (vehicle-id (var-get next-vehicle-id))
    (caller tx-sender)
    (current-block-height stacks-block-height)
  )
    ;; Validate input data
    (asserts! (> (len make) u0) ERR_INVALID_VEHICLE_DATA)
    (asserts! (> (len model) u0) ERR_INVALID_VEHICLE_DATA)
    (asserts! (> year u1900) ERR_INVALID_VEHICLE_DATA)
    (asserts! (> (len license-plate) u0) ERR_INVALID_VEHICLE_DATA)
    (asserts! (> daily-rate u0) ERR_INVALID_VEHICLE_DATA)
    
    ;; Create vehicle record
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: caller,
        make: make,
        model: model,
        year: year,
        license-plate: license-plate,
        daily-rate: daily-rate,
        location: location,
        is-available: true,
        rating: u0,
        total-rentals: u0,
        created-at: current-block-height,
        updated-at: current-block-height
      }
    )
    
    ;; Update owner's vehicle list
    (match (map-get? owner-vehicles { owner: caller })
      existing-record (map-set owner-vehicles
        { owner: caller }
        { vehicle-ids: (unwrap! (as-max-len? (append (get vehicle-ids existing-record) vehicle-id) u100) ERR_INVALID_VEHICLE_DATA) }
      )
      (map-set owner-vehicles
        { owner: caller }
        { vehicle-ids: (list vehicle-id) }
      )
    )
    
    ;; Increment vehicle ID counter
    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

;; Update vehicle availability status
(define-public (update-availability (vehicle-id uint) (available bool))
  (let (
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR_VEHICLE_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only owner can update availability
    (asserts! (is-eq caller (get owner vehicle)) ERR_NOT_AUTHORIZED)
    
    ;; Update vehicle availability
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        is-available: available,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Set availability for specific dates
(define-public (set-date-availability (vehicle-id uint) (date uint) (available bool))
  (let (
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR_VEHICLE_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only owner can set availability
    (asserts! (is-eq caller (get owner vehicle)) ERR_NOT_AUTHORIZED)
    
    ;; Set availability for specific date
    (map-set vehicle-availability
      { vehicle-id: vehicle-id, date: date }
      { is-available: available }
    )
    (ok true)
  )
)

;; Update vehicle information
(define-public (update-vehicle-info
  (vehicle-id uint)
  (daily-rate uint)
  (location (string-ascii 100))
)
  (let (
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR_VEHICLE_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only owner can update vehicle info
    (asserts! (is-eq caller (get owner vehicle)) ERR_NOT_AUTHORIZED)
    (asserts! (> daily-rate u0) ERR_INVALID_VEHICLE_DATA)
    
    ;; Update vehicle information
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        daily-rate: daily-rate,
        location: location,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Rate a vehicle after rental
(define-public (rate-vehicle (vehicle-id uint) (rating uint) (review (string-ascii 500)))
  (let (
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR_VEHICLE_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Validate rating (1-5 scale)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    
    ;; Store the rating
    (map-set vehicle-ratings
      { vehicle-id: vehicle-id, renter: caller }
      { rating: rating, review: review }
    )
    
    ;; Update vehicle's overall rating (simplified average)
    (let (
      (current-rating (get rating vehicle))
      (total-rentals (get total-rentals vehicle))
      (new-rating (if (is-eq total-rentals u0)
        rating
        (/ (+ (* current-rating total-rentals) rating) (+ total-rentals u1))
      ))
    )
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle {
          rating: new-rating,
          total-rentals: (+ total-rentals u1),
          updated-at: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

;; read only functions

;; Get vehicle information
(define-read-only (get-vehicle-info (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

;; Get vehicle availability for a specific date
(define-read-only (get-date-availability (vehicle-id uint) (date uint))
  (default-to
    { is-available: true }
    (map-get? vehicle-availability { vehicle-id: vehicle-id, date: date })
  )
)

;; Get all vehicles owned by a principal
(define-read-only (get-owner-vehicles (owner principal))
  (map-get? owner-vehicles { owner: owner })
)

;; Get vehicle rating from specific renter
(define-read-only (get-vehicle-rating (vehicle-id uint) (renter principal))
  (map-get? vehicle-ratings { vehicle-id: vehicle-id, renter: renter })
)

;; Check if vehicle is available
(define-read-only (is-vehicle-available (vehicle-id uint))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle (get is-available vehicle)
    false
  )
)

;; Get platform fee
(define-read-only (get-platform-fee)
  (var-get platform-fee)
)

;; Get next vehicle ID
(define-read-only (get-next-vehicle-id)
  (var-get next-vehicle-id)
)

;; Calculate total rental cost with platform fee
(define-read-only (calculate-rental-cost (vehicle-id uint) (days uint))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle
    (let (
      (daily-rate (get daily-rate vehicle))
      (base-cost (* daily-rate days))
      (fee (/ (* base-cost (var-get platform-fee)) u10000))
    )
      (ok { base-cost: base-cost, platform-fee: fee, total-cost: (+ base-cost fee) })
    )
    ERR_VEHICLE_NOT_FOUND
  )
)

;; private functions

;; Validate vehicle ownership
(define-private (is-vehicle-owner (vehicle-id uint) (caller principal))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle (is-eq caller (get owner vehicle))
    false
  )
)
