# Parking Space Reservation Smart Contract

A decentralized parking space management system built on the Stacks blockchain using Clarity smart contracts.

## Overview

This smart contract enables peer-to-peer parking space rentals with automated payments, time-slot management, and reservation tracking. Space owners can list their parking spots, while renters can discover and book available spaces with transparent pricing.

## Features

### For Space Owners
- **Register Parking Spaces**: List your parking spot with custom location and hourly rates
- **Dynamic Pricing**: Update pricing and availability status anytime
- **Automatic Payments**: Receive payments instantly when reservations are made (minus 5% platform fee)
- **Earnings Tracking**: Monitor total earnings from your parking space

### For Renters
- **Easy Booking**: Reserve parking spaces by specifying start and end times
- **Availability Checks**: Real-time verification prevents double bookings
- **Flexible Cancellations**: Cancel before start time for 90% refund
- **Reservation History**: Track all your past and current reservations

### Platform Features
- **Time-Slot Management**: Prevents overlapping reservations
- **Automated Payments**: STX transfers handled by smart contract
- **Platform Fee System**: Configurable fee structure (default 5%, max 20%)
- **Decentralized**: No intermediaries, trustless transactions

## Contract Functions

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-parking-space` | Retrieve details of a specific parking space |
| `get-reservation` | Get reservation information by ID |
| `check-availability` | Verify if a space is available for a time slot |
| `get-platform-fee` | View current platform fee percentage |
| `calculate-cost` | Calculate total cost for hours booked |
| `get-user-reservation-count` | Get number of reservations for a user |

### Public Functions

#### Space Management
```clarity
(register-space (location (string-ascii 100)) (price-per-hour uint))
```
Register a new parking space with location and hourly price.

```clarity
(update-space (space-id uint) (price-per-hour uint) (is-active bool))
```
Update pricing and availability status (owner only).

#### Reservations
```clarity
(create-reservation (space-id uint) (start-time uint) (end-time uint))
```
Book a parking space for specified time period. Automatically calculates cost and processes payment.

```clarity
(complete-reservation (reservation-id uint))
```
Mark reservation as complete after end time. Frees up the time slot.

```clarity
(cancel-reservation (reservation-id uint))
```
Cancel reservation before start time. Issues 90% refund to renter.

#### Admin Functions
```clarity
(set-platform-fee (new-fee uint))
```
Update platform fee percentage (contract owner only, max 20%).

```clarity
(withdraw-fees (amount uint))
```
Withdraw accumulated platform fees (contract owner only).

## How It Works

### 1. Registering a Space
```clarity
(contract-call? .parking-reservation register-space "123 Main St, Garage A" u1000000)
```
- Owner lists space with location and price (1 STX per hour = u1000000 micro-STX)
- Receives unique space-id for tracking

### 2. Making a Reservation
```clarity
(contract-call? .parking-reservation create-reservation u1 u1700000000 u1700003600)
```
- Renter specifies space-id, start time, and end time (Unix timestamps)
- Contract validates availability and calculates cost
- Payment automatically transferred: 95% to owner, 5% platform fee
- Time slot marked as unavailable

### 3. Completing or Canceling
```clarity
;; Complete after end time
(contract-call? .parking-reservation complete-reservation u1)

;; Cancel before start time
(contract-call? .parking-reservation cancel-reservation u1)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Function restricted to contract owner |
| u101 | `err-not-found` | Space or reservation not found |
| u102 | `err-already-exists` | Resource already exists |
| u103 | `err-unauthorized` | Caller not authorized |
| u104 | `err-invalid-time` | Invalid time parameters |
| u105 | `err-insufficient-payment` | Payment amount too low |
| u106 | `err-space-occupied` | Time slot already booked |
| u107 | `err-invalid-space` | Invalid space parameters |
| u108 | `err-already-ended` | Reservation already ended |
| u109 | `err-too-early` | Action attempted before allowed time |

## Data Structures

### Parking Space
```clarity
{
  owner: principal,
  location: (string-ascii 100),
  price-per-hour: uint,
  is-active: bool,
  total-earnings: uint
}
```

### Reservation
```clarity
{
  space-id: uint,
  renter: principal,
  start-time: uint,
  end-time: uint,
  total-cost: uint,
  is-active: bool,
  is-completed: bool
}
```

## Payment Structure

- **Total Cost** = `price-per-hour × hours`
- **Platform Fee** = `total-cost × 5%` (default)
- **Owner Receives** = `total-cost - platform-fee`
- **Cancellation Refund** = `total-cost × 90%`

## Security Features

- ✅ Owner-only space updates
- ✅ Authorization checks for cancellations
- ✅ Time validation prevents invalid bookings
- ✅ Double-booking prevention
- ✅ Automated payment escrow
- ✅ Immutable reservation records
- ✅ Platform fee limits (max 20%)

## Use Cases

1. **Residential Parking**: Homeowners rent out driveways during work hours
2. **Commercial Lots**: Businesses monetize unused parking spaces
3. **Event Parking**: Temporary parking for concerts, sports, conferences
4. **Airport Parking**: Long-term parking alternatives
5. **Urban Parking**: P2P parking in high-demand city areas

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract deployer becomes platform admin
3. Users interact via Stacks wallets (Hiro, Xverse)
4. All transactions recorded on-chain

## Future Enhancements

- Multi-day booking support
- Dynamic pricing based on demand
- Reputation system for owners/renters
- GPS verification integration
- Dispute resolution mechanism
- Loyalty rewards program

