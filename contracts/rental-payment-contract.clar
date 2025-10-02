;; rental-payment-contract
;; Smart contract to handle rental payments and deposits for P2P car sharing

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_RENTAL_NOT_FOUND (err u201))
(define-constant ERR_RENTAL_EXISTS (err u202))
(define-constant ERR_INVALID_AMOUNT (err u203))
(define-constant ERR_RENTAL_ALREADY_COMPLETED (err u204))
(define-constant ERR_RENTAL_NOT_ACTIVE (err u205))
(define-constant ERR_INSUFFICIENT_BALANCE (err u206))
(define-constant ERR_TRANSFER_FAILED (err u207))
(define-constant ERR_DISPUTE_EXISTS (err u208))
(define-constant ERR_INVALID_DISPUTE_REASON (err u209))
(define-constant ERR_RENTAL_NOT_STARTED (err u210))

;; data vars
(define-data-var next-rental-id uint u1)
(define-data-var platform-fee-rate uint u500) ;; 5% platform fee
(define-data-var dispute-resolution-period uint u144) ;; ~24 hours in blocks

;; Rental status constants
(define-constant RENTAL_STATUS_PENDING u1)
(define-constant RENTAL_STATUS_ACTIVE u2)
(define-constant RENTAL_STATUS_COMPLETED u3)
(define-constant RENTAL_STATUS_DISPUTED u4)
(define-constant RENTAL_STATUS_CANCELLED u5)

;; data maps
(define-map rentals
  { rental-id: uint }
  {
    vehicle-id: uint,
    renter: principal,
    owner: principal,
    start-date: uint,
    end-date: uint,
    total-amount: uint,
    deposit-amount: uint,
    platform-fee: uint,
    status: uint,
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map rental-payments
  { rental-id: uint }
  {
    amount-paid: uint,
    deposit-paid: uint,
    platform-fee-paid: uint,
    owner-payout: uint,
    refund-amount: uint,
    payment-completed: bool
  }
)

(define-map rental-disputes
  { rental-id: uint }
  {
    disputed-by: principal,
    reason: (string-ascii 500),
    evidence: (string-ascii 1000),
    created-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 500))
  }
)

(define-map user-rental-history
  { user: principal }
  { rental-ids: (list 100 uint) }
)

(define-map escrow-balances
  { rental-id: uint }
  { balance: uint }
)

;; public functions

;; Initiate a rental agreement with payment
(define-public (initiate-rental
  (vehicle-id uint)
  (owner principal)
  (start-date uint)
  (end-date uint)
  (total-amount uint)
  (deposit-amount uint)
)
  (let (
    (rental-id (var-get next-rental-id))
    (caller tx-sender)
    (platform-fee (/ (* total-amount (var-get platform-fee-rate)) u10000))
    (total-payment (+ total-amount deposit-amount platform-fee))
  )
    ;; Validate input data
    (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> deposit-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> end-date start-date) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq caller owner)) ERR_NOT_AUTHORIZED)
    
    ;; Transfer total payment to escrow
    (try! (stx-transfer? total-payment caller (as-contract tx-sender)))
    
    ;; Create rental record
    (map-set rentals
      { rental-id: rental-id }
      {
        vehicle-id: vehicle-id,
        renter: caller,
        owner: owner,
        start-date: start-date,
        end-date: end-date,
        total-amount: total-amount,
        deposit-amount: deposit-amount,
        platform-fee: platform-fee,
        status: RENTAL_STATUS_PENDING,
        created-at: stacks-block-height,
        completed-at: none
      }
    )
    
    ;; Initialize payment record
    (map-set rental-payments
      { rental-id: rental-id }
      {
        amount-paid: total-amount,
        deposit-paid: deposit-amount,
        platform-fee-paid: platform-fee,
        owner-payout: u0,
        refund-amount: u0,
        payment-completed: false
      }
    )
    
    ;; Set escrow balance
    (map-set escrow-balances
      { rental-id: rental-id }
      { balance: total-payment }
    )
    
    ;; Update user rental history
    (update-rental-history caller rental-id)
    (update-rental-history owner rental-id)
    
    ;; Increment rental ID counter
    (var-set next-rental-id (+ rental-id u1))
    (ok rental-id)
  )
)

;; Start the rental (mark as active)
(define-public (start-rental (rental-id uint))
  (let (
    (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only owner can start the rental
    (asserts! (is-eq caller (get owner rental)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status rental) RENTAL_STATUS_PENDING) ERR_RENTAL_NOT_ACTIVE)
    
    ;; Update rental status to active
    (map-set rentals
      { rental-id: rental-id }
      (merge rental { status: RENTAL_STATUS_ACTIVE })
    )
    (ok true)
  )
)

;; Complete rental and release payments
(define-public (complete-rental (rental-id uint) (damage-amount uint))
  (let (
    (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (payment (unwrap! (map-get? rental-payments { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (escrow (unwrap! (map-get? escrow-balances { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only owner can complete the rental
    (asserts! (is-eq caller (get owner rental)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status rental) RENTAL_STATUS_ACTIVE) ERR_RENTAL_NOT_ACTIVE)
    (asserts! (<= damage-amount (get deposit-amount rental)) ERR_INVALID_AMOUNT)
    
    (let (
      (owner-payout (get total-amount rental))
      (deposit-refund (- (get deposit-amount rental) damage-amount))
      (platform-fee (get platform-fee rental))
    )
      ;; Transfer payment to owner
      (try! (as-contract (stx-transfer? owner-payout tx-sender (get owner rental))))
      
      ;; Transfer deposit refund to renter (minus damages)
      (if (> deposit-refund u0)
        (try! (as-contract (stx-transfer? deposit-refund tx-sender (get renter rental))))
        true
      )
      
      ;; Transfer platform fee to contract owner
      (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT_OWNER)))
      
      ;; Update rental status
      (map-set rentals
        { rental-id: rental-id }
        (merge rental {
          status: RENTAL_STATUS_COMPLETED,
          completed-at: (some stacks-block-height)
        })
      )
      
      ;; Update payment record
      (map-set rental-payments
        { rental-id: rental-id }
        (merge payment {
          owner-payout: owner-payout,
          refund-amount: deposit-refund,
          payment-completed: true
        })
      )
      
      ;; Clear escrow balance
      (map-set escrow-balances
        { rental-id: rental-id }
        { balance: u0 }
      )
      
      (ok true)
    )
  )
)

;; Cancel rental before it starts
(define-public (cancel-rental (rental-id uint))
  (let (
    (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (payment (unwrap! (map-get? rental-payments { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (escrow (unwrap! (map-get? escrow-balances { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only renter or owner can cancel
    (asserts! (or (is-eq caller (get renter rental)) (is-eq caller (get owner rental))) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status rental) RENTAL_STATUS_PENDING) ERR_RENTAL_NOT_ACTIVE)
    
    (let (
      (total-refund (+ (get total-amount rental) (get deposit-amount rental)))
      (platform-fee (get platform-fee rental))
    )
      ;; Refund payment to renter (minus platform fee if cancellation is within 24 hours)
      (if (< stacks-block-height (+ (get created-at rental) u144))
        ;; Early cancellation - keep platform fee
        (begin
          (try! (as-contract (stx-transfer? total-refund tx-sender (get renter rental))))
          (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT_OWNER)))
        )
        ;; Full refund
        (try! (as-contract (stx-transfer? (+ total-refund platform-fee) tx-sender (get renter rental))))
      )
      
      ;; Update rental status
      (map-set rentals
        { rental-id: rental-id }
        (merge rental { status: RENTAL_STATUS_CANCELLED })
      )
      
      ;; Clear escrow balance
      (map-set escrow-balances
        { rental-id: rental-id }
        { balance: u0 }
      )
      
      (ok true)
    )
  )
)

;; File a dispute
(define-public (file-dispute
  (rental-id uint)
  (reason (string-ascii 500))
  (evidence (string-ascii 1000))
)
  (let (
    (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only renter or owner can file dispute
    (asserts! (or (is-eq caller (get renter rental)) (is-eq caller (get owner rental))) ERR_NOT_AUTHORIZED)
    (asserts! (or (is-eq (get status rental) RENTAL_STATUS_ACTIVE) (is-eq (get status rental) RENTAL_STATUS_COMPLETED)) ERR_RENTAL_NOT_ACTIVE)
    (asserts! (is-none (map-get? rental-disputes { rental-id: rental-id })) ERR_DISPUTE_EXISTS)
    (asserts! (> (len reason) u0) ERR_INVALID_DISPUTE_REASON)
    
    ;; Create dispute record
    (map-set rental-disputes
      { rental-id: rental-id }
      {
        disputed-by: caller,
        reason: reason,
        evidence: evidence,
        created-at: stacks-block-height,
        resolved: false,
        resolution: none
      }
    )
    
    ;; Update rental status to disputed
    (map-set rentals
      { rental-id: rental-id }
      (merge rental { status: RENTAL_STATUS_DISPUTED })
    )
    
    (ok true)
  )
)

;; Resolve dispute (only contract owner)
(define-public (resolve-dispute
  (rental-id uint)
  (resolution (string-ascii 500))
  (refund-to-renter uint)
  (payout-to-owner uint)
)
  (let (
    (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (dispute (unwrap! (map-get? rental-disputes { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (escrow (unwrap! (map-get? escrow-balances { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    (caller tx-sender)
  )
    ;; Only contract owner can resolve disputes
    (asserts! (is-eq caller CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status rental) RENTAL_STATUS_DISPUTED) ERR_RENTAL_NOT_ACTIVE)
    (asserts! (not (get resolved dispute)) ERR_RENTAL_ALREADY_COMPLETED)
    (asserts! (<= (+ refund-to-renter payout-to-owner) (get balance escrow)) ERR_INVALID_AMOUNT)
    
    ;; Transfer funds based on resolution
    (if (> refund-to-renter u0)
      (try! (as-contract (stx-transfer? refund-to-renter tx-sender (get renter rental))))
      true
    )
    
    (if (> payout-to-owner u0)
      (try! (as-contract (stx-transfer? payout-to-owner tx-sender (get owner rental))))
      true
    )
    
    ;; Transfer platform fee
    (try! (as-contract (stx-transfer? (get platform-fee rental) tx-sender CONTRACT_OWNER)))
    
    ;; Update dispute record
    (map-set rental-disputes
      { rental-id: rental-id }
      (merge dispute {
        resolved: true,
        resolution: (some resolution)
      })
    )
    
    ;; Update rental status
    (map-set rentals
      { rental-id: rental-id }
      (merge rental {
        status: RENTAL_STATUS_COMPLETED,
        completed-at: (some stacks-block-height)
      })
    )
    
    ;; Clear escrow balance
    (map-set escrow-balances
      { rental-id: rental-id }
      { balance: u0 }
    )
    
    (ok true)
  )
)

;; read only functions

;; Get rental information
(define-read-only (get-rental-info (rental-id uint))
  (map-get? rentals { rental-id: rental-id })
)

;; Get rental payment information
(define-read-only (get-rental-payment (rental-id uint))
  (map-get? rental-payments { rental-id: rental-id })
)

;; Get dispute information
(define-read-only (get-dispute-info (rental-id uint))
  (map-get? rental-disputes { rental-id: rental-id })
)

;; Get user rental history
(define-read-only (get-user-rental-history (user principal))
  (map-get? user-rental-history { user: user })
)

;; Get escrow balance
(define-read-only (get-escrow-balance (rental-id uint))
  (map-get? escrow-balances { rental-id: rental-id })
)

;; Calculate platform fee for amount
(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-rate)) u10000)
)

;; Get next rental ID
(define-read-only (get-next-rental-id)
  (var-get next-rental-id)
)

;; Check if rental is active
(define-read-only (is-rental-active (rental-id uint))
  (match (map-get? rentals { rental-id: rental-id })
    rental (is-eq (get status rental) RENTAL_STATUS_ACTIVE)
    false
  )
)

;; private functions

;; Update rental history for a user
(define-private (update-rental-history (user principal) (rental-id uint))
  (match (map-get? user-rental-history { user: user })
    existing-record (map-set user-rental-history
      { user: user }
      { rental-ids: (unwrap-panic (as-max-len? (append (get rental-ids existing-record) rental-id) u100)) }
    )
    (map-set user-rental-history
      { user: user }
      { rental-ids: (list rental-id) }
    )
  )
)
