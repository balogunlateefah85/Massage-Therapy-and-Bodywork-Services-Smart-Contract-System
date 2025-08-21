;; Client Registry Contract
;; Manages client registration, health histories, and treatment preferences

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-CLIENT-EXISTS (err u201))
(define-constant ERR-CLIENT-NOT-FOUND (err u202))
(define-constant ERR-INVALID-INPUT (err u203))
(define-constant ERR-PRIVACY-VIOLATION (err u204))

;; Data variables
(define-data-var contract-owner principal tx-sender)
(define-data-var next-client-id uint u1)

;; Data maps
(define-map clients
  { client-id: uint }
  {
    principal: principal,
    first-name: (string-ascii 50),
    last-name: (string-ascii 50),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    date-of-birth: uint,
    emergency-contact: (string-ascii 100),
    emergency-phone: (string-ascii 20),
    is-active: bool,
    privacy-level: uint,
    total-sessions: uint,
    created-at: uint
  }
)

(define-map client-health-info
  { client-id: uint }
  {
    medical-conditions: (string-ascii 500),
    medications: (string-ascii 300),
    allergies: (string-ascii 200),
    previous-injuries: (string-ascii 300),
    pain-areas: (string-ascii 200),
    pressure-preference: uint,
    contraindications: (string-ascii 300),
    last-updated: uint
  }
)

(define-map client-preferences
  { client-id: uint }
  {
    preferred-therapist-gender: (string-ascii 10),
    preferred-techniques: (string-ascii 200),
    session-duration-preference: uint,
    music-preference: (string-ascii 50),
    aromatherapy-preference: bool,
    temperature-preference: (string-ascii 20),
    communication-preference: (string-ascii 50),
    last-updated: uint
  }
)

(define-map client-by-principal
  { principal: principal }
  { client-id: uint }
)

;; Private functions
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (can-access-client-data (client-id uint))
  (let
    (
      (client (unwrap! (map-get? clients { client-id: client-id }) false))
    )
    (or
      (is-contract-owner)
      (is-eq tx-sender (get principal client))
    )
  )
)

;; Public functions

;; Register a new client
(define-public (register-client
  (first-name (string-ascii 50))
  (last-name (string-ascii 50))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (date-of-birth uint)
  (emergency-contact (string-ascii 100))
  (emergency-phone (string-ascii 20))
  (privacy-level uint))
  (let
    (
      (client-id (var-get next-client-id))
      ;; replaced get-stacks-block-info? with block-height
      (current-time block-height)
    )
    ;; Check if client already exists
    (asserts! (is-none (map-get? client-by-principal { principal: tx-sender })) ERR-CLIENT-EXISTS)

    ;; Validate privacy level (1-3: 1=public, 2=limited, 3=private)
    (asserts! (and (>= privacy-level u1) (<= privacy-level u3)) ERR-INVALID-INPUT)

    ;; Validate required fields
    (asserts! (> (len first-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len last-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len email) u0) ERR-INVALID-INPUT)

    ;; Create client record
    (map-set clients
      { client-id: client-id }
      {
        principal: tx-sender,
        first-name: first-name,
        last-name: last-name,
        email: email,
        phone: phone,
        date-of-birth: date-of-birth,
        emergency-contact: emergency-contact,
        emergency-phone: emergency-phone,
        is-active: true,
        privacy-level: privacy-level,
        total-sessions: u0,
        created-at: current-time
      }
    )

    ;; Map principal to client ID
    (map-set client-by-principal
      { principal: tx-sender }
      { client-id: client-id }
    )

    ;; Increment next client ID
    (var-set next-client-id (+ client-id u1))

    (ok client-id)
  )
)

;; Update client health information
(define-public (update-health-info
  (medical-conditions (string-ascii 500))
  (medications (string-ascii 300))
  (allergies (string-ascii 200))
  (previous-injuries (string-ascii 300))
  (pain-areas (string-ascii 200))
  (pressure-preference uint)
  (contraindications (string-ascii 300)))
  (let
    (
      (client-data (unwrap! (map-get? client-by-principal { principal: tx-sender }) ERR-CLIENT-NOT-FOUND))
      (client-id (get client-id client-data))
      ;; replaced get-stacks-block-info? with block-height
      (current-time block-height)
    )
    ;; Validate pressure preference (1-5: 1=very light, 5=very firm)
    (asserts! (and (>= pressure-preference u1) (<= pressure-preference u5)) ERR-INVALID-INPUT)

    ;; Update health information
    (map-set client-health-info
      { client-id: client-id }
      {
        medical-conditions: medical-conditions,
        medications: medications,
        allergies: allergies,
        previous-injuries: previous-injuries,
        pain-areas: pain-areas,
        pressure-preference: pressure-preference,
        contraindications: contraindications,
        last-updated: current-time
      }
    )

    (ok true)
  )
)

;; Read-only functions

;; Get client by ID (respects privacy settings)
(define-read-only (get-client (client-id uint))
  (let
    (
      (client (map-get? clients { client-id: client-id }))
    )
    (match client
      client-data
        (if (can-access-client-data client-id)
          (some client-data)
          none)
      none
    )
  )
)

;; Get client health info (only accessible by client or authorized personnel)
(define-read-only (get-client-health-info (client-id uint))
  (if (can-access-client-data client-id)
    (map-get? client-health-info { client-id: client-id })
    none
  )
)

;; Get next client ID
(define-read-only (get-next-client-id)
  (var-get next-client-id)
)
