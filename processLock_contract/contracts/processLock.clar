;; title: processLock
;; version: 1.0.0
;; summary: Secures confidential manufacturing process documentation using cryptographic keys
;; description: This contract manages token-gated access to encrypted manufacturing process
;; documentation, enabling secure sharing with authorized partners on-chain.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-DOCUMENT-NOT-FOUND (err u101))
(define-constant ERR-DOCUMENT-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-ACCESS-TOKEN (err u103))
(define-constant ERR-TOKEN-EXPIRED (err u104))
(define-constant ERR-TOKEN-REVOKED (err u105))
(define-constant ERR-ALREADY-REVOKED (err u106))

;; data vars
;;
(define-data-var document-nonce uint u0)
(define-data-var access-token-nonce uint u0)

;; data maps
;;

;; Stores encrypted manufacturing process documents
;; document-id -> document details
(define-map documents
    uint
    {
        title: (string-ascii 100),
        encrypted-hash: (buff 32),
        encryption-key-hash: (buff 32),
        owner: principal,
        created-at: uint,
        updated-at: uint,
        is-active: bool
    }
)

;; Stores access tokens for authorized partners
;; token-id -> token details
(define-map access-tokens
    uint
    {
        document-id: uint,
        granted-to: principal,
        granted-by: principal,
        granted-at: uint,
        expires-at: uint,
        is-revoked: bool,
        access-level: (string-ascii 20)
    }
)

;; Quick lookup: partner -> list of their token IDs
(define-map partner-tokens
    principal
    (list 100 uint)
)

;; Quick lookup: document -> list of token IDs for that document
(define-map document-access-tokens
    uint
    (list 100 uint)
)

;; public functions
;;

;; Create a new encrypted document
(define-public (create-document
    (title (string-ascii 100))
    (encrypted-hash (buff 32))
    (encryption-key-hash (buff 32)))
    (let
        (
            (document-id (var-get document-nonce))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        (map-set documents document-id {
            title: title,
            encrypted-hash: encrypted-hash,
            encryption-key-hash: encryption-key-hash,
            owner: tx-sender,
            created-at: stacks-block-height,
            updated-at: stacks-block-height,
            is-active: true
        })

        (var-set document-nonce (+ document-id u1))
        (ok document-id)
    )
)

;; Update an existing document
(define-public (update-document
    (document-id uint)
    (new-encrypted-hash (buff 32))
    (new-encryption-key-hash (buff 32)))
    (let
        (
            (document (unwrap! (map-get? documents document-id) ERR-DOCUMENT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner document)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active document) ERR-DOCUMENT-NOT-FOUND)

        (map-set documents document-id (merge document {
            encrypted-hash: new-encrypted-hash,
            encryption-key-hash: new-encryption-key-hash,
            updated-at: stacks-block-height
        }))

        (ok true)
    )
)

;; Deactivate a document (soft delete)
(define-public (deactivate-document (document-id uint))
    (let
        (
            (document (unwrap! (map-get? documents document-id) ERR-DOCUMENT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner document)) ERR-NOT-AUTHORIZED)

        (map-set documents document-id (merge document {
            is-active: false,
            updated-at: stacks-block-height
        }))

        (ok true)
    )
)

;; Grant access token to a partner
(define-public (grant-access
    (document-id uint)
    (partner principal)
    (expires-at uint)
    (access-level (string-ascii 20)))
    (let
        (
            (document (unwrap! (map-get? documents document-id) ERR-DOCUMENT-NOT-FOUND))
            (token-id (var-get access-token-nonce))
            (existing-tokens (default-to (list) (map-get? partner-tokens partner)))
            (doc-tokens (default-to (list) (map-get? document-access-tokens document-id)))
        )
        (asserts! (is-eq tx-sender (get owner document)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active document) ERR-DOCUMENT-NOT-FOUND)
        (asserts! (> expires-at stacks-block-height) ERR-TOKEN-EXPIRED)

        ;; Create the access token
        (map-set access-tokens token-id {
            document-id: document-id,
            granted-to: partner,
            granted-by: tx-sender,
            granted-at: stacks-block-height,
            expires-at: expires-at,
            is-revoked: false,
            access-level: access-level
        })

        ;; Update partner's token list
        (map-set partner-tokens partner (unwrap-panic (as-max-len? (append existing-tokens token-id) u100)))

        ;; Update document's token list
        (map-set document-access-tokens document-id (unwrap-panic (as-max-len? (append doc-tokens token-id) u100)))

        (var-set access-token-nonce (+ token-id u1))
        (ok token-id)
    )
)

;; Revoke an access token
(define-public (revoke-access (token-id uint))
    (let
        (
            (token (unwrap! (map-get? access-tokens token-id) ERR-INVALID-ACCESS-TOKEN))
            (document (unwrap! (map-get? documents (get document-id token)) ERR-DOCUMENT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner document)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-revoked token)) ERR-ALREADY-REVOKED)

        (map-set access-tokens token-id (merge token {
            is-revoked: true
        }))

        (ok true)
    )
)

;; Partner can renounce their own access
(define-public (renounce-access (token-id uint))
    (let
        (
            (token (unwrap! (map-get? access-tokens token-id) ERR-INVALID-ACCESS-TOKEN))
        )
        (asserts! (is-eq tx-sender (get granted-to token)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-revoked token)) ERR-ALREADY-REVOKED)

        (map-set access-tokens token-id (merge token {
            is-revoked: true
        }))

        (ok true)
    )
)

;; read only functions
;;

;; Get document details
(define-read-only (get-document (document-id uint))
    (ok (map-get? documents document-id))
)

;; Get access token details
(define-read-only (get-access-token (token-id uint))
    (ok (map-get? access-tokens token-id))
)

;; Get all token IDs for a partner
(define-read-only (get-partner-tokens (partner principal))
    (ok (map-get? partner-tokens partner))
)

;; Get all token IDs for a document
(define-read-only (get-document-tokens (document-id uint))
    (ok (map-get? document-access-tokens document-id))
)

;; Check if a partner has valid access to a document
(define-read-only (has-valid-access (partner principal) (document-id uint))
    (let
        (
            (partner-token-ids (default-to (list) (map-get? partner-tokens partner)))
        )
        (ok (fold check-token-validity partner-token-ids {document-id: document-id, has-access: false}))
    )
)

;; Verify if a specific token is valid for access
(define-read-only (is-token-valid (token-id uint))
    (match (map-get? access-tokens token-id)
        token
        (let
            (
                (document (unwrap! (map-get? documents (get document-id token)) (ok false)))
            )
            (ok (and
                (not (get is-revoked token))
                (>= (get expires-at token) stacks-block-height)
                (get is-active document)
            ))
        )
        (ok false)
    )
)

;; Get total number of documents
(define-read-only (get-document-count)
    (ok (var-get document-nonce))
)

;; Get total number of access tokens issued
(define-read-only (get-access-token-count)
    (ok (var-get access-token-nonce))
)

;; private functions
;;

;; Helper function to check token validity during fold
(define-private (check-token-validity
    (token-id uint)
    (state {document-id: uint, has-access: bool}))
    (if (get has-access state)
        state
        (match (map-get? access-tokens token-id)
            token
            (if (and
                    (is-eq (get document-id token) (get document-id state))
                    (not (get is-revoked token))
                    (>= (get expires-at token) stacks-block-height))
                {document-id: (get document-id state), has-access: true}
                state)
            state
        )
    )
)
