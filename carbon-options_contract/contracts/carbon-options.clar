;; title: carbon-options
;; version: 1.0.0
;; summary: Options trading on carbon credit prices for advanced hedging strategies
;; description: This contract enables users to create, trade, and exercise call and put options
;;              on carbon credit prices, allowing for sophisticated hedging strategies.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-expired (err u103))
(define-constant err-not-expired (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-insufficient-payment (err u106))
(define-constant err-not-authorized (err u107))
(define-constant err-option-exercised (err u108))
(define-constant err-invalid-option-type (err u109))
(define-constant err-invalid-expiry (err u110))

;; Option types: true = call, false = put
(define-constant option-type-call true)
(define-constant option-type-put false)

;; data vars
;;
(define-data-var option-nonce uint u0)
(define-data-var contract-paused bool false)
(define-data-var current-carbon-price uint u1000000) ;; Price in micro-units (1 STX = 1,000,000 micro-STX)

;; data maps
;;
;; Option structure
(define-map options
    { option-id: uint }
    {
        creator: principal,
        holder: principal,
        option-type: bool, ;; true = call, false = put
        strike-price: uint,
        premium: uint,
        expiry-block: uint,
        carbon-amount: uint, ;; Amount of carbon credits (in tonnes)
        exercised: bool,
        created-at: uint
    }
)

;; Track user positions
(define-map user-options
    { user: principal, option-id: uint }
    { active: bool }
)

;; public functions
;;

;; Create a new option contract
;; @param option-type: true for call, false for put
;; @param strike-price: the price at which the option can be exercised
;; @param premium: the cost to purchase the option
;; @param expiry-block: the block height at which the option expires
;; @param carbon-amount: amount of carbon credits in tonnes
(define-public (create-option (option-type bool) (strike-price uint) (premium uint) (expiry-block uint) (carbon-amount uint))
    (let
        (
            (option-id (var-get option-nonce))
        )
        ;; Validate inputs
        (asserts! (not (var-get contract-paused)) err-not-authorized)
        (asserts! (> strike-price u0) err-invalid-price)
        (asserts! (> premium u0) err-invalid-price)
        (asserts! (> carbon-amount u0) err-invalid-price)
        (asserts! (> expiry-block stacks-block-height) err-invalid-expiry)

        ;; Store the option
        (map-set options
            { option-id: option-id }
            {
                creator: tx-sender,
                holder: tx-sender,
                option-type: option-type,
                strike-price: strike-price,
                premium: premium,
                expiry-block: expiry-block,
                carbon-amount: carbon-amount,
                exercised: false,
                created-at: stacks-block-height
            }
        )

        ;; Track user option
        (map-set user-options
            { user: tx-sender, option-id: option-id }
            { active: true }
        )

        ;; Increment nonce
        (var-set option-nonce (+ option-id u1))

        (ok option-id)
    )
)

;; Purchase an existing option from its holder
;; @param option-id: the ID of the option to purchase
(define-public (purchase-option (option-id uint))
    (let
        (
            (option-data (unwrap! (map-get? options { option-id: option-id }) err-not-found))
            (premium (get premium option-data))
            (holder (get holder option-data))
        )
        ;; Validate
        (asserts! (not (var-get contract-paused)) err-not-authorized)
        (asserts! (not (get exercised option-data)) err-option-exercised)
        (asserts! (< stacks-block-height (get expiry-block option-data)) err-expired)
        (asserts! (not (is-eq tx-sender holder)) err-already-exists)

        ;; Transfer premium to current holder
        (try! (stx-transfer? premium tx-sender holder))

        ;; Update holder
        (map-set options
            { option-id: option-id }
            (merge option-data { holder: tx-sender })
        )

        ;; Update tracking maps
        (map-set user-options
            { user: holder, option-id: option-id }
            { active: false }
        )
        (map-set user-options
            { user: tx-sender, option-id: option-id }
            { active: true }
        )

        (ok true)
    )
)

;; Exercise an option if conditions are met
;; @param option-id: the ID of the option to exercise
(define-public (exercise-option (option-id uint))
    (let
        (
            (option-data (unwrap! (map-get? options { option-id: option-id }) err-not-found))
            (current-price (var-get current-carbon-price))
            (is-call (get option-type option-data))
            (strike-price (get strike-price option-data))
            (carbon-amount (get carbon-amount option-data))
            (holder (get holder option-data))
            (creator (get creator option-data))
        )
        ;; Validate
        (asserts! (not (var-get contract-paused)) err-not-authorized)
        (asserts! (is-eq tx-sender holder) err-not-authorized)
        (asserts! (not (get exercised option-data)) err-option-exercised)
        (asserts! (< stacks-block-height (get expiry-block option-data)) err-expired)

        ;; Check if option is in the money and calculate settlement
        (let
            (
                (settlement-amount
                    (if is-call
                        ;; Call option: profit if current price > strike price
                        (if (> current-price strike-price)
                            (* (- current-price strike-price) carbon-amount)
                            u0
                        )
                        ;; Put option: profit if current price < strike price
                        (if (< current-price strike-price)
                            (* (- strike-price current-price) carbon-amount)
                            u0
                        )
                    )
                )
            )

            ;; Ensure option is in the money
            (asserts! (> settlement-amount u0) err-invalid-price)

            ;; Transfer settlement from creator to holder
            (try! (stx-transfer? settlement-amount creator holder))

            ;; Mark as exercised
            (map-set options
                { option-id: option-id }
                (merge option-data { exercised: true })
            )

            (ok settlement-amount)
        )
    )
)

;; Close an expired option (cleanup)
;; @param option-id: the ID of the option to close
(define-public (close-expired-option (option-id uint))
    (let
        (
            (option-data (unwrap! (map-get? options { option-id: option-id }) err-not-found))
        )
        ;; Validate
        (asserts! (>= stacks-block-height (get expiry-block option-data)) err-not-expired)
        (asserts! (not (get exercised option-data)) err-option-exercised)

        ;; Mark as exercised (closed) to prevent further actions
        (map-set options
            { option-id: option-id }
            (merge option-data { exercised: true })
        )

        (ok true)
    )
)

;; Update the current carbon price (owner only for price oracle simulation)
;; @param new-price: the new carbon credit price
(define-public (update-carbon-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-price u0) err-invalid-price)
        (var-set current-carbon-price new-price)
        (ok true)
    )
)

;; Pause/unpause the contract (owner only)
;; @param paused: true to pause, false to unpause
(define-public (set-contract-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set contract-paused paused)
        (ok true)
    )
)

;; read only functions
;;

;; Get option details
;; @param option-id: the ID of the option to query
(define-read-only (get-option (option-id uint))
    (map-get? options { option-id: option-id })
)

;; Get current carbon price
(define-read-only (get-current-carbon-price)
    (ok (var-get current-carbon-price))
)

;; Get next option ID
(define-read-only (get-option-nonce)
    (ok (var-get option-nonce))
)

;; Check if contract is paused
(define-read-only (is-paused)
    (ok (var-get contract-paused))
)

;; Check if user has active option
;; @param user: the principal to check
;; @param option-id: the option ID to check
(define-read-only (has-active-option (user principal) (option-id uint))
    (default-to
        { active: false }
        (map-get? user-options { user: user, option-id: option-id })
    )
)

;; Calculate potential profit for an option
;; @param option-id: the ID of the option to analyze
(define-read-only (get-option-profit (option-id uint))
    (let
        (
            (option-data (unwrap! (map-get? options { option-id: option-id }) err-not-found))
            (current-price (var-get current-carbon-price))
            (is-call (get option-type option-data))
            (strike-price (get strike-price option-data))
            (carbon-amount (get carbon-amount option-data))
        )
        (ok
            (if is-call
                ;; Call option profit
                (if (> current-price strike-price)
                    (* (- current-price strike-price) carbon-amount)
                    u0
                )
                ;; Put option profit
                (if (< current-price strike-price)
                    (* (- strike-price current-price) carbon-amount)
                    u0
                )
            )
        )
    )
)

;; Check if option is in the money
;; @param option-id: the ID of the option to check
(define-read-only (is-in-the-money (option-id uint))
    (let
        (
            (option-data (unwrap! (map-get? options { option-id: option-id }) err-not-found))
            (current-price (var-get current-carbon-price))
            (is-call (get option-type option-data))
            (strike-price (get strike-price option-data))
        )
        (ok
            (if is-call
                (> current-price strike-price)
                (< current-price strike-price)
            )
        )
    )
)

;; private functions
;;
