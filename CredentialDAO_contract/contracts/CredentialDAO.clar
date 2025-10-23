;; title: CredentialDAO
;; version: 1.0.0
;; summary: Skill attestation protocol with peer verification layer
;; description: A decentralized credential system where users can attest to skills
;;              and peers can verify those attestations through a reputation-based system

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-verification (err u104))
(define-constant err-self-verification (err u105))
(define-constant err-insufficient-reputation (err u106))

;; Minimum reputation required to verify credentials
(define-constant min-reputation-to-verify u10)

;; data vars
(define-data-var credential-nonce uint u0)
(define-data-var verification-nonce uint u0)

;; data maps

;; Store user reputation scores
(define-map user-reputation
    principal
    {
        reputation-score: uint,
        total-verifications: uint,
        total-attestations: uint
    }
)

;; Store skill credentials
(define-map credentials
    uint ;; credential-id
    {
        issuer: principal,
        holder: principal,
        skill-name: (string-ascii 50),
        description: (string-utf8 256),
        timestamp: uint,
        verification-count: uint,
        rejection-count: uint,
        is-active: bool
    }
)

;; Store peer verifications for credentials
(define-map verifications
    uint ;; verification-id
    {
        credential-id: uint,
        verifier: principal,
        is-approved: bool,
        comment: (string-utf8 256),
        timestamp: uint
    }
)

;; Track which users have verified which credentials
(define-map user-credential-verifications
    {user: principal, credential-id: uint}
    bool
)

;; Track credentials issued by each user
(define-map user-credentials
    {user: principal, index: uint}
    uint ;; credential-id
)

;; Track how many credentials a user has
(define-map user-credential-count
    principal
    uint
)

;; private functions

;; Get next credential ID
(define-private (get-next-credential-id)
    (let ((current-nonce (var-get credential-nonce)))
        (var-set credential-nonce (+ current-nonce u1))
        current-nonce
    )
)

;; Get next verification ID
(define-private (get-next-verification-id)
    (let ((current-nonce (var-get verification-nonce)))
        (var-set verification-nonce (+ current-nonce u1))
        current-nonce
    )
)

;; Update user reputation
(define-private (update-reputation (user principal) (points int))
    (let (
        (current-rep (default-to
            {reputation-score: u0, total-verifications: u0, total-attestations: u0}
            (map-get? user-reputation user)
        ))
        (current-score (get reputation-score current-rep))
        (new-score (if (< points 0)
            (if (>= current-score (to-uint (* points -1)))
                (- current-score (to-uint (* points -1)))
                u0
            )
            (+ current-score (to-uint points))
        ))
    )
        (map-set user-reputation user
            (merge current-rep {reputation-score: new-score})
        )
        (ok new-score)
    )
)

;; read only functions

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
    (ok (default-to
        {reputation-score: u0, total-verifications: u0, total-attestations: u0}
        (map-get? user-reputation user)
    ))
)

;; Get credential details
(define-read-only (get-credential (credential-id uint))
    (ok (map-get? credentials credential-id))
)

;; Get verification details
(define-read-only (get-verification (verification-id uint))
    (ok (map-get? verifications verification-id))
)

;; Check if user has verified a credential
(define-read-only (has-verified-credential (user principal) (credential-id uint))
    (ok (default-to false
        (map-get? user-credential-verifications {user: user, credential-id: credential-id})
    ))
)

;; Get user's credential count
(define-read-only (get-user-credential-count (user principal))
    (ok (default-to u0 (map-get? user-credential-count user)))
)

;; Get user's credential by index
(define-read-only (get-user-credential-at-index (user principal) (index uint))
    (ok (map-get? user-credentials {user: user, index: index}))
)

;; Calculate credential trust score (approvals - rejections)
(define-read-only (get-credential-trust-score (credential-id uint))
    (match (map-get? credentials credential-id)
        credential (ok (-
            (get verification-count credential)
            (get rejection-count credential)
        ))
        (err err-not-found)
    )
)

;; public functions

;; Issue a skill credential
(define-public (issue-credential
    (holder principal)
    (skill-name (string-ascii 50))
    (description (string-utf8 256))
)
    (let (
        (credential-id (get-next-credential-id))
        (issuer-rep (default-to
            {reputation-score: u0, total-verifications: u0, total-attestations: u0}
            (map-get? user-reputation tx-sender)
        ))
        (current-count (default-to u0 (map-get? user-credential-count holder)))
    )
        ;; Create the credential
        (map-set credentials credential-id {
            issuer: tx-sender,
            holder: holder,
            skill-name: skill-name,
            description: description,
            timestamp: stacks-block-height,
            verification-count: u0,
            rejection-count: u0,
            is-active: true
        })

        ;; Track credential for holder
        (map-set user-credentials
            {user: holder, index: current-count}
            credential-id
        )
        (map-set user-credential-count holder (+ current-count u1))

        ;; Update issuer reputation
        (map-set user-reputation tx-sender
            (merge issuer-rep {
                total-attestations: (+ (get total-attestations issuer-rep) u1)
            })
        )

        (ok credential-id)
    )
)

;; Verify a credential (peer verification)
(define-public (verify-credential
    (credential-id uint)
    (is-approved bool)
    (comment (string-utf8 256))
)
    (let (
        (credential (unwrap! (map-get? credentials credential-id) err-not-found))
        (verifier-rep (default-to
            {reputation-score: u0, total-verifications: u0, total-attestations: u0}
            (map-get? user-reputation tx-sender)
        ))
        (verification-id (get-next-verification-id))
        (already-verified (default-to false
            (map-get? user-credential-verifications {user: tx-sender, credential-id: credential-id})
        ))
    )
        ;; Validations
        (asserts! (get is-active credential) err-not-found)
        (asserts! (not (is-eq tx-sender (get holder credential))) err-self-verification)
        (asserts! (not already-verified) err-already-exists)
        (asserts! (>= (get reputation-score verifier-rep) min-reputation-to-verify)
            err-insufficient-reputation)

        ;; Record verification
        (map-set verifications verification-id {
            credential-id: credential-id,
            verifier: tx-sender,
            is-approved: is-approved,
            comment: comment,
            timestamp: stacks-block-height
        })

        ;; Mark user as having verified this credential
        (map-set user-credential-verifications
            {user: tx-sender, credential-id: credential-id}
            true
        )

        ;; Update credential counts
        (map-set credentials credential-id
            (merge credential {
                verification-count: (if is-approved
                    (+ (get verification-count credential) u1)
                    (get verification-count credential)
                ),
                rejection-count: (if is-approved
                    (get rejection-count credential)
                    (+ (get rejection-count credential) u1)
                )
            })
        )

        ;; Update verifier reputation
        (map-set user-reputation tx-sender
            (merge verifier-rep {
                total-verifications: (+ (get total-verifications verifier-rep) u1)
            })
        )

        ;; Update holder reputation based on verification result
        (if is-approved
            (unwrap! (update-reputation (get holder credential) 5) err-invalid-verification)
            (unwrap! (update-reputation (get holder credential) -2) err-invalid-verification)
        )

        ;; Reward verifier with reputation
        (unwrap! (update-reputation tx-sender 2) err-invalid-verification)

        (ok verification-id)
    )
)

;; Revoke a credential (only issuer or holder can revoke)
(define-public (revoke-credential (credential-id uint))
    (let (
        (credential (unwrap! (map-get? credentials credential-id) err-not-found))
    )
        (asserts! (or
            (is-eq tx-sender (get issuer credential))
            (is-eq tx-sender (get holder credential))
        ) err-unauthorized)

        (map-set credentials credential-id
            (merge credential {is-active: false})
        )

        (ok true)
    )
)

;; Bootstrap initial reputation (only for testing/onboarding)
(define-public (grant-initial-reputation (user principal))
    (let (
        (current-rep (default-to
            {reputation-score: u0, total-verifications: u0, total-attestations: u0}
            (map-get? user-reputation user)
        ))
    )
        ;; Only grant if user has no reputation yet
        (asserts! (is-eq (get reputation-score current-rep) u0) err-already-exists)

        (map-set user-reputation user
            (merge current-rep {reputation-score: u10})
        )

        (ok u10)
    )
)
