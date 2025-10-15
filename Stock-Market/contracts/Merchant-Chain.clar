;; Peer-to-Peer Marketplace Smart Contract
;; A decentralized e-commerce platform enabling direct transactions between buyers and sellers
;; with automated escrow, dispute resolution, product reviews, and transparent fee management

;; Contract deployer becomes the platform administrator
(define-constant contract-owner tx-sender)

;; Business logic constraints
(define-constant max-products-per-seller u100)
(define-constant max-orders-per-buyer u500)
(define-constant max-fee-percentage u1000)
(define-constant refund-window-blocks u100)
(define-constant min-rating u1)
(define-constant max-rating u5)
(define-constant basis-points-divisor u10000)

;; Error codes for authorization failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-PRICE (err u101))
(define-constant ERR-INVALID-QUANTITY (err u102))
(define-constant ERR-PRODUCT-NOT-FOUND (err u103))
(define-constant ERR-ORDER-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INSUFFICIENT-STOCK (err u106))
(define-constant ERR-ORDER-ALREADY-FULFILLED (err u107))
(define-constant ERR-ORDER-ALREADY-CANCELLED (err u108))
(define-constant ERR-FORBIDDEN-ACTION (err u109))
(define-constant ERR-INVALID-ORDER-STATE (err u110))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u111))
(define-constant ERR-INVALID-ADDRESS (err u112))
(define-constant ERR-REFUND-FAILED (err u113))
(define-constant ERR-INVALID-RATING (err u114))
(define-constant ERR-PLATFORM-SUSPENDED (err u115))
(define-constant ERR-INVALID-FEE (err u116))
(define-constant ERR-COLLECTION-OVERFLOW (err u117))
(define-constant ERR-NO-FEES-AVAILABLE (err u118))
(define-constant ERR-INVALID-INPUT (err u119))
(define-constant ERR-PRODUCT-INACTIVE (err u120))
(define-constant ERR-REFUND-EXPIRED (err u121))

;; Global state variables tracking platform metrics
(define-data-var next-product-id uint u1)
(define-data-var next-order-id uint u1)
(define-data-var platform-fee-rate uint u250)
(define-data-var accumulated-fees uint u0)
(define-data-var platform-paused bool false)

;; Product catalog storing all marketplace listings
(define-map products
    uint
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        price: uint,
        stock: uint,
        seller: principal,
        active: bool,
        total-sold: uint,
        created-at: uint
    }
)

;; Order registry tracking all purchase transactions
(define-map orders
    uint
    {
        product-id: uint,
        buyer: principal,
        quantity: uint,
        total-amount: uint,
        status: (string-ascii 20),
        created-at: uint,
        fulfilled-at: (optional uint),
        shipping-address: (string-ascii 100),
        fee-amount: uint
    }
)

;; Buyer order history for tracking purchase records
(define-map buyer-orders principal (list 500 uint))

;; Seller product listings for inventory management
(define-map seller-products principal (list 100 uint))

;; Product reviews enabling customer feedback
(define-map reviews
    {product-id: uint, reviewer: principal}
    {
        rating: uint,
        comment: (string-ascii 200),
        timestamp: uint
    }
)

;; Read product details from catalog
(define-read-only (get-product (product-id uint))
    (map-get? products product-id)
)

;; Read order details from registry
(define-read-only (get-order (order-id uint))
    (map-get? orders order-id)
)

;; Retrieve all orders for a specific buyer
(define-read-only (get-buyer-order-history (buyer principal))
    (default-to (list) (map-get? buyer-orders buyer))
)

;; Retrieve all products listed by a seller
(define-read-only (get-seller-product-list (seller principal))
    (default-to (list) (map-get? seller-products seller))
)

;; Get current platform commission rate
(define-read-only (get-platform-fee)
    (var-get platform-fee-rate)
)

;; Get total fees collected by platform
(define-read-only (get-total-fees)
    (var-get accumulated-fees)
)

;; Check if marketplace operations are paused
(define-read-only (is-platform-paused)
    (var-get platform-paused)
)

;; Retrieve customer review for a product
(define-read-only (get-product-review (product-id uint) (reviewer principal))
    (map-get? reviews {product-id: product-id, reviewer: reviewer})
)

;; Get next available product identifier
(define-read-only (get-next-product-id)
    (var-get next-product-id)
)

;; Get next available order identifier
(define-read-only (get-next-order-id)
    (var-get next-order-id)
)

;; Verify caller is contract administrator
(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

;; Verify caller owns the specified product
(define-private (is-product-owner (product-id uint))
    (match (get-product product-id)
        product (is-eq tx-sender (get seller product))
        false
    )
)

;; Verify caller placed the specified order
(define-private (is-order-owner (order-id uint))
    (match (get-order order-id)
        order (is-eq tx-sender (get buyer order))
        false
    )
)

;; Calculate platform commission from sale amount
(define-private (compute-fee (amount uint))
    (/ (* amount (var-get platform-fee-rate)) basis-points-divisor)
)

;; Calculate seller payout after deducting fees
(define-private (compute-seller-payout (amount uint))
    (- amount (compute-fee amount))
)

;; Add order to buyer's purchase history
(define-private (record-buyer-order (buyer principal) (order-id uint))
    (let ((current-orders (get-buyer-order-history buyer)))
        (map-set buyer-orders buyer
            (unwrap! (as-max-len? (append current-orders order-id) u500)
                     ERR-COLLECTION-OVERFLOW)
        )
        (ok true)
    )
)

;; Add product to seller's inventory list
(define-private (record-seller-product (seller principal) (product-id uint))
    (let ((current-products (get-seller-product-list seller)))
        (map-set seller-products seller
            (unwrap! (as-max-len? (append current-products product-id) u100)
                     ERR-COLLECTION-OVERFLOW)
        )
        (ok true)
    )
)

;; Validate product name is not empty
(define-private (valid-name (name (string-ascii 50)))
    (> (len name) u0)
)

;; Validate product description is not empty
(define-private (valid-description (desc (string-ascii 200)))
    (> (len desc) u0)
)

;; Validate shipping address is not empty
(define-private (valid-address (addr (string-ascii 100)))
    (> (len addr) u0)
)

;; Validate review comment is not empty
(define-private (valid-comment (comment (string-ascii 200)))
    (> (len comment) u0)
)

;; Verify product exists in catalog
(define-private (product-exists (product-id uint))
    (and (>= product-id u1) (< product-id (var-get next-product-id)))
)

;; Verify rating is within allowed range
(define-private (valid-rating (rating uint))
    (and (>= rating min-rating) (<= rating max-rating))
)

;; Ensure marketplace is not suspended
(define-private (require-active-platform)
    (begin
        (asserts! (not (var-get platform-paused)) ERR-PLATFORM-SUSPENDED)
        (ok true)
    )
)

;; Create new product listing in marketplace
(define-public (create-product
    (name (string-ascii 50))
    (description (string-ascii 200))
    (price uint)
    (initial-stock uint))
    (let
        (
            (product-id (var-get next-product-id))
        )
        (try! (require-active-platform))
        (asserts! (> price u0) ERR-INVALID-PRICE)
        (asserts! (> initial-stock u0) ERR-INVALID-QUANTITY)
        (asserts! (valid-name name) ERR-INVALID-INPUT)
        (asserts! (valid-description description) ERR-INVALID-INPUT)

        (map-set products product-id {
            name: name,
            description: description,
            price: price,
            stock: initial-stock,
            seller: tx-sender,
            active: true,
            total-sold: u0,
            created-at: block-height
        })

        (try! (record-seller-product tx-sender product-id))
        (var-set next-product-id (+ product-id u1))
        (ok product-id)
    )
)

;; Update inventory levels for existing product
(define-public (update-stock (product-id uint) (new-stock uint))
    (let
        (
            (product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (is-product-owner product-id) ERR-FORBIDDEN-ACTION)
        (try! (require-active-platform))

        (map-set products product-id
            (merge product {stock: new-stock})
        )
        (ok true)
    )
)

;; Modify pricing for existing product
(define-public (update-price (product-id uint) (new-price uint))
    (let
        (
            (product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (is-product-owner product-id) ERR-FORBIDDEN-ACTION)
        (asserts! (> new-price u0) ERR-INVALID-PRICE)
        (try! (require-active-platform))

        (map-set products product-id
            (merge product {price: new-price})
        )
        (ok true)
    )
)

;; Deactivate product listing from marketplace
(define-public (deactivate-product (product-id uint))
    (let
        (
            (product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (is-product-owner product-id) ERR-FORBIDDEN-ACTION)

        (map-set products product-id
            (merge product {active: false})
        )
        (ok true)
    )
)

;; Reactivate previously deactivated product
(define-public (activate-product (product-id uint))
    (let
        (
            (product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (is-product-owner product-id) ERR-FORBIDDEN-ACTION)

        (map-set products product-id
            (merge product {active: true})
        )
        (ok true)
    )
)

;; Place purchase order with escrow payment
(define-public (place-order
    (product-id uint)
    (quantity uint)
    (shipping-address (string-ascii 100)))
    (let
        (
            (product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND))
            (total-cost (* (get price product) quantity))
            (fee (compute-fee total-cost))
            (seller-amount (compute-seller-payout total-cost))
            (order-id (var-get next-order-id))
        )
        (try! (require-active-platform))
        (asserts! (get active product) ERR-PRODUCT-INACTIVE)
        (asserts! (> quantity u0) ERR-INVALID-QUANTITY)
        (asserts! (<= quantity (get stock product)) ERR-INSUFFICIENT-STOCK)
        (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR-INSUFFICIENT-FUNDS)
        (asserts! (product-exists product-id) ERR-INVALID-INPUT)
        (asserts! (valid-address shipping-address) ERR-INVALID-INPUT)

        (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))

        (map-set orders order-id {
            product-id: product-id,
            buyer: tx-sender,
            quantity: quantity,
            total-amount: total-cost,
            status: "pending",
            created-at: block-height,
            fulfilled-at: none,
            shipping-address: shipping-address,
            fee-amount: fee
        })

        (map-set products product-id
            (merge product {
                stock: (- (get stock product) quantity),
                total-sold: (+ (get total-sold product) quantity)
            })
        )

        (try! (record-buyer-order tx-sender order-id))
        (var-set next-order-id (+ order-id u1))
        (var-set accumulated-fees (+ (var-get accumulated-fees) fee))
        (ok order-id)
    )
)

;; Fulfill order and release payment to seller
(define-public (fulfill-order (order-id uint))
    (let
        (
            (order (unwrap! (get-order order-id) ERR-ORDER-NOT-FOUND))
            (product (unwrap! (get-product (get product-id order)) ERR-PRODUCT-NOT-FOUND))
            (payout (compute-seller-payout (get total-amount order)))
        )
        (asserts! (is-eq tx-sender (get seller product)) ERR-FORBIDDEN-ACTION)
        (asserts! (is-eq (get status order) "pending") ERR-INVALID-ORDER-STATE)

        (try! (as-contract (stx-transfer? payout tx-sender (get seller product))))

        (map-set orders order-id
            (merge order {
                status: "fulfilled",
                fulfilled-at: (some block-height)
            })
        )
        (ok true)
    )
)

;; Cancel pending order and refund buyer
(define-public (cancel-order (order-id uint))
    (let
        (
            (order (unwrap! (get-order order-id) ERR-ORDER-NOT-FOUND))
            (product (unwrap! (get-product (get product-id order)) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (is-order-owner order-id) ERR-FORBIDDEN-ACTION)
        (asserts! (is-eq (get status order) "pending") ERR-INVALID-ORDER-STATE)

        (try! (as-contract (stx-transfer? (get total-amount order) tx-sender (get buyer order))))

        (map-set products (get product-id order)
            (merge product {
                stock: (+ (get stock product) (get quantity order)),
                total-sold: (- (get total-sold product) (get quantity order))
            })
        )

        (map-set orders order-id
            (merge order {status: "cancelled"})
        )

        (var-set accumulated-fees (- (var-get accumulated-fees) (get fee-amount order)))
        (ok true)
    )
)

;; Request refund for fulfilled order within window
(define-public (refund-order (order-id uint))
    (let
        (
            (order (unwrap! (get-order order-id) ERR-ORDER-NOT-FOUND))
            (product (unwrap! (get-product (get product-id order)) ERR-PRODUCT-NOT-FOUND))
            (fulfillment-time (unwrap! (get fulfilled-at order) ERR-INVALID-ORDER-STATE))
        )
        (asserts! (is-order-owner order-id) ERR-FORBIDDEN-ACTION)
        (asserts! (is-eq (get status order) "fulfilled") ERR-INVALID-ORDER-STATE)
        (asserts! (< (- block-height fulfillment-time) refund-window-blocks) ERR-REFUND-EXPIRED)

        (try! (as-contract (stx-transfer? (get total-amount order) tx-sender (get buyer order))))

        (map-set orders order-id
            (merge order {status: "refunded"})
        )
        (ok true)
    )
)

;; Submit review and rating for purchased product
(define-public (submit-review
    (product-id uint)
    (rating uint)
    (comment (string-ascii 200)))
    (let
        (
            (product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (valid-rating rating) ERR-INVALID-RATING)
        (asserts! (product-exists product-id) ERR-INVALID-INPUT)
        (asserts! (valid-comment comment) ERR-INVALID-INPUT)

        (map-set reviews
            {product-id: product-id, reviewer: tx-sender}
            {
                rating: rating,
                comment: comment,
                timestamp: block-height
            }
        )
        (ok true)
    )
)

;; Update platform commission rate
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= new-fee max-fee-percentage) ERR-INVALID-FEE)
        (var-set platform-fee-rate new-fee)
        (ok true)
    )
)

;; Pause all marketplace operations
(define-public (pause-platform)
    (begin
        (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (var-set platform-paused true)
        (ok true)
    )
)

;; Resume marketplace operations
(define-public (unpause-platform)
    (begin
        (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (var-set platform-paused false)
        (ok true)
    )
)

;; Withdraw accumulated platform fees
(define-public (withdraw-fees)
    (let
        (
            (total-fees (var-get accumulated-fees))
        )
        (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> total-fees u0) ERR-NO-FEES-AVAILABLE)

        (try! (as-contract (stx-transfer? total-fees tx-sender contract-owner)))
        (var-set accumulated-fees u0)
        (ok total-fees)
    )
)

;; Emergency cancellation by platform administrator
(define-public (admin-cancel-order (order-id uint))
    (let
        (
            (order (unwrap! (get-order order-id) ERR-ORDER-NOT-FOUND))
            (product (unwrap! (get-product (get product-id order)) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get status order) "pending") ERR-INVALID-ORDER-STATE)

        (try! (as-contract (stx-transfer? (get total-amount order) tx-sender (get buyer order))))

        (map-set products (get product-id order)
            (merge product {
                stock: (+ (get stock product) (get quantity order)),
                total-sold: (- (get total-sold product) (get quantity order))
            })
        )

        (map-set orders order-id
            (merge order {status: "cancelled"})
        )

        (var-set accumulated-fees (- (var-get accumulated-fees) (get fee-amount order)))
        (ok true)
    )
)