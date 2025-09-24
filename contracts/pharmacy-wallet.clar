;; PharmaX Pharmacy Wallet Contract
;; Manages patient wallet balances and subsidy distributions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_PATIENT_NOT_FOUND (err u103))
(define-constant ERR_PHARMACY_NOT_AUTHORIZED (err u104))
(define-constant ERR_SUBSIDY_LIMIT_EXCEEDED (err u105))
(define-constant ERR_PAYMENT_FAILED (err u106))
(define-constant ERR_ALREADY_REGISTERED (err u107))

;; Data Variables
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var total-subsidies-distributed uint u0)
(define-data-var emergency-pause bool false)

;; Data Maps

;; Patient wallet balances and information
(define-map patient-wallets 
    { patient: principal }
    { 
        balance: uint,
        subsidy-limit: uint,
        used-subsidy: uint,
        registration-block: uint,
        is-active: bool
    }
)

;; Authorized pharmacies
(define-map authorized-pharmacies 
    { pharmacy: principal }
    { 
        is-authorized: bool,
        registration-block: uint,
        total-transactions: uint,
        total-volume: uint
    }
)

;; Transaction records
(define-map transactions 
    { tx-id: uint }
    {
        patient: principal,
        pharmacy: principal,
        amount: uint,
        subsidy-used: uint,
        block-height: uint,
        tx-type: (string-ascii 20)
    }
)

;; Subsidy allocations by healthcare providers
(define-map subsidy-allocations
    { provider: principal, patient: principal }
    {
        allocated-amount: uint,
        remaining-amount: uint,
        allocation-block: uint
    }
)

;; Transaction counter
(define-data-var next-tx-id uint u1)

;; Read-only functions

;; Get patient wallet information
(define-read-only (get-patient-wallet (patient principal))
    (map-get? patient-wallets { patient: patient })
)

;; Get pharmacy authorization status
(define-read-only (get-pharmacy-status (pharmacy principal))
    (map-get? authorized-pharmacies { pharmacy: pharmacy })
)

;; Get transaction details
(define-read-only (get-transaction (tx-id uint))
    (map-get? transactions { tx-id: tx-id })
)

;; Check if patient is eligible for subsidy
(define-read-only (is-eligible-for-subsidy (patient principal) (amount uint))
    (match (map-get? patient-wallets { patient: patient })
        wallet-info 
            (let 
                (
                    (remaining-limit (- (get subsidy-limit wallet-info) (get used-subsidy wallet-info)))
                )
                (and 
                    (get is-active wallet-info)
                    (>= remaining-limit amount)
                    (not (var-get emergency-pause))
                )
            )
        false
    )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-subsidies: (var-get total-subsidies-distributed),
        next-tx-id: (var-get next-tx-id),
        emergency-pause: (var-get emergency-pause),
        contract-owner: (var-get contract-owner)
    }
)

;; Public functions

;; Register a new patient wallet
(define-public (register-patient (patient principal) (initial-subsidy-limit uint))
    (let 
        (
            (existing-wallet (map-get? patient-wallets { patient: patient }))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (asserts! (is-none existing-wallet) ERR_ALREADY_REGISTERED)
        (asserts! (> initial-subsidy-limit u0) ERR_INVALID_AMOUNT)
        
        (map-set patient-wallets 
            { patient: patient }
            {
                balance: u0,
                subsidy-limit: initial-subsidy-limit,
                used-subsidy: u0,
                registration-block: stacks-block-height,
                is-active: true
            }
        )
        (ok true)
    )
)

;; Authorize pharmacy to participate in the system
(define-public (authorize-pharmacy (pharmacy principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (map-set authorized-pharmacies
            { pharmacy: pharmacy }
            {
                is-authorized: true,
                registration-block: stacks-block-height,
                total-transactions: u0,
                total-volume: u0
            }
        )
        (ok true)
    )
)

;; Add funds to patient wallet (subsidy distribution)
(define-public (distribute-subsidy (patient principal) (amount uint))
    (let 
        (
            (wallet-info (unwrap! (map-get? patient-wallets { patient: patient }) ERR_PATIENT_NOT_FOUND))
            (new-balance (+ (get balance wallet-info) amount))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (get is-active wallet-info) ERR_PATIENT_NOT_FOUND)
        (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
        
        (map-set patient-wallets 
            { patient: patient }
            (merge wallet-info { balance: new-balance })
        )
        
        (var-set total-subsidies-distributed (+ (var-get total-subsidies-distributed) amount))
        (ok new-balance)
    )
)

;; Process prescription payment
(define-public (process-payment (patient principal) (amount uint) (subsidy-amount uint))
    (let 
        (
            (wallet-info (unwrap! (map-get? patient-wallets { patient: patient }) ERR_PATIENT_NOT_FOUND))
            (pharmacy-info (unwrap! (map-get? authorized-pharmacies { pharmacy: tx-sender }) ERR_PHARMACY_NOT_AUTHORIZED))
            (patient-payment (- amount subsidy-amount))
            (new-balance (- (get balance wallet-info) patient-payment))
            (new-used-subsidy (+ (get used-subsidy wallet-info) subsidy-amount))
            (tx-id (var-get next-tx-id))
        )
        (asserts! (get is-authorized pharmacy-info) ERR_PHARMACY_NOT_AUTHORIZED)
        (asserts! (get is-active wallet-info) ERR_PATIENT_NOT_FOUND)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= patient-payment (get balance wallet-info)) ERR_INSUFFICIENT_BALANCE)
        (asserts! (<= new-used-subsidy (get subsidy-limit wallet-info)) ERR_SUBSIDY_LIMIT_EXCEEDED)
        (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
        
        ;; Update patient wallet
        (map-set patient-wallets 
            { patient: patient }
            (merge wallet-info 
                { 
                    balance: new-balance,
                    used-subsidy: new-used-subsidy
                }
            )
        )
        
        ;; Update pharmacy stats
        (map-set authorized-pharmacies
            { pharmacy: tx-sender }
            (merge pharmacy-info
                {
                    total-transactions: (+ (get total-transactions pharmacy-info) u1),
                    total-volume: (+ (get total-volume pharmacy-info) amount)
                }
            )
        )
        
        ;; Record transaction
        (map-set transactions
            { tx-id: tx-id }
            {
                patient: patient,
                pharmacy: tx-sender,
                amount: amount,
                subsidy-used: subsidy-amount,
                block-height: stacks-block-height,
                tx-type: "prescription"
            }
        )
        
        (var-set next-tx-id (+ tx-id u1))
        (ok tx-id)
    )
)

;; Process refund
(define-public (process-refund (patient principal) (original-tx-id uint))
    (let 
        (
            (wallet-info (unwrap! (map-get? patient-wallets { patient: patient }) ERR_PATIENT_NOT_FOUND))
            (original-tx (unwrap! (map-get? transactions { tx-id: original-tx-id }) ERR_PAYMENT_FAILED))
            (pharmacy-info (unwrap! (map-get? authorized-pharmacies { pharmacy: tx-sender }) ERR_PHARMACY_NOT_AUTHORIZED))
            (refund-amount (- (get amount original-tx) (get subsidy-used original-tx)))
            (new-balance (+ (get balance wallet-info) refund-amount))
            (new-used-subsidy (- (get used-subsidy wallet-info) (get subsidy-used original-tx)))
            (tx-id (var-get next-tx-id))
        )
        (asserts! (is-eq (get pharmacy original-tx) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get patient original-tx) patient) ERR_UNAUTHORIZED)
        (asserts! (get is-authorized pharmacy-info) ERR_PHARMACY_NOT_AUTHORIZED)
        
        ;; Update patient wallet
        (map-set patient-wallets 
            { patient: patient }
            (merge wallet-info 
                { 
                    balance: new-balance,
                    used-subsidy: new-used-subsidy
                }
            )
        )
        
        ;; Record refund transaction
        (map-set transactions
            { tx-id: tx-id }
            {
                patient: patient,
                pharmacy: tx-sender,
                amount: refund-amount,
                subsidy-used: (get subsidy-used original-tx),
                block-height: stacks-block-height,
                tx-type: "refund"
            }
        )
        
        (var-set next-tx-id (+ tx-id u1))
        (ok tx-id)
    )
)

;; Emergency pause function
(define-public (toggle-emergency-pause)
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (var-set emergency-pause (not (var-get emergency-pause)))
        (ok (var-get emergency-pause))
    )
)

;; Update patient subsidy limit
(define-public (update-subsidy-limit (patient principal) (new-limit uint))
    (let 
        (
            (wallet-info (unwrap! (map-get? patient-wallets { patient: patient }) ERR_PATIENT_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (asserts! (> new-limit u0) ERR_INVALID_AMOUNT)
        
        (map-set patient-wallets 
            { patient: patient }
            (merge wallet-info { subsidy-limit: new-limit })
        )
        (ok new-limit)
    )
)

;; title: pharmacy-wallet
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

