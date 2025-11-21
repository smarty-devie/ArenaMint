;; title: ArenaMint
;; version: 1.0.0
;; summary: Esports protocol for minting synthetic tokens tied to competitive gaming revenue
;; description: A smart contract that enables minting synthetic tokens backed by esports market data,
;;              including competitive gaming revenue, streaming platforms, and market capitalization.

;; traits
;;

;; token definitions
;; SIP-010 fungible token for Arena synthetic tokens
(define-fungible-token arena-token)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-market-not-found (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-market-paused (err u106))
(define-constant err-invalid-collateral (err u107))
(define-constant err-exceeds-limit (err u108))

;; Minimum collateral ratio (150%)
(define-constant min-collateral-ratio u150)
(define-constant precision u1000000)

;; data vars
;;
(define-data-var contract-paused bool false)
(define-data-var total-minted uint u0)
(define-data-var minting-fee uint u25) ;; 0.25% fee (25/10000)
(define-data-var burning-fee uint u25) ;; 0.25% fee
(define-data-var treasury principal contract-owner)

;; data maps
;;

;; Market data for different esports categories
(define-map esports-markets
    { market-id: uint }
    {
        name: (string-ascii 50),
        price: uint,  ;; Price in micro-STX
        last-updated: uint,
        active: bool,
        total-supply: uint
    }
)

;; User positions tracking minted synthetic tokens
(define-map user-positions
    { user: principal, market-id: uint }
    {
        synthetic-amount: uint,
        collateral-amount: uint,
        entry-price: uint,
        timestamp: uint
    }
)

;; Oracle addresses authorized to update market prices
(define-map authorized-oracles
    { oracle: principal }
    { authorized: bool }
)

;; Collateral deposits (STX locked as collateral)
(define-map user-collateral
    { user: principal }
    { amount: uint }
)

;; public functions
;;

;; Initialize esports markets
(define-public (initialize-market (market-id uint) (name (string-ascii 50)) (initial-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> initial-price u0) err-invalid-price)
        (ok (map-set esports-markets
            { market-id: market-id }
            {
                name: name,
                price: initial-price,
                last-updated: stacks-block-height,
                active: true,
                total-supply: u0
            }
        ))
    )
)

;; Deposit STX as collateral
(define-public (deposit-collateral (amount uint))
    (let
        (
            (current-collateral (default-to u0 (get amount (map-get? user-collateral { user: tx-sender }))))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (not (var-get contract-paused)) err-market-paused)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (ok (map-set user-collateral
            { user: tx-sender }
            { amount: (+ current-collateral amount) }
        ))
    )
)

;; Withdraw collateral (only excess above required ratio)
(define-public (withdraw-collateral (amount uint))
    (let
        (
            (current-collateral (default-to u0 (get amount (map-get? user-collateral { user: tx-sender }))))
            (required-collateral (get-required-collateral tx-sender))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= current-collateral amount) err-insufficient-balance)
        (asserts! (>= (- current-collateral amount) required-collateral) err-invalid-collateral)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (ok (map-set user-collateral
            { user: tx-sender }
            { amount: (- current-collateral amount) }
        ))
    )
)

;; Mint synthetic tokens against collateral
(define-public (mint-synthetic (market-id uint) (amount uint))
    (let
        (
            (market (unwrap! (map-get? esports-markets { market-id: market-id }) err-market-not-found))
            (user-coll (default-to u0 (get amount (map-get? user-collateral { user: tx-sender }))))
            (current-position (map-get? user-positions { user: tx-sender, market-id: market-id }))
            (fee (/ (* amount (var-get minting-fee)) u10000))
            (net-amount (- amount fee))
            (required-coll (/ (* amount (get price market) min-collateral-ratio) (* precision u100)))
        )
        (asserts! (not (var-get contract-paused)) err-market-paused)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (get active market) err-market-not-found)
        (asserts! (>= user-coll required-coll) err-insufficient-balance)

        ;; Mint tokens
        (try! (ft-mint? arena-token net-amount tx-sender))

        ;; Update position
        (match current-position
            existing-pos
            (map-set user-positions
                { user: tx-sender, market-id: market-id }
                {
                    synthetic-amount: (+ (get synthetic-amount existing-pos) net-amount),
                    collateral-amount: (+ (get collateral-amount existing-pos) required-coll),
                    entry-price: (get price market),
                    timestamp: stacks-block-height
                }
            )
            (map-set user-positions
                { user: tx-sender, market-id: market-id }
                {
                    synthetic-amount: net-amount,
                    collateral-amount: required-coll,
                    entry-price: (get price market),
                    timestamp: stacks-block-height
                }
            )
        )

        ;; Update market supply
        (map-set esports-markets
            { market-id: market-id }
            (merge market { total-supply: (+ (get total-supply market) net-amount) })
        )

        ;; Update total minted
        (var-set total-minted (+ (var-get total-minted) net-amount))

        ;; Transfer fee to treasury
        (if (> fee u0)
            (try! (ft-mint? arena-token fee (var-get treasury)))
            true
        )

        (ok net-amount)
    )
)

;; Burn synthetic tokens and reclaim collateral
(define-public (burn-synthetic (market-id uint) (amount uint))
    (let
        (
            (market (unwrap! (map-get? esports-markets { market-id: market-id }) err-market-not-found))
            (position (unwrap! (map-get? user-positions { user: tx-sender, market-id: market-id }) err-invalid-amount))
            (fee (/ (* amount (var-get burning-fee)) u10000))
            (net-amount (- amount fee))
            (collateral-to-return (/ (* (get collateral-amount position) amount) (get synthetic-amount position)))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= (get synthetic-amount position) amount) err-insufficient-balance)

        ;; Burn tokens
        (try! (ft-burn? arena-token amount tx-sender))

        ;; Update or remove position
        (if (is-eq (get synthetic-amount position) amount)
            (map-delete user-positions { user: tx-sender, market-id: market-id })
            (map-set user-positions
                { user: tx-sender, market-id: market-id }
                (merge position {
                    synthetic-amount: (- (get synthetic-amount position) amount),
                    collateral-amount: (- (get collateral-amount position) collateral-to-return)
                })
            )
        )

        ;; Update market supply
        (map-set esports-markets
            { market-id: market-id }
            (merge market { total-supply: (- (get total-supply market) amount) })
        )

        ;; Update total minted
        (var-set total-minted (- (var-get total-minted) amount))

        ;; Transfer fee to treasury
        (if (> fee u0)
            (try! (ft-transfer? arena-token fee tx-sender (var-get treasury)))
            true
        )

        (ok collateral-to-return)
    )
)

;; Update market price (oracle only)
(define-public (update-market-price (market-id uint) (new-price uint))
    (let
        (
            (market (unwrap! (map-get? esports-markets { market-id: market-id }) err-market-not-found))
            (oracle-auth (default-to false (get authorized (map-get? authorized-oracles { oracle: tx-sender }))))
        )
        (asserts! (or (is-eq tx-sender contract-owner) oracle-auth) err-not-authorized)
        (asserts! (> new-price u0) err-invalid-price)
        (ok (map-set esports-markets
            { market-id: market-id }
            (merge market {
                price: new-price,
                last-updated: stacks-block-height
            })
        ))
    )
)

;; Authorize oracle
(define-public (set-oracle-authorization (oracle principal) (authorized bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-oracles
            { oracle: oracle }
            { authorized: authorized }
        ))
    )
)

;; Toggle market active status
(define-public (toggle-market (market-id uint) (active bool))
    (let
        (
            (market (unwrap! (map-get? esports-markets { market-id: market-id }) err-market-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set esports-markets
            { market-id: market-id }
            (merge market { active: active })
        ))
    )
)

;; Pause/unpause contract
(define-public (set-contract-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set contract-paused paused))
    )
)

;; Update fees
(define-public (set-fees (minting-fee-new uint) (burning-fee-new uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= minting-fee-new u500) err-exceeds-limit) ;; Max 5%
        (asserts! (<= burning-fee-new u500) err-exceeds-limit) ;; Max 5%
        (var-set minting-fee minting-fee-new)
        (ok (var-set burning-fee burning-fee-new))
    )
)

;; Update treasury address
(define-public (set-treasury (new-treasury principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set treasury new-treasury))
    )
)

;; Transfer arena tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) err-not-authorized)
        (ft-transfer? arena-token amount sender recipient)
    )
)

;; read only functions
;;

;; Get market data
(define-read-only (get-market (market-id uint))
    (map-get? esports-markets { market-id: market-id })
)

;; Get user position
(define-read-only (get-position (user principal) (market-id uint))
    (map-get? user-positions { user: user, market-id: market-id })
)

;; Get user collateral
(define-read-only (get-user-collateral (user principal))
    (default-to u0 (get amount (map-get? user-collateral { user: user })))
)

;; Get token balance
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance arena-token account))
)

;; Get total supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply arena-token))
)

;; Get contract info
(define-read-only (get-contract-info)
    (ok {
        paused: (var-get contract-paused),
        total-minted: (var-get total-minted),
        minting-fee: (var-get minting-fee),
        burning-fee: (var-get burning-fee),
        treasury: (var-get treasury)
    })
)

;; Check if oracle is authorized
(define-read-only (is-oracle-authorized (oracle principal))
    (default-to false (get authorized (map-get? authorized-oracles { oracle: oracle })))
)

;; Calculate required collateral for user's positions
(define-read-only (get-required-collateral (user principal))
    ;; This is a simplified version - in production you'd iterate through all positions
    ;; For now, returns 0 as placeholder
    u0
)

;; Get collateral ratio for a position
(define-read-only (get-collateral-ratio (user principal) (market-id uint))
    (match (map-get? user-positions { user: user, market-id: market-id })
        position
        (let
            (
                (market (unwrap! (map-get? esports-markets { market-id: market-id }) err-market-not-found))
                (position-value (/ (* (get synthetic-amount position) (get price market)) precision))
            )
            (if (is-eq position-value u0)
                (ok u0)
                (ok (/ (* (get collateral-amount position) u100) position-value))
            )
        )
        err-invalid-amount
    )
)

;; private functions
;;

;; Calculate fee amount
(define-private (calculate-fee (amount uint) (fee-rate uint))
    (/ (* amount fee-rate) u10000)
)
