;; Food Safety Monitor Contract
;; Track food safety metrics from farm to consumer, monitor contamination risks,
;; manage recall procedures, verify quality certifications, and alert consumers to safety issues

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-status (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-batch (err u105))

;; Data structures
(define-map food-batches
  { batch-id: (string-ascii 64) }
  {
    producer: principal,
    product-type: (string-ascii 32),
    production-date: uint,
    expiry-date: uint,
    current-location: (string-ascii 64),
    temperature: uint,
    humidity: uint,
    safety-status: (string-ascii 16),
    certifications: (list 5 (string-ascii 32)),
    contamination-risk: uint,
    last-updated: uint,
    supply-chain-stage: (string-ascii 16)
  }
)

(define-map safety-certifications
  { cert-id: (string-ascii 64) }
  {
    issuer: principal,
    cert-type: (string-ascii 32),
    issue-date: uint,
    expiry-date: uint,
    is-valid: bool,
    batch-id: (string-ascii 64)
  }
)

(define-map recall-notices
  { recall-id: (string-ascii 64) }
  {
    affected-batches: (list 10 (string-ascii 64)),
    reason: (string-ascii 128),
    severity-level: uint,
    issued-date: uint,
    status: (string-ascii 16),
    issuer: principal
  }
)

(define-map consumer-alerts
  { alert-id: (string-ascii 64) }
  {
    batch-id: (string-ascii 64),
    alert-type: (string-ascii 32),
    message: (string-ascii 256),
    severity: uint,
    timestamp: uint,
    acknowledged: bool
  }
)

(define-map authorized-inspectors
  { inspector: principal }
  { authorized: bool, role: (string-ascii 16) }
)

;; Data variables
(define-data-var batch-counter uint u0)
(define-data-var recall-counter uint u0)
(define-data-var alert-counter uint u0)
(define-data-var cert-counter uint u0)

;; Initialize contract
(begin
  (map-set authorized-inspectors { inspector: contract-owner } { authorized: true, role: "admin" })
)

;; Private functions
(define-private (is-authorized (user principal))
  (or 
    (is-eq user contract-owner)
    (default-to false 
      (get authorized (map-get? authorized-inspectors { inspector: user }))
    )
  )
)

(define-private (generate-batch-id (counter uint))
  (concat "BATCH-" (int-to-ascii counter))
)

(define-private (generate-recall-id (counter uint))
  (concat "RECALL-" (int-to-ascii counter))
)

(define-private (generate-alert-id (counter uint))
  (concat "ALERT-" (int-to-ascii counter))
)

(define-private (generate-cert-id (counter uint))
  (concat "CERT-" (int-to-ascii counter))
)

;; Public functions

;; Track new food batch
(define-public (track-batch 
    (product-type (string-ascii 32))
    (production-date uint)
    (expiry-date uint)
    (location (string-ascii 64))
    (temperature uint)
    (humidity uint)
    (certifications (list 5 (string-ascii 32)))
  )
  (let (
    (counter (+ (var-get batch-counter) u1))
    (batch-id (generate-batch-id counter))
  )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (map-set food-batches
      { batch-id: batch-id }
      {
        producer: tx-sender,
        product-type: product-type,
        production-date: production-date,
        expiry-date: expiry-date,
        current-location: location,
        temperature: temperature,
        humidity: humidity,
        safety-status: "safe",
        certifications: certifications,
        contamination-risk: u0,
        last-updated: block-height,
        supply-chain-stage: "production"
      }
    )
    (var-set batch-counter counter)
    (ok batch-id)
  )
)

;; Update safety status during supply chain movement
(define-public (update-safety-status 
    (batch-id (string-ascii 64))
    (new-location (string-ascii 64))
    (temperature uint)
    (humidity uint)
    (stage (string-ascii 16))
  )
  (let (
    (batch-info (unwrap! (map-get? food-batches { batch-id: batch-id }) err-not-found))
  )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (map-set food-batches
      { batch-id: batch-id }
      (merge batch-info {
        current-location: new-location,
        temperature: temperature,
        humidity: humidity,
        last-updated: block-height,
        supply-chain-stage: stage
      })
    )
    (ok true)
  )
)

;; Trigger recall procedures
(define-public (trigger-recall 
    (affected-batches (list 10 (string-ascii 64)))
    (reason (string-ascii 128))
    (severity-level uint)
  )
  (let (
    (counter (+ (var-get recall-counter) u1))
    (recall-id (generate-recall-id counter))
  )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (map-set recall-notices
      { recall-id: recall-id }
      {
        affected-batches: affected-batches,
        reason: reason,
        severity-level: severity-level,
        issued-date: block-height,
        status: "active",
        issuer: tx-sender
      }
    )
    (var-set recall-counter counter)
    (ok recall-id)
  )
)

;; Verify safety certifications
(define-public (verify-certification 
    (batch-id (string-ascii 64))
    (cert-type (string-ascii 32))
    (issue-date uint)
    (expiry-date uint)
  )
  (let (
    (counter (+ (var-get cert-counter) u1))
    (cert-id (generate-cert-id counter))
  )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? food-batches { batch-id: batch-id })) err-invalid-batch)
    (map-set safety-certifications
      { cert-id: cert-id }
      {
        issuer: tx-sender,
        cert-type: cert-type,
        issue-date: issue-date,
        expiry-date: expiry-date,
        is-valid: true,
        batch-id: batch-id
      }
    )
    (var-set cert-counter counter)
    (ok cert-id)
  )
)

;; Alert consumers about safety issues
(define-public (alert-consumers 
    (batch-id (string-ascii 64))
    (alert-type (string-ascii 32))
    (message (string-ascii 256))
    (severity uint)
  )
  (let (
    (counter (+ (var-get alert-counter) u1))
    (alert-id (generate-alert-id counter))
  )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? food-batches { batch-id: batch-id })) err-invalid-batch)
    (map-set consumer-alerts
      { alert-id: alert-id }
      {
        batch-id: batch-id,
        alert-type: alert-type,
        message: message,
        severity: severity,
        timestamp: block-height,
        acknowledged: false
      }
    )
    (var-set alert-counter counter)
    (ok alert-id)
  )
)

;; Update contamination risk level
(define-public (update-contamination-risk 
    (batch-id (string-ascii 64))
    (risk-level uint)
  )
  (let (
    (batch-info (unwrap! (map-get? food-batches { batch-id: batch-id }) err-not-found))
  )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (<= risk-level u10) err-invalid-status)
    (map-set food-batches
      { batch-id: batch-id }
      (merge batch-info {
        contamination-risk: risk-level,
        last-updated: block-height,
        safety-status: (if (> risk-level u5) "high-risk" "safe")
      })
    )
    (ok true)
  )
)

;; Authorize new inspector
(define-public (authorize-inspector (inspector principal) (role (string-ascii 16)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-inspectors { inspector: inspector } { authorized: true, role: role })
    (ok true)
  )
)

;; Revoke inspector authorization
(define-public (revoke-inspector (inspector principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-inspectors { inspector: inspector })
    (ok true)
  )
)

;; Read-only functions

;; Get batch information
(define-read-only (get-batch-info (batch-id (string-ascii 64)))
  (map-get? food-batches { batch-id: batch-id })
)

;; Get recall notice information
(define-read-only (get-recall-info (recall-id (string-ascii 64)))
  (map-get? recall-notices { recall-id: recall-id })
)

;; Get consumer alert information
(define-read-only (get-alert-info (alert-id (string-ascii 64)))
  (map-get? consumer-alerts { alert-id: alert-id })
)

;; Get certification information
(define-read-only (get-certification-info (cert-id (string-ascii 64)))
  (map-get? safety-certifications { cert-id: cert-id })
)

;; Check if user is authorized
(define-read-only (is-inspector-authorized (inspector principal))
  (default-to false 
    (get authorized (map-get? authorized-inspectors { inspector: inspector }))
  )
)

;; Get current counters
(define-read-only (get-counters)
  {
    batches: (var-get batch-counter),
    recalls: (var-get recall-counter),
    alerts: (var-get alert-counter),
    certifications: (var-get cert-counter)
  }
)


;; title: food-safety-monitor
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

