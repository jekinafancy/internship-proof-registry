;; Internship Proof Registry Smart Contract
;; Enables transparent verification of intern performance through blockchain records

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-program-inactive (err u104))
(define-constant err-not-enrolled (err u105))
(define-constant err-already-completed (err u106))
(define-constant err-not-employer (err u107))
(define-constant err-invalid-rating (err u108))
(define-constant err-program-not-started (err u109))
(define-constant err-already-certified (err u110))

;; Data Variables
(define-data-var employer-id-nonce uint u0)
(define-data-var program-id-nonce uint u0)
(define-data-var enrollment-id-nonce uint u0)
(define-data-var log-id-nonce uint u0)
(define-data-var certificate-id-nonce uint u0)

;; Data Maps

;; Employer registry
(define-map employers
  principal
  {
    employer-id: uint,
    company-name: (string-ascii 100),
    registration-block: uint,
    verified: bool,
    total-programs: uint,
    active: bool
  }
)

;; Internship programs
(define-map programs
  uint
  {
    program-id: uint,
    employer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    duration-weeks: uint,
    required-skills: (string-ascii 200),
    created-block: uint,
    active: bool,
    total-enrolled: uint
  }
)

;; Intern enrollments
(define-map enrollments
  uint
  {
    enrollment-id: uint,
    intern: principal,
    program-id: uint,
    employer: principal,
    start-block: uint,
    expected-end-block: uint,
    completed: bool,
    completion-block: uint,
    total-logs: uint
  }
)

;; Performance logs
(define-map performance-logs
  uint
  {
    log-id: uint,
    enrollment-id: uint,
    intern: principal,
    program-id: uint,
    logged-by: principal,
    log-block: uint,
    technical-skills-rating: uint,
    communication-rating: uint,
    teamwork-rating: uint,
    problem-solving-rating: uint,
    initiative-rating: uint,
    notes: (string-ascii 500),
    milestone: (string-ascii 100)
  }
)

;; Performance certificates
(define-map certificates
  uint
  {
    certificate-id: uint,
    intern: principal,
    enrollment-id: uint,
    program-id: uint,
    employer: principal,
    issued-block: uint,
    overall-rating: uint,
    technical-score: uint,
    communication-score: uint,
    teamwork-score: uint,
    problem-solving-score: uint,
    initiative-score: uint,
    final-remarks: (string-ascii 500),
    projects-completed: (string-ascii 300)
  }
)

;; Lookup maps
(define-map intern-enrollments
  { intern: principal, program-id: uint }
  uint
)

(define-map enrollment-logs-list
  uint
  (list 100 uint)
)

(define-map intern-certificates-list
  principal
  (list 50 uint)
)

;; Read-only functions

(define-read-only (get-employer (employer-principal principal))
  (map-get? employers employer-principal)
)

(define-read-only (get-program (program-id uint))
  (map-get? programs program-id)
)

(define-read-only (get-enrollment (enrollment-id uint))
  (map-get? enrollments enrollment-id)
)

(define-read-only (get-performance-log (log-id uint))
  (map-get? performance-logs log-id)
)

(define-read-only (get-certificate (certificate-id uint))
  (map-get? certificates certificate-id)
)

(define-read-only (get-intern-enrollment (intern principal) (program-id uint))
  (match (map-get? intern-enrollments { intern: intern, program-id: program-id })
    enrollment-id (map-get? enrollments enrollment-id)
    none
  )
)

(define-read-only (get-enrollment-logs (enrollment-id uint))
  (default-to (list) (map-get? enrollment-logs-list enrollment-id))
)

(define-read-only (get-intern-certificates (intern principal))
  (default-to (list) (map-get? intern-certificates-list intern))
)

(define-read-only (is-employer (address principal))
  (match (map-get? employers address)
    employer (get active employer)
    false
  )
)

(define-read-only (is-verified-employer (address principal))
  (match (map-get? employers address)
    employer (and (get active employer) (get verified employer))
    false
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; Public functions

;; Register as an employer
(define-public (register-employer (company-name (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (new-id (+ (var-get employer-id-nonce) u1))
    )
    (asserts! (> (len company-name) u0) err-invalid-input)
    (asserts! (is-none (map-get? employers caller)) err-already-exists)
    
    (map-set employers caller {
      employer-id: new-id,
      company-name: company-name,
      registration-block: burn-block-height,
      verified: false,
      total-programs: u0,
      active: true
    })
    
    (var-set employer-id-nonce new-id)
    (ok new-id)
  )
)

;; Verify an employer (only contract owner)
(define-public (verify-employer (employer-principal principal))
  (let
    (
      (employer-data (unwrap! (map-get? employers employer-principal) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (get active employer-data) err-not-found)
    
    (map-set employers employer-principal
      (merge employer-data { verified: true })
    )
    (ok true)
  )
)

;; Create an internship program
(define-public (create-program 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (duration-weeks uint)
  (required-skills (string-ascii 200))
)
  (let
    (
      (caller tx-sender)
      (new-program-id (+ (var-get program-id-nonce) u1))
      (employer-data (unwrap! (map-get? employers caller) err-not-employer))
    )
    (asserts! (get active employer-data) err-not-employer)
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> duration-weeks u0) err-invalid-input)
    
    (map-set programs new-program-id {
      program-id: new-program-id,
      employer: caller,
      title: title,
      description: description,
      duration-weeks: duration-weeks,
      required-skills: required-skills,
      created-block: burn-block-height,
      active: true,
      total-enrolled: u0
    })
    
    (map-set employers caller
      (merge employer-data { total-programs: (+ (get total-programs employer-data) u1) })
    )
    
    (var-set program-id-nonce new-program-id)
    (ok new-program-id)
  )
)

;; Deactivate a program
(define-public (deactivate-program (program-id uint))
  (let
    (
      (program-data (unwrap! (map-get? programs program-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get employer program-data)) err-unauthorized)
    (asserts! (get active program-data) err-program-inactive)
    
    (map-set programs program-id
      (merge program-data { active: false })
    )
    (ok true)
  )
)

;; Enroll an intern in a program
(define-public (enroll-intern (intern principal) (program-id uint))
  (let
    (
      (caller tx-sender)
      (program-data (unwrap! (map-get? programs program-id) err-not-found))
      (new-enrollment-id (+ (var-get enrollment-id-nonce) u1))
      (duration-blocks (* (get duration-weeks program-data) u1008)) ;; Approximate blocks per week
    )
    (asserts! (is-eq caller (get employer program-data)) err-unauthorized)
    (asserts! (get active program-data) err-program-inactive)
    (asserts! (is-none (map-get? intern-enrollments { intern: intern, program-id: program-id })) err-already-exists)
    
    (map-set enrollments new-enrollment-id {
      enrollment-id: new-enrollment-id,
      intern: intern,
      program-id: program-id,
      employer: caller,
      start-block: burn-block-height,
      expected-end-block: (+ burn-block-height duration-blocks),
      completed: false,
      completion-block: u0,
      total-logs: u0
    })
    
    (map-set intern-enrollments
      { intern: intern, program-id: program-id }
      new-enrollment-id
    )
    
    (map-set programs program-id
      (merge program-data { total-enrolled: (+ (get total-enrolled program-data) u1) })
    )
    
    (var-set enrollment-id-nonce new-enrollment-id)
    (ok new-enrollment-id)
  )
)

;; Log performance for an intern
(define-public (log-performance
  (enrollment-id uint)
  (technical-skills-rating uint)
  (communication-rating uint)
  (teamwork-rating uint)
  (problem-solving-rating uint)
  (initiative-rating uint)
  (notes (string-ascii 500))
  (milestone (string-ascii 100))
)
  (let
    (
      (caller tx-sender)
      (enrollment-data (unwrap! (map-get? enrollments enrollment-id) err-not-found))
      (new-log-id (+ (var-get log-id-nonce) u1))
      (current-logs (default-to (list) (map-get? enrollment-logs-list enrollment-id)))
    )
    (asserts! (is-eq caller (get employer enrollment-data)) err-unauthorized)
    (asserts! (not (get completed enrollment-data)) err-already-completed)
    (asserts! (and (<= technical-skills-rating u10) (>= technical-skills-rating u1)) err-invalid-rating)
    (asserts! (and (<= communication-rating u10) (>= communication-rating u1)) err-invalid-rating)
    (asserts! (and (<= teamwork-rating u10) (>= teamwork-rating u1)) err-invalid-rating)
    (asserts! (and (<= problem-solving-rating u10) (>= problem-solving-rating u1)) err-invalid-rating)
    (asserts! (and (<= initiative-rating u10) (>= initiative-rating u1)) err-invalid-rating)
    
    (map-set performance-logs new-log-id {
      log-id: new-log-id,
      enrollment-id: enrollment-id,
      intern: (get intern enrollment-data),
      program-id: (get program-id enrollment-data),
      logged-by: caller,
      log-block: burn-block-height,
      technical-skills-rating: technical-skills-rating,
      communication-rating: communication-rating,
      teamwork-rating: teamwork-rating,
      problem-solving-rating: problem-solving-rating,
      initiative-rating: initiative-rating,
      notes: notes,
      milestone: milestone
    })
    
    (map-set enrollment-logs-list enrollment-id
      (unwrap! (as-max-len? (append current-logs new-log-id) u100) err-invalid-input)
    )
    
    (map-set enrollments enrollment-id
      (merge enrollment-data { total-logs: (+ (get total-logs enrollment-data) u1) })
    )
    
    (var-set log-id-nonce new-log-id)
    (ok new-log-id)
  )
)

;; Issue a completion certificate
(define-public (issue-certificate
  (enrollment-id uint)
  (overall-rating uint)
  (technical-score uint)
  (communication-score uint)
  (teamwork-score uint)
  (problem-solving-score uint)
  (initiative-score uint)
  (final-remarks (string-ascii 500))
  (projects-completed (string-ascii 300))
)
  (let
    (
      (caller tx-sender)
      (enrollment-data (unwrap! (map-get? enrollments enrollment-id) err-not-found))
      (new-cert-id (+ (var-get certificate-id-nonce) u1))
      (intern-certs (default-to (list) (map-get? intern-certificates-list (get intern enrollment-data))))
    )
    (asserts! (is-eq caller (get employer enrollment-data)) err-unauthorized)
    (asserts! (not (get completed enrollment-data)) err-already-certified)
    (asserts! (> (get total-logs enrollment-data) u0) err-program-not-started)
    (asserts! (and (<= overall-rating u10) (>= overall-rating u1)) err-invalid-rating)
    (asserts! (and (<= technical-score u100) (>= technical-score u0)) err-invalid-rating)
    (asserts! (and (<= communication-score u100) (>= communication-score u0)) err-invalid-rating)
    (asserts! (and (<= teamwork-score u100) (>= teamwork-score u0)) err-invalid-rating)
    (asserts! (and (<= problem-solving-score u100) (>= problem-solving-score u0)) err-invalid-rating)
    (asserts! (and (<= initiative-score u100) (>= initiative-score u0)) err-invalid-rating)
    
    (map-set certificates new-cert-id {
      certificate-id: new-cert-id,
      intern: (get intern enrollment-data),
      enrollment-id: enrollment-id,
      program-id: (get program-id enrollment-data),
      employer: caller,
      issued-block: burn-block-height,
      overall-rating: overall-rating,
      technical-score: technical-score,
      communication-score: communication-score,
      teamwork-score: teamwork-score,
      problem-solving-score: problem-solving-score,
      initiative-score: initiative-score,
      final-remarks: final-remarks,
      projects-completed: projects-completed
    })
    
    (map-set enrollments enrollment-id
      (merge enrollment-data {
        completed: true,
        completion-block: burn-block-height
      })
    )
    
    (map-set intern-certificates-list (get intern enrollment-data)
      (unwrap! (as-max-len? (append intern-certs new-cert-id) u50) err-invalid-input)
    )
    
    (var-set certificate-id-nonce new-cert-id)
    (ok new-cert-id)
  )
)

;; Update employer profile
(define-public (update-employer-status (active-status bool))
  (let
    (
      (caller tx-sender)
      (employer-data (unwrap! (map-get? employers caller) err-not-employer))
    )
    (map-set employers caller
      (merge employer-data { active: active-status })
    )
    (ok true)
  )
)

;; Reactivate a program
(define-public (reactivate-program (program-id uint))
  (let
    (
      (program-data (unwrap! (map-get? programs program-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get employer program-data)) err-unauthorized)
    
    (map-set programs program-id
      (merge program-data { active: true })
    )
    (ok true)
  )
)

;; title: internship-registry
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

