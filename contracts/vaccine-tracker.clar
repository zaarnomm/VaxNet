;; VaxNet - Blockchain Vaccine Tracker Smart Contract
;; A comprehensive vaccine tracking system for global immunization records

;; ===================================
;; CONSTANTS AND ERROR CODES
;; ===================================

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROVIDER-NOT-FOUND (err u101))
(define-constant ERR-PROVIDER-INACTIVE (err u102))
(define-constant ERR-VACCINE-NOT-FOUND (err u103))
(define-constant ERR-INVALID-PATIENT (err u104))
(define-constant ERR-RECORD-NOT-FOUND (err u105))
(define-constant ERR-CONTRACT-PAUSED (err u106))
(define-constant ERR-INVALID-INPUT (err u107))
(define-constant ERR-DUPLICATE-RECORD (err u108))
(define-constant ERR-BATCH-EXPIRED (err u109))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u110))

;; ===================================
;; DATA VARIABLES
;; ===================================

(define-data-var contract-paused bool false)
(define-data-var next-provider-id uint u1)
(define-data-var next-vaccine-id uint u1)
(define-data-var next-record-id uint u1)
(define-data-var admin-fee uint u1000) ;; Fee in microSTX
(define-data-var min-provider-stake uint u10000) ;; Minimum stake for providers

;; ===================================
;; DATA MAPS
;; ===================================

;; Healthcare Provider Registry
(define-map providers
  { provider-id: uint }
  {
    address: principal,
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    location: (string-ascii 100),
    active: bool,
    registration-date: uint,
    stake-amount: uint,
    vaccinations-recorded: uint
  }
)

;; Provider lookup by address
(define-map provider-addresses
  { address: principal }
  { provider-id: uint }
)

;; Vaccine Type Registry
(define-map vaccines
  { vaccine-id: uint }
  {
    name: (string-ascii 50),
    manufacturer: (string-ascii 50),
    disease-target: (string-ascii 50),
    doses-required: uint,
    interval-days: uint,
    efficacy-rate: uint, ;; Percentage * 100 (e.g., 9500 = 95%)
    side-effects: (string-ascii 200),
    active: bool,
    approval-date: uint
  }
)

;; Vaccination Records
(define-map vaccination-records
  { record-id: uint }
  {
    patient-hash: (buff 32), ;; SHA256 hash of patient identifier
    provider-id: uint,
    vaccine-id: uint,
    batch-number: (string-ascii 30),
    dose-number: uint,
    vaccination-date: uint,
    expiration-date: uint,
    location: (string-ascii 100),
    notes: (string-ascii 200),
    verified: bool,
    status: (string-ascii 20) ;; "completed", "adverse", "cancelled"
  }
)

;; Patient Vaccination History (patient-hash -> list of record-ids)
(define-map patient-records
  { patient-hash: (buff 32) }
  { record-ids: (list 50 uint) }
)

;; Batch Information for vaccine lots
(define-map vaccine-batches
  { batch-number: (string-ascii 30) }
  {
    vaccine-id: uint,
    manufacturer-id: uint,
    production-date: uint,
    expiration-date: uint,
    quantity: uint,
    storage-temp: int, ;; Temperature in celsius * 10
    quality-status: (string-ascii 20)
  }
)

;; ===================================
;; ADMINISTRATIVE FUNCTIONS
;; ===================================

;; Pause/unpause contract for emergency situations
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Update admin settings
(define-public (update-admin-settings (new-fee uint) (new-stake uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (var-set admin-fee new-fee)
    (var-set min-provider-stake new-stake)
    (ok true)
  )
)

;; ===================================
;; PROVIDER MANAGEMENT FUNCTIONS
;; ===================================

;; Register a new healthcare provider
(define-public (register-provider 
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (location (string-ascii 100))
  )
  (let
    (
      (provider-id (var-get next-provider-id))
      (stake-amount (var-get min-provider-stake))
    )
    (begin
      (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (> (len name) u0) ERR-INVALID-INPUT)
      (asserts! (> (len license-number) u0) ERR-INVALID-INPUT)
      (asserts! (is-none (map-get? provider-addresses { address: tx-sender })) ERR-DUPLICATE-RECORD)
      
      ;; Store provider information
      (map-set providers
        { provider-id: provider-id }
        {
          address: tx-sender,
          name: name,
          license-number: license-number,
          location: location,
          active: true,
          registration-date: stacks-block-height,
          stake-amount: stake-amount,
          vaccinations-recorded: u0
        }
      )
      
      ;; Create address lookup
      (map-set provider-addresses
        { address: tx-sender }
        { provider-id: provider-id }
      )
      
      ;; Increment next provider ID
      (var-set next-provider-id (+ provider-id u1))
      
      (ok provider-id)
    )
  )
)

;; Deactivate a healthcare provider
(define-public (deactivate-provider (provider-id uint))
  (let
    (
      (provider (unwrap! (map-get? providers { provider-id: provider-id }) ERR-PROVIDER-NOT-FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
      (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
      
      (map-set providers
        { provider-id: provider-id }
        (merge provider { active: false })
      )
      
      (ok true)
    )
  )
)

;; Get provider information
(define-read-only (get-provider-info (provider-id uint))
  (map-get? providers { provider-id: provider-id })
)

;; Get provider by address
(define-read-only (get-provider-by-address (address principal))
  (match (map-get? provider-addresses { address: address })
    provider-ref (map-get? providers { provider-id: (get provider-id provider-ref) })
    none
  )
)

;; ===================================
;; VACCINE MANAGEMENT FUNCTIONS
;; ===================================

;; Add a new vaccine type
(define-public (add-vaccine-type
    (name (string-ascii 50))
    (manufacturer (string-ascii 50))
    (disease-target (string-ascii 50))
    (doses-required uint)
    (interval-days uint)
    (efficacy-rate uint)
    (side-effects (string-ascii 200))
  )
  (let
    (
      (vaccine-id (var-get next-vaccine-id))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
      (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (> (len name) u0) ERR-INVALID-INPUT)
      (asserts! (> doses-required u0) ERR-INVALID-INPUT)
      (asserts! (<= efficacy-rate u10000) ERR-INVALID-INPUT)
      
      (map-set vaccines
        { vaccine-id: vaccine-id }
        {
          name: name,
          manufacturer: manufacturer,
          disease-target: disease-target,
          doses-required: doses-required,
          interval-days: interval-days,
          efficacy-rate: efficacy-rate,
          side-effects: side-effects,
          active: true,
          approval-date: stacks-block-height
        }
      )
      
      (var-set next-vaccine-id (+ vaccine-id u1))
      
      (ok vaccine-id)
    )
  )
)

;; Update vaccine information
(define-public (update-vaccine-info
    (vaccine-id uint)
    (efficacy-rate uint)
    (side-effects (string-ascii 200))
    (active bool)
  )
  (let
    (
      (vaccine (unwrap! (map-get? vaccines { vaccine-id: vaccine-id }) ERR-VACCINE-NOT-FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
      (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (<= efficacy-rate u10000) ERR-INVALID-INPUT)
      
      (map-set vaccines
        { vaccine-id: vaccine-id }
        (merge vaccine {
          efficacy-rate: efficacy-rate,
          side-effects: side-effects,
          active: active
        })
      )
      
      (ok true)
    )
  )
)

;; Get vaccine information
(define-read-only (get-vaccine-info (vaccine-id uint))
  (map-get? vaccines { vaccine-id: vaccine-id })
)

;; ===================================
;; VACCINATION RECORD FUNCTIONS
;; ===================================

;; Record a new vaccination
(define-public (record-vaccination
    (patient-hash (buff 32))
    (vaccine-id uint)
    (batch-number (string-ascii 30))
    (dose-number uint)
    (vaccination-date uint)
    (expiration-date uint)
    (location (string-ascii 100))
    (notes (string-ascii 200))
  )
  (let
    (
      (provider-ref (unwrap! (map-get? provider-addresses { address: tx-sender }) ERR-UNAUTHORIZED))
      (provider-id (get provider-id provider-ref))
      (provider (unwrap! (map-get? providers { provider-id: provider-id }) ERR-PROVIDER-NOT-FOUND))
      (vaccine (unwrap! (map-get? vaccines { vaccine-id: vaccine-id }) ERR-VACCINE-NOT-FOUND))
      (record-id (var-get next-record-id))
    )
    (begin
      (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (get active provider) ERR-PROVIDER-INACTIVE)
      (asserts! (get active vaccine) ERR-VACCINE-NOT-FOUND)
      (asserts! (> dose-number u0) ERR-INVALID-INPUT)
      (asserts! (<= dose-number (get doses-required vaccine)) ERR-INVALID-INPUT)
      (asserts! (> (len batch-number) u0) ERR-INVALID-INPUT)
      
      ;; Create vaccination record
      (map-set vaccination-records
        { record-id: record-id }
        {
          patient-hash: patient-hash,
          provider-id: provider-id,
          vaccine-id: vaccine-id,
          batch-number: batch-number,
          dose-number: dose-number,
          vaccination-date: vaccination-date,
          expiration-date: expiration-date,
          location: location,
          notes: notes,
          verified: true,
          status: "completed"
        }
      )
      
      ;; Update patient records
      (match (map-get? patient-records { patient-hash: patient-hash })
        existing-records
        (map-set patient-records
          { patient-hash: patient-hash }
          { record-ids: (unwrap! (as-max-len? (append (get record-ids existing-records) record-id) u50) ERR-INVALID-INPUT) }
        )
        ;; First record for this patient
        (map-set patient-records
          { patient-hash: patient-hash }
          { record-ids: (list record-id) }
        )
      )
      
      ;; Update provider statistics
      (map-set providers
        { provider-id: provider-id }
        (merge provider { vaccinations-recorded: (+ (get vaccinations-recorded provider) u1) })
      )
      
      (var-set next-record-id (+ record-id u1))
      
      (ok record-id)
    )
  )
)

;; Update vaccination status (for adverse events, etc.)
(define-public (update-vaccination-status
    (record-id uint)
    (new-status (string-ascii 20))
    (notes (string-ascii 200))
  )
  (let
    (
      (record (unwrap! (map-get? vaccination-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
      (provider-ref (unwrap! (map-get? provider-addresses { address: tx-sender }) ERR-UNAUTHORIZED))
      (provider-id (get provider-id provider-ref))
    )
    (begin
      (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (is-eq (get provider-id record) provider-id) ERR-INSUFFICIENT-PERMISSIONS)
      
      (map-set vaccination-records
        { record-id: record-id }
        (merge record {
          status: new-status,
          notes: notes
        })
      )
      
      (ok true)
    )
  )
)

;; Verify a vaccination record
(define-read-only (verify-vaccination (record-id uint))
  (map-get? vaccination-records { record-id: record-id })
)

;; Get patient vaccination history
(define-read-only (get-patient-vaccinations (patient-hash (buff 32)))
  (map-get? patient-records { patient-hash: patient-hash })
)

;; Get vaccination record details
(define-read-only (get-vaccination-record (record-id uint))
  (map-get? vaccination-records { record-id: record-id })
)

;; ===================================
;; BATCH MANAGEMENT FUNCTIONS
;; ===================================

;; Add vaccine batch information
(define-public (add-vaccine-batch
    (batch-number (string-ascii 30))
    (vaccine-id uint)
    (manufacturer-id uint)
    (production-date uint)
    (expiration-date uint)
    (quantity uint)
    (storage-temp int)
  )
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (> quantity u0) ERR-INVALID-INPUT)
    (asserts! (< production-date expiration-date) ERR-INVALID-INPUT)
    
    (map-set vaccine-batches
      { batch-number: batch-number }
      {
        vaccine-id: vaccine-id,
        manufacturer-id: manufacturer-id,
        production-date: production-date,
        expiration-date: expiration-date,
        quantity: quantity,
        storage-temp: storage-temp,
        quality-status: "approved"
      }
    )
    
    (ok true)
  )
)

;; Get batch information
(define-read-only (get-batch-info (batch-number (string-ascii 30)))
  (map-get? vaccine-batches { batch-number: batch-number })
)

;; ===================================
;; UTILITY AND QUERY FUNCTIONS
;; ===================================

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    next-provider-id: (var-get next-provider-id),
    next-vaccine-id: (var-get next-vaccine-id),
    next-record-id: (var-get next-record-id),
    admin-fee: (var-get admin-fee),
    min-provider-stake: (var-get min-provider-stake),
    contract-paused: (var-get contract-paused)
  }
)

;; Validate patient hash format
(define-private (is-valid-patient-hash (patient-hash (buff 32)))
  (is-eq (len patient-hash) u32)
)

;; Calculate vaccination completeness for a patient
(define-read-only (get-vaccination-completeness (patient-hash (buff 32)) (vaccine-id uint))
  (let
    (
      (patient-records-data (map-get? patient-records { patient-hash: patient-hash }))
      (vaccine-info (map-get? vaccines { vaccine-id: vaccine-id }))
    )
    (match patient-records-data
      records
      (match vaccine-info
        vaccine
        (let
          (
            (required-doses (get doses-required vaccine))
            (completed-doses (fold count-completed-doses (get record-ids records) { vaccine-id: vaccine-id, count: u0 }))
          )
          (some {
            required-doses: required-doses,
            completed-doses: (get count completed-doses),
            is-complete: (>= (get count completed-doses) required-doses)
          })
        )
        none
      )
      none
    )
  )
)

;; Helper function to count completed doses
(define-private (count-completed-doses (record-id uint) (acc { vaccine-id: uint, count: uint }))
  (match (map-get? vaccination-records { record-id: record-id })
    record
    (if (and 
          (is-eq (get vaccine-id record) (get vaccine-id acc))
          (is-eq (get status record) "completed")
        )
      { vaccine-id: (get vaccine-id acc), count: (+ (get count acc) u1) }
      acc
    )
    acc
  )
)

;; title: vaccine-tracker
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

