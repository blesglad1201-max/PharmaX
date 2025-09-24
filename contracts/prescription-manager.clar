;; PharmaX Prescription Manager Contract
;; Manages prescription records and medication inventory

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_PRESCRIPTION_NOT_FOUND (err u201))
(define-constant ERR_INVALID_PRESCRIPTION (err u202))
(define-constant ERR_PRESCRIPTION_EXPIRED (err u203))
(define-constant ERR_PRESCRIPTION_ALREADY_FILLED (err u204))
(define-constant ERR_INSUFFICIENT_INVENTORY (err u205))
(define-constant ERR_INVALID_DOSAGE (err u206))
(define-constant ERR_PROVIDER_NOT_AUTHORIZED (err u207))
(define-constant ERR_MEDICATION_NOT_FOUND (err u208))

;; Data Variables
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var next-prescription-id uint u1)
(define-data-var total-prescriptions-issued uint u0)
(define-data-var emergency-suspend bool false)

;; Data Maps

;; Prescription records
(define-map prescriptions
    { prescription-id: uint }
    {
        patient: principal,
        provider: principal,
        medication-id: uint,
        dosage: uint,
        quantity: uint,
        refills-authorized: uint,
        refills-used: uint,
        issue-date: uint,
        expiry-date: uint,
        is-active: bool,
        notes: (string-ascii 200)
    }
)

;; Medication inventory and information
(define-map medications
    { medication-id: uint }
    {
        name: (string-ascii 100),
        manufacturer: (string-ascii 100),
        strength: uint,
        unit: (string-ascii 20),
        inventory-count: uint,
        price-per-unit: uint,
        requires-authorization: bool,
        is-controlled: bool
    }
)

;; Authorized healthcare providers
(define-map authorized-providers
    { provider: principal }
    {
        is-authorized: bool,
        license-number: (string-ascii 50),
        registration-date: uint,
        prescriptions-issued: uint,
        specialty: (string-ascii 50)
    }
)

;; Prescription fulfillment records
(define-map fulfillment-records
    { fulfillment-id: uint }
    {
        prescription-id: uint,
        pharmacy: principal,
        quantity-dispensed: uint,
        fulfillment-date: uint,
        batch-number: (string-ascii 50),
        pharmacist: principal
    }
)

;; Patient prescription history
(define-map patient-prescriptions
    { patient: principal, medication-id: uint }
    {
        last-prescription-date: uint,
        total-prescriptions: uint,
        last-prescription-id: uint,
        allergic-reaction: bool
    }
)

;; Fulfillment counter
(define-data-var next-fulfillment-id uint u1)
(define-data-var next-medication-id uint u1)

;; Read-only functions

;; Get prescription details
(define-read-only (get-prescription (prescription-id uint))
    (map-get? prescriptions { prescription-id: prescription-id })
)

;; Get medication information
(define-read-only (get-medication (medication-id uint))
    (map-get? medications { medication-id: medication-id })
)

;; Get provider authorization status
(define-read-only (get-provider-status (provider principal))
    (map-get? authorized-providers { provider: provider })
)

;; Check if prescription is valid and can be filled
(define-read-only (is-prescription-valid (prescription-id uint))
    (match (map-get? prescriptions { prescription-id: prescription-id })
        prescription-info
            (let
                (
                    (refills-remaining (- (get refills-authorized prescription-info) (get refills-used prescription-info)))
                )
                (and
                    (get is-active prescription-info)
                    (> (get expiry-date prescription-info) stacks-block-height)
                    (> refills-remaining u0)
                    (not (var-get emergency-suspend))
                )
            )
        false
    )
)

;; Get patient's prescription history for a medication
(define-read-only (get-patient-medication-history (patient principal) (medication-id uint))
    (map-get? patient-prescriptions { patient: patient, medication-id: medication-id })
)

;; Get fulfillment record
(define-read-only (get-fulfillment-record (fulfillment-id uint))
    (map-get? fulfillment-records { fulfillment-id: fulfillment-id })
)

;; Check medication availability
(define-read-only (is-medication-available (medication-id uint) (quantity uint))
    (match (map-get? medications { medication-id: medication-id })
        medication-info
            (>= (get inventory-count medication-info) quantity)
        false
    )
)

;; Get contract statistics
(define-read-only (get-manager-stats)
    {
        total-prescriptions: (var-get total-prescriptions-issued),
        next-prescription-id: (var-get next-prescription-id),
        next-fulfillment-id: (var-get next-fulfillment-id),
        emergency-suspend: (var-get emergency-suspend)
    }
)

;; Public functions

;; Authorize healthcare provider
(define-public (authorize-provider (provider principal) (license-number (string-ascii 50)) (specialty (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (map-set authorized-providers
            { provider: provider }
            {
                is-authorized: true,
                license-number: license-number,
                registration-date: stacks-block-height,
                prescriptions-issued: u0,
                specialty: specialty
            }
        )
        (ok true)
    )
)

;; Add medication to inventory
(define-public (add-medication (name (string-ascii 100)) (manufacturer (string-ascii 100)) (strength uint) (unit (string-ascii 20)) (initial-inventory uint) (price uint) (requires-auth bool) (controlled bool))
    (let
        (
            (medication-id (var-get next-medication-id))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (asserts! (> strength u0) ERR_INVALID_DOSAGE)
        (asserts! (> price u0) ERR_INVALID_PRESCRIPTION)
        
        (map-set medications
            { medication-id: medication-id }
            {
                name: name,
                manufacturer: manufacturer,
                strength: strength,
                unit: unit,
                inventory-count: initial-inventory,
                price-per-unit: price,
                requires-authorization: requires-auth,
                is-controlled: controlled
            }
        )
        
        (var-set next-medication-id (+ medication-id u1))
        (ok medication-id)
    )
)

;; Issue prescription
(define-public (issue-prescription (patient principal) (medication-id uint) (dosage uint) (quantity uint) (refills uint) (expiry-blocks uint) (notes (string-ascii 200)))
    (let
        (
            (prescription-id (var-get next-prescription-id))
            (provider-info (unwrap! (map-get? authorized-providers { provider: tx-sender }) ERR_PROVIDER_NOT_AUTHORIZED))
            (medication-info (unwrap! (map-get? medications { medication-id: medication-id }) ERR_MEDICATION_NOT_FOUND))
            (expiry-date (+ stacks-block-height expiry-blocks))
        )
        (asserts! (get is-authorized provider-info) ERR_PROVIDER_NOT_AUTHORIZED)
        (asserts! (> dosage u0) ERR_INVALID_DOSAGE)
        (asserts! (> quantity u0) ERR_INVALID_PRESCRIPTION)
        (asserts! (> expiry-blocks u0) ERR_INVALID_PRESCRIPTION)
        (asserts! (not (var-get emergency-suspend)) ERR_UNAUTHORIZED)
        
        ;; Create prescription record
        (map-set prescriptions
            { prescription-id: prescription-id }
            {
                patient: patient,
                provider: tx-sender,
                medication-id: medication-id,
                dosage: dosage,
                quantity: quantity,
                refills-authorized: refills,
                refills-used: u0,
                issue-date: stacks-block-height,
                expiry-date: expiry-date,
                is-active: true,
                notes: notes
            }
        )
        
        ;; Update provider stats
        (map-set authorized-providers
            { provider: tx-sender }
            (merge provider-info
                {
                    prescriptions-issued: (+ (get prescriptions-issued provider-info) u1)
                }
            )
        )
        
        ;; Update patient history
        (let
            (
                (existing-history (default-to 
                    { last-prescription-date: u0, total-prescriptions: u0, last-prescription-id: u0, allergic-reaction: false }
                    (map-get? patient-prescriptions { patient: patient, medication-id: medication-id })
                ))
            )
            (map-set patient-prescriptions
                { patient: patient, medication-id: medication-id }
                (merge existing-history
                    {
                        last-prescription-date: stacks-block-height,
                        total-prescriptions: (+ (get total-prescriptions existing-history) u1),
                        last-prescription-id: prescription-id
                    }
                )
            )
        )
        
        (var-set next-prescription-id (+ prescription-id u1))
        (var-set total-prescriptions-issued (+ (var-get total-prescriptions-issued) u1))
        (ok prescription-id)
    )
)

;; Fill prescription
(define-public (fill-prescription (prescription-id uint) (quantity-to-dispense uint) (batch-number (string-ascii 50)) (pharmacist principal))
    (let
        (
            (prescription-info (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) ERR_PRESCRIPTION_NOT_FOUND))
            (medication-info (unwrap! (map-get? medications { medication-id: (get medication-id prescription-info) }) ERR_MEDICATION_NOT_FOUND))
            (fulfillment-id (var-get next-fulfillment-id))
            (new-refills-used (+ (get refills-used prescription-info) u1))
            (new-inventory (- (get inventory-count medication-info) quantity-to-dispense))
        )
        (asserts! (is-prescription-valid prescription-id) ERR_PRESCRIPTION_EXPIRED)
        (asserts! (>= (get quantity prescription-info) quantity-to-dispense) ERR_INVALID_PRESCRIPTION)
        (asserts! (>= (get inventory-count medication-info) quantity-to-dispense) ERR_INSUFFICIENT_INVENTORY)
        (asserts! (not (var-get emergency-suspend)) ERR_UNAUTHORIZED)
        
        ;; Update prescription refills
        (map-set prescriptions
            { prescription-id: prescription-id }
            (merge prescription-info { refills-used: new-refills-used })
        )
        
        ;; Update medication inventory
        (map-set medications
            { medication-id: (get medication-id prescription-info) }
            (merge medication-info { inventory-count: new-inventory })
        )
        
        ;; Record fulfillment
        (map-set fulfillment-records
            { fulfillment-id: fulfillment-id }
            {
                prescription-id: prescription-id,
                pharmacy: tx-sender,
                quantity-dispensed: quantity-to-dispense,
                fulfillment-date: stacks-block-height,
                batch-number: batch-number,
                pharmacist: pharmacist
            }
        )
        
        (var-set next-fulfillment-id (+ fulfillment-id u1))
        (ok fulfillment-id)
    )
)

;; Update medication inventory
(define-public (restock-medication (medication-id uint) (additional-quantity uint))
    (let
        (
            (medication-info (unwrap! (map-get? medications { medication-id: medication-id }) ERR_MEDICATION_NOT_FOUND))
            (new-inventory (+ (get inventory-count medication-info) additional-quantity))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (asserts! (> additional-quantity u0) ERR_INVALID_PRESCRIPTION)
        
        (map-set medications
            { medication-id: medication-id }
            (merge medication-info { inventory-count: new-inventory })
        )
        (ok new-inventory)
    )
)

;; Cancel prescription
(define-public (cancel-prescription (prescription-id uint))
    (let
        (
            (prescription-info (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) ERR_PRESCRIPTION_NOT_FOUND))
        )
        (asserts! (or (is-eq tx-sender (get provider prescription-info)) (is-eq tx-sender (var-get contract-owner))) ERR_UNAUTHORIZED)
        
        (map-set prescriptions
            { prescription-id: prescription-id }
            (merge prescription-info { is-active: false })
        )
        (ok true)
    )
)

;; Emergency suspend operations
(define-public (toggle-emergency-suspend)
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
        (var-set emergency-suspend (not (var-get emergency-suspend)))
        (ok (var-get emergency-suspend))
    )
)

