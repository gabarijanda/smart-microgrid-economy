;; Smart Microgrid Token Economy Contract
;; Tracks energy production, consumption, and facilitates decentralized energy trading

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-registered (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-node-type (err u105))
(define-constant err-node-inactive (err u106))
(define-constant err-transaction-not-found (err u107))
(define-constant err-invalid-rate (err u108))
(define-constant err-settlement-failed (err u109))
(define-constant err-below-minimum (err u110))

;; Node type constants
(define-constant node-type-producer u1)
(define-constant node-type-consumer u2)
(define-constant node-type-prosumer u3)

;; Pricing tier constants
(define-constant tier-off-peak u1)
(define-constant tier-standard u2)
(define-constant tier-peak u3)

;; Data Variables
(define-data-var energy-credit-rate uint u100) ;; credits per kWh (multiplied by 100 for decimals)
(define-data-var minimum-balance uint u1000) ;; minimum credits required
(define-data-var peak-multiplier uint u150) ;; 1.5x rate during peak
(define-data-var off-peak-multiplier uint u75) ;; 0.75x rate during off-peak
(define-data-var total-energy-produced uint u0)
(define-data-var total-energy-consumed uint u0)
(define-data-var total-credits-minted uint u0)
(define-data-var total-credits-burned uint u0)
(define-data-var transaction-nonce uint u0)
(define-data-var active-nodes uint u0)
(define-data-var producer-reward-rate uint u105) ;; 5% bonus for producers
(define-data-var grid-capacity uint u1000000) ;; maximum grid capacity in kWh

;; Data Maps
(define-map grid-nodes
  principal
  {
    node-type: uint,
    balance: uint,
    total-produced: uint,
    total-consumed: uint,
    registration-height: uint,
    is-active: bool,
    last-transaction-height: uint,
    reward-points: uint
  }
)

(define-map energy-transactions
  uint
  {
    participant: principal,
    transaction-type: (string-ascii 20),
    energy-amount: uint,
    credit-amount: uint,
    block-height: uint,
    pricing-tier: uint,
    settled: bool
  }
)

(define-map participant-transactions
  { participant: principal, index: uint }
  uint
)

(define-map participant-transaction-count
  principal
  uint
)

(define-map billing-periods
  { participant: principal, period: uint }
  {
    net-energy: int,
    net-credits: int,
    transactions: uint,
    period-start: uint,
    period-end: uint
  }
)

(define-map pricing-tiers
  uint
  { multiplier: uint, description: (string-ascii 50) }
)

;; Initialize pricing tiers
(map-set pricing-tiers tier-off-peak { multiplier: u75, description: "Off-Peak Hours" })
(map-set pricing-tiers tier-standard { multiplier: u100, description: "Standard Hours" })
(map-set pricing-tiers tier-peak { multiplier: u150, description: "Peak Hours" })

;; Private Functions
(define-private (calculate-credits (energy-kwh uint) (tier uint))
  (let
    (
      (base-rate (var-get energy-credit-rate))
      (tier-data (unwrap! (map-get? pricing-tiers tier) u0))
      (multiplier (get multiplier tier-data))
    )
    (/ (* (* energy-kwh base-rate) multiplier) u100)
  )
)

(define-private (apply-producer-bonus (credits uint))
  (/ (* credits (var-get producer-reward-rate)) u100)
)

(define-private (is-valid-node-type (node-type uint))
  (or
    (is-eq node-type node-type-producer)
    (or
      (is-eq node-type node-type-consumer)
      (is-eq node-type node-type-prosumer)
    )
  )
)

(define-private (increment-transaction-nonce)
  (let ((current-nonce (var-get transaction-nonce)))
    (var-set transaction-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (record-participant-transaction (participant principal) (tx-id uint))
  (let
    (
      (current-count (default-to u0 (map-get? participant-transaction-count participant)))
    )
    (map-set participant-transactions { participant: participant, index: current-count } tx-id)
    (map-set participant-transaction-count participant (+ current-count u1))
    true
  )
)

;; Read-Only Functions
(define-read-only (get-node-info (participant principal))
  (map-get? grid-nodes participant)
)

(define-read-only (get-balance (participant principal))
  (match (map-get? grid-nodes participant)
    node-data (ok (get balance node-data))
    err-not-registered
  )
)

(define-read-only (get-transaction (tx-id uint))
  (map-get? energy-transactions tx-id)
)

(define-read-only (get-participant-transaction (participant principal) (index uint))
  (map-get? participant-transactions { participant: participant, index: index })
)

(define-read-only (get-participant-transaction-count (participant principal))
  (ok (default-to u0 (map-get? participant-transaction-count participant)))
)

(define-read-only (get-billing-period (participant principal) (period uint))
  (map-get? billing-periods { participant: participant, period: period })
)

(define-read-only (get-energy-credit-rate)
  (ok (var-get energy-credit-rate))
)

(define-read-only (get-minimum-balance)
  (ok (var-get minimum-balance))
)

(define-read-only (get-pricing-tier (tier uint))
  (map-get? pricing-tiers tier)
)

(define-read-only (get-grid-stats)
  (ok {
    total-produced: (var-get total-energy-produced),
    total-consumed: (var-get total-energy-consumed),
    total-credits-minted: (var-get total-credits-minted),
    total-credits-burned: (var-get total-credits-burned),
    active-nodes: (var-get active-nodes),
    grid-capacity: (var-get grid-capacity)
  })
)

(define-read-only (calculate-energy-cost (energy-kwh uint) (tier uint))
  (ok (calculate-credits energy-kwh tier))
)

(define-read-only (is-node-active (participant principal))
  (match (map-get? grid-nodes participant)
    node-data (ok (get is-active node-data))
    err-not-registered
  )
)

;; Public Functions
(define-public (register-node (node-type uint))
  (let
    (
      (participant tx-sender)
      (existing-node (map-get? grid-nodes participant))
    )
    (asserts! (is-valid-node-type node-type) err-invalid-node-type)
    (asserts! (is-none existing-node) err-already-registered)
    (map-set grid-nodes participant {
      node-type: node-type,
      balance: u0,
      total-produced: u0,
      total-consumed: u0,
      registration-height: stacks-block-height,
      is-active: true,
      last-transaction-height: stacks-block-height,
      reward-points: u0
    })
    (var-set active-nodes (+ (var-get active-nodes) u1))
    (ok true)
  )
)

(define-public (contribute-energy (energy-kwh uint) (tier uint))
  (let
    (
      (participant tx-sender)
      (node-data (unwrap! (map-get? grid-nodes participant) err-not-registered))
      (node-type (get node-type node-data))
      (credits (calculate-credits energy-kwh tier))
      (bonus-credits (if (or (is-eq node-type node-type-producer) (is-eq node-type node-type-prosumer))
                          (apply-producer-bonus credits)
                          credits))
      (tx-id (increment-transaction-nonce))
    )
    (asserts! (> energy-kwh u0) err-invalid-amount)
    (asserts! (get is-active node-data) err-node-inactive)
    (asserts! (or (is-eq node-type node-type-producer) (is-eq node-type node-type-prosumer)) err-invalid-node-type)
    
    ;; Update node data
    (map-set grid-nodes participant
      (merge node-data {
        balance: (+ (get balance node-data) bonus-credits),
        total-produced: (+ (get total-produced node-data) energy-kwh),
        last-transaction-height: stacks-block-height,
        reward-points: (+ (get reward-points node-data) energy-kwh)
      })
    )
    
    ;; Record transaction
    (map-set energy-transactions tx-id {
      participant: participant,
      transaction-type: "production",
      energy-amount: energy-kwh,
      credit-amount: bonus-credits,
      block-height: stacks-block-height,
      pricing-tier: tier,
      settled: true
    })
    
    (record-participant-transaction participant tx-id)
    
    ;; Update global stats
    (var-set total-energy-produced (+ (var-get total-energy-produced) energy-kwh))
    (var-set total-credits-minted (+ (var-get total-credits-minted) bonus-credits))
    
    (ok tx-id)
  )
)

(define-public (consume-energy (energy-kwh uint) (tier uint))
  (let
    (
      (participant tx-sender)
      (node-data (unwrap! (map-get? grid-nodes participant) err-not-registered))
      (node-type (get node-type node-data))
      (credits-required (calculate-credits energy-kwh tier))
      (current-balance (get balance node-data))
      (tx-id (increment-transaction-nonce))
    )
    (asserts! (> energy-kwh u0) err-invalid-amount)
    (asserts! (get is-active node-data) err-node-inactive)
    (asserts! (>= current-balance credits-required) err-insufficient-balance)
    (asserts! (or (is-eq node-type node-type-consumer) (is-eq node-type node-type-prosumer)) err-invalid-node-type)
    
    ;; Update node data
    (map-set grid-nodes participant
      (merge node-data {
        balance: (- current-balance credits-required),
        total-consumed: (+ (get total-consumed node-data) energy-kwh),
        last-transaction-height: stacks-block-height
      })
    )
    
    ;; Record transaction
    (map-set energy-transactions tx-id {
      participant: participant,
      transaction-type: "consumption",
      energy-amount: energy-kwh,
      credit-amount: credits-required,
      block-height: stacks-block-height,
      pricing-tier: tier,
      settled: true
    })
    
    (record-participant-transaction participant tx-id)
    
    ;; Update global stats
    (var-set total-energy-consumed (+ (var-get total-energy-consumed) energy-kwh))
    (var-set total-credits-burned (+ (var-get total-credits-burned) credits-required))
    
    (ok tx-id)
  )
)

(define-public (transfer-credits (recipient principal) (amount uint))
  (let
    (
      (sender tx-sender)
      (sender-data (unwrap! (map-get? grid-nodes sender) err-not-registered))
      (recipient-data (unwrap! (map-get? grid-nodes recipient) err-not-registered))
      (sender-balance (get balance sender-data))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (get is-active sender-data) err-node-inactive)
    (asserts! (get is-active recipient-data) err-node-inactive)
    
    ;; Update sender
    (map-set grid-nodes sender
      (merge sender-data { balance: (- sender-balance amount) })
    )
    
    ;; Update recipient
    (map-set grid-nodes recipient
      (merge recipient-data { balance: (+ (get balance recipient-data) amount) })
    )
    
    (ok true)
  )
)

(define-public (deactivate-node)
  (let
    (
      (participant tx-sender)
      (node-data (unwrap! (map-get? grid-nodes participant) err-not-registered))
    )
    (asserts! (get is-active node-data) err-node-inactive)
    (map-set grid-nodes participant
      (merge node-data { is-active: false })
    )
    (var-set active-nodes (- (var-get active-nodes) u1))
    (ok true)
  )
)

(define-public (reactivate-node)
  (let
    (
      (participant tx-sender)
      (node-data (unwrap! (map-get? grid-nodes participant) err-not-registered))
    )
    (asserts! (not (get is-active node-data)) err-node-inactive)
    (map-set grid-nodes participant
      (merge node-data { is-active: true })
    )
    (var-set active-nodes (+ (var-get active-nodes) u1))
    (ok true)
  )
)

;; Admin Functions
(define-public (set-energy-credit-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-rate u0) err-invalid-rate)
    (var-set energy-credit-rate new-rate)
    (ok true)
  )
)

(define-public (set-minimum-balance (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set minimum-balance new-minimum)
    (ok true)
  )
)

(define-public (set-peak-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-multiplier u0) err-invalid-rate)
    (var-set peak-multiplier new-multiplier)
    (map-set pricing-tiers tier-peak 
      { multiplier: new-multiplier, description: "Peak Hours" }
    )
    (ok true)
  )
)

(define-public (set-off-peak-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-multiplier u0) err-invalid-rate)
    (var-set off-peak-multiplier new-multiplier)
    (map-set pricing-tiers tier-off-peak 
      { multiplier: new-multiplier, description: "Off-Peak Hours" }
    )
    (ok true)
  )
)

(define-public (set-producer-reward-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-rate u100) err-invalid-rate)
    (var-set producer-reward-rate new-rate)
    (ok true)
  )
)

(define-public (set-grid-capacity (new-capacity uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-capacity u0) err-invalid-amount)
    (var-set grid-capacity new-capacity)
    (ok true)
  )
)

(define-public (issue-credits (recipient principal) (amount uint))
  (let
    (
      (node-data (unwrap! (map-get? grid-nodes recipient) err-not-registered))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set grid-nodes recipient
      (merge node-data { balance: (+ (get balance node-data) amount) })
    )
    (var-set total-credits-minted (+ (var-get total-credits-minted) amount))
    (ok true)
  )
)

;; title: microgrid-token-economy
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

