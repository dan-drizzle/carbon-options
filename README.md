# Carbon Options

A Clarity smart contract providing options trading on carbon credit prices for advanced hedging strategies on the Stacks blockchain.

## Description

Carbon Options enables users to create, trade, and exercise call and put options on carbon credit prices. This contract provides sophisticated financial instruments for hedging against price volatility in carbon credit markets, allowing market participants to manage risk and speculate on future carbon credit prices.

## Features

- **Option Creation**: Create call and put options with customizable parameters (strike price, premium, expiry, carbon amount)
- **Option Trading**: Purchase existing options from current holders via secondary market
- **Option Exercise**: Exercise in-the-money options to realize profits based on current carbon prices
- **Price Oracle**: Simulated price oracle for carbon credit price updates (owner-controlled)
- **Position Tracking**: Track user option positions and activity
- **Profit Calculation**: Calculate potential profits and check if options are in-the-money
- **Expiry Management**: Close expired options to clean up inactive positions
- **Contract Control**: Pause/unpause functionality for emergency situations
- **Dual Option Types**: Support for both call options (bullish) and put options (bearish)

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Contract**: `carbon-options.clar`

### Data Structures

#### Option Structure
```clarity
{
    creator: principal,       // Original option creator
    holder: principal,        // Current option holder
    option-type: bool,        // true = call, false = put
    strike-price: uint,       // Exercise price in micro-units
    premium: uint,            // Cost to purchase option
    expiry-block: uint,       // Block height when option expires
    carbon-amount: uint,      // Amount of carbon credits in tonnes
    exercised: bool,          // Whether option has been exercised
    created-at: uint         // Block height when created
}
```

#### Price Units
- All prices are denominated in micro-units (1 STX = 1,000,000 micro-STX)
- Carbon amounts are measured in tonnes
- Settlement amounts are calculated as: `(price_difference * carbon_amount)`

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Option not found |
| u102 | err-already-exists | Operation conflicts with existing state |
| u103 | err-expired | Option has expired |
| u104 | err-not-expired | Option has not yet expired |
| u105 | err-invalid-price | Invalid price value |
| u106 | err-insufficient-payment | Insufficient payment provided |
| u107 | err-not-authorized | Caller not authorized |
| u108 | err-option-exercised | Option already exercised |
| u109 | err-invalid-option-type | Invalid option type specified |
| u110 | err-invalid-expiry | Invalid expiry block height |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- Node.js v18+
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd carbon-options
```

2. Navigate to the contract directory:
```bash
cd carbon-options_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Run tests with coverage:
```bash
npm run test:report
```

## Usage Examples

### Creating a Call Option

```clarity
;; Create a call option with:
;; - Strike price: 1,200,000 micro-units
;; - Premium: 50,000 micro-units
;; - Expiry: block 1000
;; - Carbon amount: 100 tonnes
(contract-call? .carbon-options create-option
    true           ;; Call option
    u1200000       ;; Strike price
    u50000         ;; Premium
    u1000          ;; Expiry block
    u100)          ;; Carbon amount
```

### Creating a Put Option

```clarity
;; Create a put option with:
;; - Strike price: 800,000 micro-units
;; - Premium: 40,000 micro-units
;; - Expiry: block 2000
;; - Carbon amount: 50 tonnes
(contract-call? .carbon-options create-option
    false          ;; Put option
    u800000        ;; Strike price
    u40000         ;; Premium
    u2000          ;; Expiry block
    u50)           ;; Carbon amount
```

### Purchasing an Option

```clarity
;; Purchase option with ID 0
;; Premium will be transferred from buyer to current holder
(contract-call? .carbon-options purchase-option u0)
```

### Exercising an Option

```clarity
;; Exercise option with ID 0
;; Only works if option is in-the-money and not expired
(contract-call? .carbon-options exercise-option u0)
```

### Checking Option Profit

```clarity
;; Get potential profit for option ID 0
(contract-call? .carbon-options get-option-profit u0)
```

### Checking if In-The-Money

```clarity
;; Check if option ID 0 is in-the-money
(contract-call? .carbon-options is-in-the-money u0)
```

## Contract Functions Documentation

### Public Functions

#### create-option
```clarity
(define-public (create-option
    (option-type bool)
    (strike-price uint)
    (premium uint)
    (expiry-block uint)
    (carbon-amount uint)))
```
Creates a new option contract with the specified parameters.

**Parameters:**
- `option-type`: `true` for call option, `false` for put option
- `strike-price`: Price at which the option can be exercised (in micro-units)
- `premium`: Cost to purchase the option (in micro-units)
- `expiry-block`: Block height at which the option expires
- `carbon-amount`: Amount of carbon credits in tonnes

**Returns:** `(ok option-id)` on success

**Requirements:**
- Contract must not be paused
- Strike price must be greater than 0
- Premium must be greater than 0
- Carbon amount must be greater than 0
- Expiry block must be in the future

#### purchase-option
```clarity
(define-public (purchase-option (option-id uint)))
```
Purchases an existing option from its current holder.

**Parameters:**
- `option-id`: ID of the option to purchase

**Returns:** `(ok true)` on success

**Requirements:**
- Contract must not be paused
- Option must exist
- Option must not be exercised
- Option must not be expired
- Buyer must not be the current holder
- Buyer must have sufficient STX for premium

**Effects:**
- Transfers premium from buyer to current holder
- Updates option holder to buyer
- Updates user-options tracking maps

#### exercise-option
```clarity
(define-public (exercise-option (option-id uint)))
```
Exercises an option if it is in-the-money.

**Parameters:**
- `option-id`: ID of the option to exercise

**Returns:** `(ok settlement-amount)` on success

**Requirements:**
- Contract must not be paused
- Caller must be the current holder
- Option must not already be exercised
- Option must not be expired
- Option must be in-the-money

**Effects:**
- Calculates settlement based on option type:
  - **Call**: If current price > strike price, settlement = (current price - strike price) × carbon amount
  - **Put**: If current price < strike price, settlement = (strike price - current price) × carbon amount
- Transfers settlement amount from creator to holder
- Marks option as exercised

#### close-expired-option
```clarity
(define-public (close-expired-option (option-id uint)))
```
Closes an expired option for cleanup.

**Parameters:**
- `option-id`: ID of the option to close

**Returns:** `(ok true)` on success

**Requirements:**
- Current block height must be >= expiry block
- Option must not already be exercised

#### update-carbon-price
```clarity
(define-public (update-carbon-price (new-price uint)))
```
Updates the current carbon credit price. Owner-only function simulating a price oracle.

**Parameters:**
- `new-price`: New carbon credit price (in micro-units)

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be contract owner
- New price must be greater than 0

#### set-contract-paused
```clarity
(define-public (set-contract-paused (paused bool)))
```
Pauses or unpauses the contract. Owner-only function.

**Parameters:**
- `paused`: `true` to pause, `false` to unpause

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be contract owner

### Read-Only Functions

#### get-option
```clarity
(define-read-only (get-option (option-id uint)))
```
Retrieves option details by ID.

**Parameters:**
- `option-id`: ID of the option to query

**Returns:** Option data or `none` if not found

#### get-current-carbon-price
```clarity
(define-read-only (get-current-carbon-price))
```
Returns the current carbon credit price.

**Returns:** `(ok current-price)`

#### get-option-nonce
```clarity
(define-read-only (get-option-nonce))
```
Returns the next option ID to be assigned.

**Returns:** `(ok nonce)`

#### is-paused
```clarity
(define-read-only (is-paused))
```
Checks if the contract is currently paused.

**Returns:** `(ok paused-status)`

#### has-active-option
```clarity
(define-read-only (has-active-option (user principal) (option-id uint)))
```
Checks if a user has an active position in a specific option.

**Parameters:**
- `user`: Principal to check
- `option-id`: Option ID to check

**Returns:** `{ active: bool }`

#### get-option-profit
```clarity
(define-read-only (get-option-profit (option-id uint)))
```
Calculates the current potential profit for an option.

**Parameters:**
- `option-id`: ID of the option to analyze

**Returns:** `(ok profit-amount)` or error

#### is-in-the-money
```clarity
(define-read-only (is-in-the-money (option-id uint)))
```
Checks if an option is currently in-the-money.

**Parameters:**
- `option-id`: ID of the option to check

**Returns:** `(ok bool)` or error

**Logic:**
- **Call option**: In-the-money if current price > strike price
- **Put option**: In-the-money if current price < strike price

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply -p testnet
```

3. Verify deployment:
```bash
clarinet deployments check -p testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Review and test thoroughly on testnet first

3. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

4. After deployment, verify contract state:
```bash
clarinet console
```

### Post-Deployment Steps

1. Set initial carbon price using `update-carbon-price`
2. Verify contract is not paused
3. Test option creation with small amounts
4. Monitor for any issues

## Security Considerations

### Important Notes

1. **Price Oracle**: The current implementation uses an owner-controlled price feed via `update-carbon-price`. For production use, integrate with a decentralized oracle network (e.g., Redstone, Chainlink) to prevent price manipulation.

2. **Collateral Management**: The contract assumes creators have sufficient STX to cover potential settlements. Consider implementing:
   - Collateral escrow during option creation
   - Margin requirements
   - Automated liquidation mechanisms

3. **Access Control**:
   - Only the contract owner can update carbon prices
   - Only the contract owner can pause/unpause the contract
   - Option holders must be the transaction sender to exercise options

4. **Option Exercise**:
   - Options can only be exercised if in-the-money
   - Settlement is transferred directly from creator to holder
   - Ensure creators maintain adequate balances to prevent exercise failures

5. **Block Height Expiry**: Options expire based on block height, not timestamps. Consider block time variance when setting expiry blocks.

6. **Premium Transfers**: When purchasing options, ensure you have sufficient STX balance to cover the premium before calling `purchase-option`.

7. **Testing**: Thoroughly test all functions on devnet and testnet before mainnet deployment. Run comprehensive test suite:
```bash
npm run test:report
```

### Known Limitations

- No automated market maker for option pricing
- No built-in collateral escrow system
- Centralized price oracle (owner-controlled)
- No partial exercise functionality
- No option transfer mechanism beyond purchase
- Settlement requires creator to maintain adequate balance

### Recommended Enhancements for Production

1. Integrate decentralized price oracle
2. Implement collateral escrow for option creators
3. Add margin requirements and automated liquidation
4. Implement option pricing models (e.g., Black-Scholes adaptation)
5. Add support for option transfers without premium payment
6. Implement partial exercise functionality
7. Add time-based expiry in addition to block-based
8. Implement automated market making for liquidity

## License

ISC

## Author

Carbon Options Contract Development Team

## Contributing

Contributions are welcome! Please ensure all tests pass before submitting pull requests.

```bash
npm test
```

For major changes, please open an issue first to discuss proposed changes.

## Support

For questions and support, please open an issue in the project repository.
