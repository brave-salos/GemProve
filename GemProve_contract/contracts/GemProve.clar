;; title: GemProve
;; version: 1.0.0
;; summary: Mints digital certificates (NFTs) for precious stones
;; description: This contract creates verifiable on-chain certificates for precious stones,
;;              ensuring provenance and authenticity through NFT technology.

;; traits
;; Define SIP-009 NFT trait
(define-trait nft-trait
    (
        (get-last-token-id () (response uint uint))
        (get-token-uri (uint) (response (optional (string-ascii 256)) uint))
        (get-owner (uint) (response (optional principal) uint))
        (transfer (uint principal principal) (response bool uint))
    )
)

;; token definitions
(define-non-fungible-token gem-certificate uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-exists (err u102))
(define-constant err-token-not-found (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-certifier (err u105))

;; data vars
(define-data-var last-token-id uint u0)

;; data maps
;; Store gem certificate metadata
(define-map gem-metadata
    uint
    {
        gem-type: (string-ascii 50),
        weight-carats: uint,
        color: (string-ascii 30),
        clarity: (string-ascii 20),
        cut: (string-ascii 30),
        certification-date: uint,
        certifier: principal,
        origin: (string-ascii 50),
        certificate-number: (string-ascii 50)
    }
)

;; Authorized certifiers who can mint certificates
(define-map authorized-certifiers principal bool)

;; Track certificate numbers to prevent duplicates
(define-map certificate-registry (string-ascii 50) bool)

;; public functions

;; Initialize contract with owner as first authorized certifier
(begin
    (map-set authorized-certifiers contract-owner true)
)

;; Add or remove authorized certifiers (only contract owner)
(define-public (set-certifier (certifier principal) (authorized bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-certifiers certifier authorized))
    )
)

;; Mint a new gem certificate
(define-public (mint-certificate
    (recipient principal)
    (gem-type (string-ascii 50))
    (weight-carats uint)
    (color (string-ascii 30))
    (clarity (string-ascii 20))
    (cut (string-ascii 30))
    (origin (string-ascii 50))
    (certificate-number (string-ascii 50)))
    (let
        (
            (token-id (+ (var-get last-token-id) u1))
        )
        ;; Verify caller is authorized certifier
        (asserts! (default-to false (map-get? authorized-certifiers tx-sender)) err-unauthorized)

        ;; Verify certificate number hasn't been used
        (asserts! (is-none (map-get? certificate-registry certificate-number)) err-token-exists)

        ;; Mint the NFT
        (try! (nft-mint? gem-certificate token-id recipient))

        ;; Store metadata
        (map-set gem-metadata token-id {
            gem-type: gem-type,
            weight-carats: weight-carats,
            color: color,
            clarity: clarity,
            cut: cut,
            certification-date: stacks-block-height,
            certifier: tx-sender,
            origin: origin,
            certificate-number: certificate-number
        })

        ;; Register certificate number
        (map-set certificate-registry certificate-number true)

        ;; Update last token ID
        (var-set last-token-id token-id)

        (ok token-id)
    )
)

;; Transfer gem certificate
(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) err-not-token-owner)
        (try! (nft-transfer? gem-certificate token-id sender recipient))
        (ok true)
    )
)

;; Burn a certificate (only by owner or contract owner)
(define-public (burn (token-id uint))
    (let
        (
            (token-owner (unwrap! (nft-get-owner? gem-certificate token-id) err-token-not-found))
        )
        (asserts!
            (or (is-eq tx-sender token-owner) (is-eq tx-sender contract-owner))
            err-not-token-owner
        )
        (try! (nft-burn? gem-certificate token-id token-owner))
        (ok true)
    )
)

;; read only functions

;; Get the last minted token ID
(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

;; Get token owner
(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? gem-certificate token-id))
)

;; Get token URI (returns token ID as string for external metadata)
(define-read-only (get-token-uri (token-id uint))
    (ok (some (concat "ipfs://gemprove/" (unwrap-panic (element-at? (list
        "0" "1" "2" "3" "4" "5" "6" "7" "8" "9"
    ) token-id)))))
)

;; Get gem metadata
(define-read-only (get-gem-metadata (token-id uint))
    (ok (map-get? gem-metadata token-id))
)

;; Check if principal is authorized certifier
(define-read-only (is-authorized-certifier (certifier principal))
    (ok (default-to false (map-get? authorized-certifiers certifier)))
)

;; Check if certificate number exists
(define-read-only (certificate-exists (certificate-number (string-ascii 50)))
    (ok (default-to false (map-get? certificate-registry certificate-number)))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (ok contract-owner)
)

;; SIP-009 NFT trait required functions
(define-read-only (get-last-token-id-sip009)
    (ok (var-get last-token-id))
)

(define-read-only (get-token-uri-sip009 (token-id uint))
    (get-token-uri token-id)
)

(define-read-only (get-owner-sip009 (token-id uint))
    (get-owner token-id)
)

(define-public (transfer-sip009 (token-id uint) (sender principal) (recipient principal))
    (transfer token-id sender recipient)
)
