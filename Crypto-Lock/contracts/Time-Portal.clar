;; TimeCapsule - Decentralized Time-Locked Memory Preservation Platform
;; A sophisticated blockchain system for creating, preserving, and sharing time-locked personal memories
;; Built on Stacks blockchain using Clarity smart contract language
;; Enables users to create digital time capsules that unlock automatically after specified durations

;; Contract administration and ownership
(define-constant contract-owner tx-sender)

;; Error codes for various contract operations
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-CAPSULE-ALREADY-OPENED (err u101))
(define-constant ERR-TIME-LOCK-NOT-EXPIRED (err u102))
(define-constant ERR-CAPSULE-NOT-FOUND (err u103))
(define-constant ERR-UNAUTHORIZED-VIEWER (err u104))
(define-constant ERR-INVALID-INPUT-PARAMETERS (err u105))
(define-constant ERR-NOT-CAPSULE-CREATOR (err u106))
(define-constant ERR-NO-DISCOVERABLE-CAPSULES (err u107))
(define-constant ERR-USER-CAPSULE-LIMIT-REACHED (err u108))
(define-constant ERR-REQUIRED-FIELD-EMPTY (err u109))
(define-constant ERR-INVALID-DESIGNATED-VIEWER (err u110))
(define-constant ERR-INVALID-PARAMETER-VALUE (err u111))

;; Time lock duration constraints (now as data-vars for production flexibility)
(define-data-var minimum-lock-duration uint u1)
(define-data-var maximum-lock-duration uint u52560) ;; Approximately one year in blocks
(define-data-var maximum-capsules-per-user uint u127) ;; User capsule storage limit

;; Global state tracking variables
(define-data-var total-capsule-count uint u0)
(define-data-var randomization-seed uint u1)

;; Primary capsule data storage maps
(define-map capsule-creators uint principal)
(define-map capsule-content-hashes uint (string-ascii 256))
(define-map capsule-unlock-block-heights uint uint)
(define-map capsule-privacy-settings uint bool)
(define-map capsule-access-history uint bool)
(define-map capsule-designated-viewers uint principal)
(define-map capsule-has-designated-viewer uint bool)
(define-map capsule-activation-status uint bool)

;; Capsule metadata storage maps
(define-map capsule-display-titles uint (string-ascii 256))
(define-map capsule-detailed-descriptions uint (string-ascii 1024))
(define-map capsule-content-types uint (string-ascii 64))
(define-map capsule-creation-block-heights uint uint)

;; User-specific capsule indexing
(define-map user-owned-capsules principal (list 127 uint))

;; Internal utility function to safely add capsule to user's collection
(define-private (append-capsule-to-user-list (user-address principal) (capsule-identifier uint))
  (let ((existing-user-capsules (default-to (list) (map-get? user-owned-capsules user-address)))
        (current-max-capsules (var-get maximum-capsules-per-user)))
    (if (>= (len existing-user-capsules) current-max-capsules)
      false
      (begin
        (map-set user-owned-capsules user-address 
                 (unwrap! (as-max-len? (append existing-user-capsules capsule-identifier) u127) false))
        true))))

;; Enhanced pseudo-random number generation for discovery features
(define-private (generate-pseudo-random-value)
  (let ((current-seed (var-get randomization-seed)))
    (var-set randomization-seed (+ (* current-seed u37) (+ block-height u17)))
    (var-get randomization-seed)))

;; Determines if a capsule meets discovery criteria (public and unlocked)
(define-private (is-capsule-discoverable (capsule-identifier uint))
  (let ((is-currently-active (default-to false (map-get? capsule-activation-status capsule-identifier)))
        (unlock-block-height (default-to u0 (map-get? capsule-unlock-block-heights capsule-identifier)))
        (has-privacy-enabled (default-to true (map-get? capsule-privacy-settings capsule-identifier))))
    (and is-currently-active
         (>= block-height unlock-block-height)
         (not has-privacy-enabled))))

;; Constructs complete capsule record data structure
(define-private (build-capsule-record-data (capsule-identifier uint))
  {
    creator-address: (default-to tx-sender (map-get? capsule-creators capsule-identifier)),
    content-hash-fingerprint: (default-to "" (map-get? capsule-content-hashes capsule-identifier)),
    unlock-at-block-height: (default-to u0 (map-get? capsule-unlock-block-heights capsule-identifier)),
    is-private-capsule: (default-to false (map-get? capsule-privacy-settings capsule-identifier)),
    has-been-accessed: (default-to false (map-get? capsule-access-history capsule-identifier)),
    designated-viewer-address: (default-to tx-sender (map-get? capsule-designated-viewers capsule-identifier)),
    has-designated-viewer-set: (default-to false (map-get? capsule-has-designated-viewer capsule-identifier)),
    is-active-capsule: (default-to false (map-get? capsule-activation-status capsule-identifier))
  })

;; Constructs capsule metadata information structure
(define-private (build-capsule-metadata-info (capsule-identifier uint))
  {
    display-title: (default-to "" (map-get? capsule-display-titles capsule-identifier)),
    detailed-description: (default-to "" (map-get? capsule-detailed-descriptions capsule-identifier)),
    content-format-type: (default-to "" (map-get? capsule-content-types capsule-identifier)),
    created-at-block-height: (default-to u0 (map-get? capsule-creation-block-heights capsule-identifier))
  })

;; Validates that input string contains actual content
(define-private (ensure-string-not-empty (input-string (string-ascii 1024)))
  (not (is-eq input-string "")))

;; Validates designated viewer address when viewer is specified
(define-private (ensure-valid-designated-viewer (viewer-address principal) (has-designated-viewer bool))
  (if has-designated-viewer
    (not (is-eq viewer-address 'SP000000000000000000002Q6VF78)) ;; Reject zero address
    true))

;; Primary function to create and store a new time capsule
(define-public (create-time-capsule 
              (content-hash-fingerprint (string-ascii 256)) 
              (display-title (string-ascii 256))
              (detailed-description (string-ascii 1024))
              (content-format-type (string-ascii 64))
              (lock-duration-blocks uint)
              (enable-privacy-mode bool)
              (designated-viewer-address principal)
              (has-designated-viewer-set bool))
  (begin
    ;; Validate time lock duration is within acceptable bounds (now using data-vars)
    (asserts! (and (>= lock-duration-blocks (var-get minimum-lock-duration)) 
                  (<= lock-duration-blocks (var-get maximum-lock-duration))) 
              (err ERR-INVALID-INPUT-PARAMETERS))
    
    ;; Ensure all required text fields contain content
    (asserts! (ensure-string-not-empty content-hash-fingerprint) (err ERR-REQUIRED-FIELD-EMPTY))
    (asserts! (ensure-string-not-empty display-title) (err ERR-REQUIRED-FIELD-EMPTY))
    (asserts! (ensure-string-not-empty detailed-description) (err ERR-REQUIRED-FIELD-EMPTY))
    (asserts! (ensure-string-not-empty content-format-type) (err ERR-REQUIRED-FIELD-EMPTY))
    
    ;; Validate designated viewer configuration if applicable
    (asserts! (ensure-valid-designated-viewer designated-viewer-address has-designated-viewer-set) 
              (err ERR-INVALID-DESIGNATED-VIEWER))
    
    (let ((new-capsule-identifier (var-get total-capsule-count))
          (calculated-unlock-height (+ block-height lock-duration-blocks)))
      
      ;; Store core capsule information
      (map-set capsule-creators new-capsule-identifier tx-sender)
      (map-set capsule-content-hashes new-capsule-identifier content-hash-fingerprint)
      (map-set capsule-unlock-block-heights new-capsule-identifier calculated-unlock-height)
      (map-set capsule-privacy-settings new-capsule-identifier enable-privacy-mode)
      (map-set capsule-access-history new-capsule-identifier false)
      (map-set capsule-designated-viewers new-capsule-identifier designated-viewer-address)
      (map-set capsule-has-designated-viewer new-capsule-identifier has-designated-viewer-set)
      (map-set capsule-activation-status new-capsule-identifier true)
      
      ;; Store capsule descriptive metadata
      (map-set capsule-display-titles new-capsule-identifier display-title)
      (map-set capsule-detailed-descriptions new-capsule-identifier detailed-description)
      (map-set capsule-content-types new-capsule-identifier content-format-type)
      (map-set capsule-creation-block-heights new-capsule-identifier block-height)
      
      ;; Add capsule to creator's personal collection with error checking
      (asserts! (append-capsule-to-user-list tx-sender new-capsule-identifier) 
                (err ERR-USER-CAPSULE-LIMIT-REACHED))
      
      ;; Increment global capsule counter
      (var-set total-capsule-count (+ new-capsule-identifier u1))
      (ok new-capsule-identifier))))

;; Function to access and unlock a time capsule when conditions are met
(define-public (unlock-time-capsule (capsule-identifier uint))
  (let ((is-currently-active (default-to false (map-get? capsule-activation-status capsule-identifier)))
        (unlock-block-height (default-to u0 (map-get? capsule-unlock-block-heights capsule-identifier)))
        (has-privacy-enabled (default-to false (map-get? capsule-privacy-settings capsule-identifier)))
        (creator-address (default-to tx-sender (map-get? capsule-creators capsule-identifier)))
        (has-designated-viewer-set (default-to false (map-get? capsule-has-designated-viewer capsule-identifier)))
        (designated-viewer-address (default-to tx-sender (map-get? capsule-designated-viewers capsule-identifier))))
    
    ;; Verify capsule exists and is active
    (asserts! is-currently-active (err ERR-CAPSULE-NOT-FOUND))
    
    ;; Verify time lock has expired
    (asserts! (>= block-height unlock-block-height) (err ERR-TIME-LOCK-NOT-EXPIRED))
    
    ;; Handle access permissions for private capsules
    (if has-privacy-enabled
      (begin
        ;; Verify user has permission to access private capsule
        (asserts! (or
            (is-eq tx-sender creator-address)
            (and has-designated-viewer-set
                 (is-eq tx-sender designated-viewer-address)))
            (err ERR-UNAUTHORIZED-VIEWER))
        
        ;; Record access for non-creator users
        (if (not (is-eq tx-sender creator-address))
          (map-set capsule-access-history capsule-identifier true)
          true)
        (ok true))
      
      ;; Allow access to public capsules and record the access
      (begin
        (map-set capsule-access-history capsule-identifier true)
        (ok true)))))

;; Function to deactivate a capsule (creator-only operation)
(define-public (deactivate-time-capsule (capsule-identifier uint))
  (let ((creator-address (default-to tx-sender (map-get? capsule-creators capsule-identifier))))
    ;; Verify transaction sender is the capsule creator
    (asserts! (is-eq tx-sender creator-address) (err ERR-NOT-CAPSULE-CREATOR))
    
    ;; Mark capsule as inactive
    (map-set capsule-activation-status capsule-identifier false)
    (ok true)))

;; Function to reset access tracking for a capsule (creator-only)
(define-public (reset-capsule-access-history (capsule-identifier uint))
  (let ((creator-address (default-to tx-sender (map-get? capsule-creators capsule-identifier))))
    ;; Verify transaction sender is the capsule creator
    (asserts! (is-eq tx-sender creator-address) (err ERR-NOT-CAPSULE-CREATOR))
    
    ;; Clear access history
    (map-set capsule-access-history capsule-identifier false)
    (ok true)))

;; Read-only function to check if a capsule is valid for discovery
(define-read-only (check-capsule-discoverability (capsule-identifier uint))
  (if (is-capsule-discoverable capsule-identifier)
    (some (build-capsule-record-data capsule-identifier))
    none))

;; Internal function to attempt finding a valid capsule at a specific search index
(define-private (attempt-capsule-discovery-at-index (search-index uint))
  (let ((random-seed (generate-pseudo-random-value))
        (calculated-capsule-id (mod (+ random-seed search-index) (var-get total-capsule-count))))
    (if (is-capsule-discoverable calculated-capsule-id)
      calculated-capsule-id
      u0)))

;; Public function to discover a random unlocked public capsule
(define-public (discover-random-public-capsule)
  (let ((current-total-capsules (var-get total-capsule-count)))
    ;; Ensure capsules exist in the system
    (asserts! (> current-total-capsules u0) (err ERR-CAPSULE-NOT-FOUND))
    
    ;; Attempt to find discoverable capsule through multiple search attempts
    (let ((discovery-attempt-1 (attempt-capsule-discovery-at-index u0))
          (discovery-attempt-2 (attempt-capsule-discovery-at-index u1))
          (discovery-attempt-3 (attempt-capsule-discovery-at-index u2))
          (discovery-attempt-4 (attempt-capsule-discovery-at-index u3))
          (discovery-attempt-5 (attempt-capsule-discovery-at-index u4)))
      
      ;; Return first successful discovery attempt
      (if (> discovery-attempt-1 u0)
        (ok discovery-attempt-1)
        (if (> discovery-attempt-2 u0)
          (ok discovery-attempt-2)
          (if (> discovery-attempt-3 u0)
            (ok discovery-attempt-3)
            (if (> discovery-attempt-4 u0)
              (ok discovery-attempt-4)
              (if (> discovery-attempt-5 u0)
                (ok discovery-attempt-5)
                (err ERR-NO-DISCOVERABLE-CAPSULES)))))))))

;; Read-only function to retrieve complete capsule information if accessible
(define-read-only (get-capsule-full-information (capsule-identifier uint))
  (let ((is-currently-active (default-to false (map-get? capsule-activation-status capsule-identifier)))
        (unlock-block-height (default-to u0 (map-get? capsule-unlock-block-heights capsule-identifier)))
        (has-privacy-enabled (default-to false (map-get? capsule-privacy-settings capsule-identifier)))
        (creator-address (default-to tx-sender (map-get? capsule-creators capsule-identifier)))
        (has-designated-viewer-set (default-to false (map-get? capsule-has-designated-viewer capsule-identifier)))
        (designated-viewer-address (default-to tx-sender (map-get? capsule-designated-viewers capsule-identifier))))
    
    ;; Verify capsule exists and is active
    (asserts! is-currently-active (err ERR-CAPSULE-NOT-FOUND))
    
    ;; Check if time lock has expired
    (asserts! (>= block-height unlock-block-height) (err ERR-TIME-LOCK-NOT-EXPIRED))
    
    ;; Apply privacy access controls
    (if has-privacy-enabled
      (if (or
          (is-eq tx-sender creator-address)
          (and has-designated-viewer-set
               (is-eq tx-sender designated-viewer-address)))
          (ok {
            record-data: (build-capsule-record-data capsule-identifier),
            metadata-info: (build-capsule-metadata-info capsule-identifier)
          })
          (err ERR-UNAUTHORIZED-VIEWER))
      
      ;; Return complete information for public capsules
      (ok {
        record-data: (build-capsule-record-data capsule-identifier),
        metadata-info: (build-capsule-metadata-info capsule-identifier)
      }))))

;; Read-only function to get current total number of capsules
(define-read-only (get-total-capsule-count)
  (ok (var-get total-capsule-count)))

;; Read-only function to check capsule time lock status and remaining time
(define-read-only (get-capsule-time-lock-info (capsule-identifier uint))
  (let ((is-currently-active (default-to false (map-get? capsule-activation-status capsule-identifier)))
        (unlock-block-height (default-to u0 (map-get? capsule-unlock-block-heights capsule-identifier))))
    
    (if is-currently-active
      (ok {
        is-unlocked: (>= block-height unlock-block-height),
        blocks-until-unlock: (if (>= block-height unlock-block-height)
                            u0
                            (- unlock-block-height block-height))
      })
      (err ERR-CAPSULE-NOT-FOUND))))

;; Read-only function to get all capsules owned by a specific user
(define-read-only (get-user-capsule-collection (user-address principal))
  (ok (default-to (list) (map-get? user-owned-capsules user-address))))

;; Read-only functions to get current system parameter values
(define-read-only (get-minimum-lock-duration)
  (ok (var-get minimum-lock-duration)))

(define-read-only (get-maximum-lock-duration)
  (ok (var-get maximum-lock-duration)))

(define-read-only (get-maximum-capsules-per-user)
  (ok (var-get maximum-capsules-per-user)))

(define-read-only (get-all-system-parameters)
  (ok {
    minimum-lock-duration: (var-get minimum-lock-duration),
    maximum-lock-duration: (var-get maximum-lock-duration),
    maximum-capsules-per-user: (var-get maximum-capsules-per-user)
  }))

;; Administrative function to update minimum lock duration (contract owner only)
(define-public (update-minimum-lock-duration (new-minimum-lock-duration uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err ERR-OWNER-ONLY))
    (asserts! (> new-minimum-lock-duration u0) (err ERR-INVALID-PARAMETER-VALUE))
    (asserts! (<= new-minimum-lock-duration (var-get maximum-lock-duration)) (err ERR-INVALID-PARAMETER-VALUE))
    (var-set minimum-lock-duration new-minimum-lock-duration)
    (ok true)))

;; Administrative function to update maximum lock duration (contract owner only)
(define-public (update-maximum-lock-duration (new-maximum-lock-duration uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err ERR-OWNER-ONLY))
    (asserts! (>= new-maximum-lock-duration (var-get minimum-lock-duration)) (err ERR-INVALID-PARAMETER-VALUE))
    (asserts! (> new-maximum-lock-duration u0) (err ERR-INVALID-PARAMETER-VALUE))
    (var-set maximum-lock-duration new-maximum-lock-duration)
    (ok true)))

;; Administrative function to update maximum capsules per user (contract owner only)
(define-public (update-maximum-capsules-per-user (new-maximum-capsules-per-user uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err ERR-OWNER-ONLY))
    (asserts! (and (> new-maximum-capsules-per-user u0) (<= new-maximum-capsules-per-user u127)) (err ERR-INVALID-PARAMETER-VALUE))
    (var-set maximum-capsules-per-user new-maximum-capsules-per-user)
    (ok true)))

;; Comprehensive administrative function to update multiple system parameters at once
(define-public (update-system-parameters (new-minimum-lock-duration uint) (new-maximum-lock-duration uint) (new-maximum-capsules-per-user uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err ERR-OWNER-ONLY))
    
    ;; Validate all parameters before making any changes
    (asserts! (> new-minimum-lock-duration u0) (err ERR-INVALID-PARAMETER-VALUE))
    (asserts! (> new-maximum-lock-duration u0) (err ERR-INVALID-PARAMETER-VALUE))
    (asserts! (<= new-minimum-lock-duration new-maximum-lock-duration) (err ERR-INVALID-PARAMETER-VALUE))
    (asserts! (and (> new-maximum-capsules-per-user u0) (<= new-maximum-capsules-per-user u127)) (err ERR-INVALID-PARAMETER-VALUE))
    
    ;; Update all parameters atomically
    (var-set minimum-lock-duration new-minimum-lock-duration)
    (var-set maximum-lock-duration new-maximum-lock-duration)
    (var-set maximum-capsules-per-user new-maximum-capsules-per-user)
    (ok true)))