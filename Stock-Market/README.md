# Peer-to-Peer Marketplace Smart Contract

## Overview

This is a decentralized e-commerce platform smart contract built on the Stacks blockchain using Clarity. It enables direct transactions between buyers and sellers with automated escrow, dispute resolution, product reviews, and transparent fee management.

## Features

- **Product Management**: Sellers can create, update, activate, and deactivate product listings
- **Order Processing**: Automated escrow system for secure transactions
- **Refund System**: Time-limited refund window for fulfilled orders
- **Review System**: Buyers can rate and review products
- **Fee Management**: Configurable platform fees with automatic collection
- **Admin Controls**: Emergency controls and platform pause functionality
- **Transaction History**: Complete order and product tracking

## Contract Constants

### Business Logic
- Maximum products per seller: 100
- Maximum orders per buyer: 500
- Maximum fee percentage: 10% (1000 basis points)
- Refund window: 100 blocks
- Rating range: 1-5 stars
- Basis points divisor: 10,000

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (100)`: Caller lacks required permissions
- `ERR-INVALID-PRICE (101)`: Product price is invalid
- `ERR-INVALID-QUANTITY (102)`: Order quantity is invalid
- `ERR-PRODUCT-NOT-FOUND (103)`: Product does not exist
- `ERR-ORDER-NOT-FOUND (104)`: Order does not exist
- `ERR-INSUFFICIENT-FUNDS (105)`: Buyer has insufficient balance
- `ERR-INSUFFICIENT-STOCK (106)`: Product stock is too low
- `ERR-ORDER-ALREADY-FULFILLED (107)`: Order already completed
- `ERR-ORDER-ALREADY-CANCELLED (108)`: Order already cancelled
- `ERR-FORBIDDEN-ACTION (109)`: Action not permitted for caller
- `ERR-INVALID-ORDER-STATE (110)`: Order status prevents action
- `ERR-PRODUCT-ALREADY-EXISTS (111)`: Product ID already in use
- `ERR-INVALID-ADDRESS (112)`: Shipping address is invalid
- `ERR-REFUND-FAILED (113)`: Refund transaction failed
- `ERR-INVALID-RATING (114)`: Rating outside valid range
- `ERR-PLATFORM-SUSPENDED (115)`: Platform is paused
- `ERR-INVALID-FEE (116)`: Fee rate is invalid
- `ERR-COLLECTION-OVERFLOW (117)`: List capacity exceeded
- `ERR-NO-FEES-AVAILABLE (118)`: No fees to withdraw
- `ERR-INVALID-INPUT (119)`: Input validation failed
- `ERR-PRODUCT-INACTIVE (120)`: Product is not active
- `ERR-REFUND-EXPIRED (121)`: Refund window has closed

## Public Functions

### Product Management

#### create-product
Creates a new product listing in the marketplace.

**Parameters:**
- `name` (string-ascii 50): Product name
- `description` (string-ascii 200): Product description
- `price` (uint): Price in microSTX
- `initial-stock` (uint): Initial inventory quantity

**Returns:** Product ID (uint)

**Requirements:**
- Platform must not be paused
- Price must be greater than 0
- Stock must be greater than 0
- Name and description must be non-empty

#### update-stock
Updates the inventory quantity for an existing product.

**Parameters:**
- `product-id` (uint): Product identifier
- `new-stock` (uint): New stock quantity

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be product owner
- Platform must not be paused

#### update-price
Modifies the price of an existing product.

**Parameters:**
- `product-id` (uint): Product identifier
- `new-price` (uint): New price in microSTX

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be product owner
- New price must be greater than 0
- Platform must not be paused

#### deactivate-product
Removes a product from active marketplace listings.

**Parameters:**
- `product-id` (uint): Product identifier

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be product owner

#### activate-product
Restores a deactivated product to active listings.

**Parameters:**
- `product-id` (uint): Product identifier

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be product owner

### Order Management

#### place-order
Creates a new purchase order with escrow payment.

**Parameters:**
- `product-id` (uint): Product to purchase
- `quantity` (uint): Number of units
- `shipping-address` (string-ascii 100): Delivery address

**Returns:** Order ID (uint)

**Requirements:**
- Platform must not be paused
- Product must be active
- Quantity must be greater than 0
- Sufficient stock available
- Buyer must have sufficient balance
- Valid shipping address

**Process:**
1. Validates product and quantity
2. Transfers payment to escrow
3. Creates order record
4. Updates product inventory
5. Records buyer order history
6. Accumulates platform fees

#### fulfill-order
Completes an order and releases payment to seller.

**Parameters:**
- `order-id` (uint): Order identifier

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be product seller
- Order status must be "pending"

**Process:**
1. Validates order state
2. Calculates seller payout (total minus fees)
3. Transfers funds to seller
4. Updates order status to "fulfilled"

#### cancel-order
Cancels a pending order and refunds the buyer.

**Parameters:**
- `order-id` (uint): Order identifier

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be order buyer
- Order status must be "pending"

**Process:**
1. Validates order state
2. Refunds full amount to buyer
3. Restores product inventory
4. Updates order status to "cancelled"
5. Deducts fees from accumulated total

#### refund-order
Processes a refund for a fulfilled order within the refund window.

**Parameters:**
- `order-id` (uint): Order identifier

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be order buyer
- Order status must be "fulfilled"
- Within refund window (100 blocks from fulfillment)

**Process:**
1. Validates order state and timing
2. Refunds full amount to buyer
3. Updates order status to "refunded"

### Review System

#### submit-review
Submits a rating and review for a product.

**Parameters:**
- `product-id` (uint): Product identifier
- `rating` (uint): Star rating (1-5)
- `comment` (string-ascii 200): Review text

**Returns:** Boolean success indicator

**Requirements:**
- Valid rating (1-5)
- Product must exist
- Non-empty comment

### Platform Administration

#### set-platform-fee
Updates the platform commission rate.

**Parameters:**
- `new-fee` (uint): Fee rate in basis points (max 1000 = 10%)

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be contract owner
- Fee must not exceed maximum

#### pause-platform
Suspends all marketplace operations.

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be contract owner

#### unpause-platform
Resumes marketplace operations.

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be contract owner

#### withdraw-fees
Transfers accumulated platform fees to contract owner.

**Returns:** Total fees withdrawn (uint)

**Requirements:**
- Caller must be contract owner
- Fees available for withdrawal

#### admin-cancel-order
Emergency order cancellation by platform administrator.

**Parameters:**
- `order-id` (uint): Order identifier

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be contract owner
- Order status must be "pending"

**Process:**
1. Refunds buyer
2. Restores inventory
3. Updates order status
4. Adjusts accumulated fees

## Read-Only Functions

- `get-product`: Retrieve product details
- `get-order`: Retrieve order details
- `get-buyer-order-history`: List all orders for a buyer
- `get-seller-product-list`: List all products for a seller
- `get-platform-fee`: Get current fee rate
- `get-total-fees`: Get accumulated fees
- `is-platform-paused`: Check platform status
- `get-product-review`: Retrieve specific review
- `get-next-product-id`: Get next product identifier
- `get-next-order-id`: Get next order identifier

## Data Structures

### Product
```clarity
{
    name: string-ascii 50,
    description: string-ascii 200,
    price: uint,
    stock: uint,
    seller: principal,
    active: bool,
    total-sold: uint,
    created-at: uint
}
```

### Order
```clarity
{
    product-id: uint,
    buyer: principal,
    quantity: uint,
    total-amount: uint,
    status: string-ascii 20,
    created-at: uint,
    fulfilled-at: optional uint,
    shipping-address: string-ascii 100,
    fee-amount: uint
}
```

### Review
```clarity
{
    rating: uint,
    comment: string-ascii 200,
    timestamp: uint
}
```

## Fee Calculation

Platform fees are calculated using basis points:

```
fee = (amount * fee-rate) / 10000
seller-payout = amount - fee
```

Default fee rate: 250 basis points (2.5%)

## Order States

- **pending**: Order placed, awaiting fulfillment
- **fulfilled**: Order completed, payment released
- **cancelled**: Order cancelled, buyer refunded
- **refunded**: Post-fulfillment refund processed

## Security Features

- Escrow system holds funds until fulfillment
- Owner-only administrative functions
- Platform pause mechanism for emergencies
- Input validation on all user-provided data
- Authorization checks on state-changing operations
- Overflow protection on collection limits