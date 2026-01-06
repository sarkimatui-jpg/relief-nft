;; Relief NFT Badge System
;; A blockchain-based certification platform for humanitarian responders
;; This contract manages the issuance, tracking, and verification of badges for relief workers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-badge-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-recipient (err u104))
(define-constant err-badge-revoked (err u105))
(define-constant err-transfer-restricted (err u106))
(define-constant err-invalid-badge-type (err u107))
(define-constant err-org-not-authorized (err u108))
(define-constant err-profile-not-found (err u109))
(define-constant err-invalid-params (err u110))

;; Badge type constants
(define-constant badge-type-medical u1)
(define-constant badge-type-search-rescue u2)
(define-constant badge-type-logistics u3)
(define-constant badge-type-shelter u4)
(define-constant badge-type-communications u5)
(define-constant badge-type-assessment u6)

;; Data Variables
(define-data-var badge-counter uint u0)
(define-data-var total-organizations uint u0)
(define-data-var total-responders uint u0)
(define-data-var total-badges-issued uint u0)
(define-data-var total-badges-revoked uint u0)

;; Data Maps

;; Badge registry - stores all badge information
(define-map badges
  { badge-id: uint }
  {
    owner: principal,
    badge-type: uint,
    mission-id: (string-ascii 50),
    location: (string-ascii 100),
    issued-by: principal,
    issued-at: uint,
    is-active: bool,
    verification-level: uint,
    metadata-uri: (string-ascii 256)
  }
)

;; Responder profiles - tracks individual responder information
(define-map responder-profiles
  { responder: principal }
  {
    total-badges: uint,
    active-badges: uint,
    medical-badges: uint,
    rescue-badges: uint,
    logistics-badges: uint,
    shelter-badges: uint,
    comms-badges: uint,
    assessment-badges: uint,
    registration-date: uint,
    is-active: bool,
    reputation-score: uint
  }
)

;; Organization authorization registry
(define-map authorized-organizations
  { organization: principal }
  {
    is-authorized: bool,
    organization-name: (string-ascii 100),
    authorized-at: uint,
    total-badges-issued: uint,
    verified: bool
  }
)

;; Badge ownership tracking
(define-map badge-ownership
  { owner: principal, badge-id: uint }
  { owned: bool }
)

;; Responder badge index - for querying badges by responder
(define-map responder-badge-index
  { responder: principal, index: uint }
  { badge-id: uint }
)

;; Badge revocation records
(define-map revocation-records
  { badge-id: uint }
  {
    revoked-by: principal,
    revoked-at: uint,
    reason: (string-ascii 200)
  }
)

;; Organization statistics
(define-map organization-stats
  { organization: principal }
  {
    medical-issued: uint,
    rescue-issued: uint,
    logistics-issued: uint,
    shelter-issued: uint,
    comms-issued: uint,
    assessment-issued: uint
  }
)

;; Private Functions

;; Validate badge type
(define-private (is-valid-badge-type (badge-type uint))
  (or
    (is-eq badge-type badge-type-medical)
    (or
      (is-eq badge-type badge-type-search-rescue)
      (or
        (is-eq badge-type badge-type-logistics)
        (or
          (is-eq badge-type badge-type-shelter)
          (or
            (is-eq badge-type badge-type-communications)
            (is-eq badge-type badge-type-assessment)
          )
        )
      )
    )
  )
)

;; Increment badge counter
(define-private (increment-badge-counter)
  (let ((current-count (var-get badge-counter)))
    (var-set badge-counter (+ current-count u1))
    current-count
  )
)

;; Update responder profile badge counts
(define-private (update-responder-badge-count (responder principal) (badge-type uint) (increment bool))
  (let (
    (profile (default-to
      {
        total-badges: u0,
        active-badges: u0,
        medical-badges: u0,
        rescue-badges: u0,
        logistics-badges: u0,
        shelter-badges: u0,
        comms-badges: u0,
        assessment-badges: u0,
        registration-date: stacks-block-height,
        is-active: true,
        reputation-score: u0
      }
      (map-get? responder-profiles { responder: responder })
    ))
    (change (if increment u1 u0))
  )
    (map-set responder-profiles
      { responder: responder }
      (merge profile {
        total-badges: (if increment (+ (get total-badges profile) u1) (get total-badges profile)),
        active-badges: (if increment (+ (get active-badges profile) u1) (- (get active-badges profile) u1)),
        medical-badges: (if (is-eq badge-type badge-type-medical)
          (if increment (+ (get medical-badges profile) u1) (get medical-badges profile))
          (get medical-badges profile)),
        rescue-badges: (if (is-eq badge-type badge-type-search-rescue)
          (if increment (+ (get rescue-badges profile) u1) (get rescue-badges profile))
          (get rescue-badges profile)),
        logistics-badges: (if (is-eq badge-type badge-type-logistics)
          (if increment (+ (get logistics-badges profile) u1) (get logistics-badges profile))
          (get logistics-badges profile)),
        shelter-badges: (if (is-eq badge-type badge-type-shelter)
          (if increment (+ (get shelter-badges profile) u1) (get shelter-badges profile))
          (get shelter-badges profile)),
        comms-badges: (if (is-eq badge-type badge-type-communications)
          (if increment (+ (get comms-badges profile) u1) (get comms-badges profile))
          (get comms-badges profile)),
        assessment-badges: (if (is-eq badge-type badge-type-assessment)
          (if increment (+ (get assessment-badges profile) u1) (get assessment-badges profile))
          (get assessment-badges profile))
      })
    )
    (ok true)
  )
)

;; Public Functions

;; Add an authorized organization
(define-public (add-authorized-org (organization principal) (org-name (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq organization contract-owner)) err-invalid-params)
    (map-set authorized-organizations
      { organization: organization }
      {
        is-authorized: true,
        organization-name: org-name,
        authorized-at: stacks-block-height,
        total-badges-issued: u0,
        verified: true
      }
    )
    (map-set organization-stats
      { organization: organization }
      {
        medical-issued: u0,
        rescue-issued: u0,
        logistics-issued: u0,
        shelter-issued: u0,
        comms-issued: u0,
        assessment-issued: u0
      }
    )
    (var-set total-organizations (+ (var-get total-organizations) u1))
    (ok true)
  )
)

;; Remove an authorized organization
(define-public (remove-authorized-org (organization principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let (
      (org-info (unwrap! (map-get? authorized-organizations { organization: organization }) err-not-authorized))
    )
      (map-set authorized-organizations
        { organization: organization }
        (merge org-info { is-authorized: false })
      )
      (ok true)
    )
  )
)

;; Mint a new badge
(define-public (mint-badge
  (recipient principal)
  (badge-type uint)
  (mission-id (string-ascii 50))
  (location (string-ascii 100))
  (verification-level uint)
  (metadata-uri (string-ascii 256))
)
  (let (
    (org-info (unwrap! (map-get? authorized-organizations { organization: tx-sender }) err-not-authorized))
    (new-badge-id (+ (var-get badge-counter) u1))
  )
    (asserts! (get is-authorized org-info) err-org-not-authorized)
    (asserts! (not (is-eq recipient contract-owner)) err-invalid-recipient)
    (asserts! (is-valid-badge-type badge-type) err-invalid-badge-type)
    (asserts! (> verification-level u0) err-invalid-params)
    (asserts! (<= verification-level u5) err-invalid-params)
    
    ;; Create the badge
    (map-set badges
      { badge-id: new-badge-id }
      {
        owner: recipient,
        badge-type: badge-type,
        mission-id: mission-id,
        location: location,
        issued-by: tx-sender,
        issued-at: stacks-block-height,
        is-active: true,
        verification-level: verification-level,
        metadata-uri: metadata-uri
      }
    )
    
    ;; Update badge ownership
    (map-set badge-ownership
      { owner: recipient, badge-id: new-badge-id }
      { owned: true }
    )
    
    ;; Update responder profile
    (unwrap-panic (update-responder-badge-count recipient badge-type true))
    
    ;; Update organization statistics
    (let (
      (org-stats (default-to
        {
          medical-issued: u0,
          rescue-issued: u0,
          logistics-issued: u0,
          shelter-issued: u0,
          comms-issued: u0,
          assessment-issued: u0
        }
        (map-get? organization-stats { organization: tx-sender })
      ))
    )
      (map-set organization-stats
        { organization: tx-sender }
        (merge org-stats {
          medical-issued: (if (is-eq badge-type badge-type-medical)
            (+ (get medical-issued org-stats) u1)
            (get medical-issued org-stats)),
          rescue-issued: (if (is-eq badge-type badge-type-search-rescue)
            (+ (get rescue-issued org-stats) u1)
            (get rescue-issued org-stats)),
          logistics-issued: (if (is-eq badge-type badge-type-logistics)
            (+ (get logistics-issued org-stats) u1)
            (get logistics-issued org-stats)),
          shelter-issued: (if (is-eq badge-type badge-type-shelter)
            (+ (get shelter-issued org-stats) u1)
            (get shelter-issued org-stats)),
          comms-issued: (if (is-eq badge-type badge-type-communications)
            (+ (get comms-issued org-stats) u1)
            (get comms-issued org-stats)),
          assessment-issued: (if (is-eq badge-type badge-type-assessment)
            (+ (get assessment-issued org-stats) u1)
            (get assessment-issued org-stats))
        })
      )
    )
    
    ;; Update organization badge count
    (map-set authorized-organizations
      { organization: tx-sender }
      (merge org-info {
        total-badges-issued: (+ (get total-badges-issued org-info) u1)
      })
    )
    
    ;; Increment counters
    (var-set badge-counter new-badge-id)
    (var-set total-badges-issued (+ (var-get total-badges-issued) u1))
    
    (ok new-badge-id)
  )
)

;; Revoke a badge
(define-public (revoke-badge (badge-id uint) (reason (string-ascii 200)))
  (let (
    (badge-info (unwrap! (map-get? badges { badge-id: badge-id }) err-badge-not-found))
    (org-info (unwrap! (map-get? authorized-organizations { organization: tx-sender }) err-not-authorized))
  )
    (asserts! (get is-authorized org-info) err-org-not-authorized)
    (asserts! (is-eq (get issued-by badge-info) tx-sender) err-not-authorized)
    (asserts! (get is-active badge-info) err-badge-revoked)
    
    ;; Update badge status
    (map-set badges
      { badge-id: badge-id }
      (merge badge-info { is-active: false })
    )
    
    ;; Record revocation
    (map-set revocation-records
      { badge-id: badge-id }
      {
        revoked-by: tx-sender,
        revoked-at: stacks-block-height,
        reason: reason
      }
    )
    
    ;; Update responder profile
    (unwrap-panic (update-responder-badge-count (get owner badge-info) (get badge-type badge-info) false))
    
    ;; Increment revocation counter
    (var-set total-badges-revoked (+ (var-get total-badges-revoked) u1))
    
    (ok true)
  )
)

;; Update responder reputation score
(define-public (update-reputation (responder principal) (new-score uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let (
      (profile (unwrap! (map-get? responder-profiles { responder: responder }) err-profile-not-found))
    )
      (map-set responder-profiles
        { responder: responder }
        (merge profile { reputation-score: new-score })
      )
      (ok true)
    )
  )
)

;; Deactivate responder profile
(define-public (deactivate-responder (responder principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let (
      (profile (unwrap! (map-get? responder-profiles { responder: responder }) err-profile-not-found))
    )
      (map-set responder-profiles
        { responder: responder }
        (merge profile { is-active: false })
      )
      (ok true)
    )
  )
)

;; Reactivate responder profile
(define-public (reactivate-responder (responder principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let (
      (profile (unwrap! (map-get? responder-profiles { responder: responder }) err-profile-not-found))
    )
      (map-set responder-profiles
        { responder: responder }
        (merge profile { is-active: true })
      )
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get badge details
(define-read-only (get-badge-details (badge-id uint))
  (ok (unwrap! (map-get? badges { badge-id: badge-id }) err-badge-not-found))
)

;; Get responder profile
(define-read-only (get-responder-profile (responder principal))
  (ok (unwrap! (map-get? responder-profiles { responder: responder }) err-profile-not-found))
)

;; Check organization authorization status
(define-read-only (check-org-authorization (organization principal))
  (match (map-get? authorized-organizations { organization: organization })
    org-info (ok (get is-authorized org-info))
    (ok false)
  )
)

;; Get organization details
(define-read-only (get-organization-info (organization principal))
  (ok (unwrap! (map-get? authorized-organizations { organization: organization }) err-not-authorized))
)

;; Get organization statistics
(define-read-only (get-organization-stats (organization principal))
  (ok (unwrap! (map-get? organization-stats { organization: organization }) err-not-authorized))
)

;; Check if address owns a specific badge
(define-read-only (owns-badge (owner principal) (badge-id uint))
  (match (map-get? badge-ownership { owner: owner, badge-id: badge-id })
    ownership (ok (get owned ownership))
    (ok false)
  )
)

;; Get revocation record
(define-read-only (get-revocation-record (badge-id uint))
  (ok (map-get? revocation-records { badge-id: badge-id }))
)

;; Get total badges issued
(define-read-only (get-total-badges-issued)
  (ok (var-get total-badges-issued))
)

;; Get total badges revoked
(define-read-only (get-total-badges-revoked)
  (ok (var-get total-badges-revoked))
)

;; Get total organizations
(define-read-only (get-total-organizations)
  (ok (var-get total-organizations))
)

;; Get active badge count
(define-read-only (get-active-badges)
  (ok (- (var-get total-badges-issued) (var-get total-badges-revoked)))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Verify badge authenticity
(define-read-only (verify-badge (badge-id uint) (claimed-owner principal))
  (match (map-get? badges { badge-id: badge-id })
    badge-info
      (ok {
        is-valid: (and (is-eq (get owner badge-info) claimed-owner) (get is-active badge-info)),
        owner: (get owner badge-info),
        is-active: (get is-active badge-info),
        badge-type: (get badge-type badge-info),
        issued-by: (get issued-by badge-info)
      })
    (ok {
      is-valid: false,
      owner: claimed-owner,
      is-active: false,
      badge-type: u0,
      issued-by: contract-owner
    })
  )
)

;; Get responder badge count by type
(define-read-only (get-responder-badge-summary (responder principal))
  (match (map-get? responder-profiles { responder: responder })
    profile
      (ok {
        total: (get total-badges profile),
        active: (get active-badges profile),
        medical: (get medical-badges profile),
        rescue: (get rescue-badges profile),
        logistics: (get logistics-badges profile),
        shelter: (get shelter-badges profile),
        communications: (get comms-badges profile),
        assessment: (get assessment-badges profile),
        reputation: (get reputation-score profile)
      })
    err-profile-not-found
  )
)

;; title: relief-badges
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

