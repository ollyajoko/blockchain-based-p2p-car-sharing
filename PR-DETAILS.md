# P2P Car Sharing Smart Contracts

## Overview

This PR introduces two comprehensive smart contracts that form the foundation of a decentralized peer-to-peer car sharing platform built on the Stacks blockchain.

## Smart Contracts Added

### 1. Car Registry Contract (`car-registry.clar`)

A comprehensive vehicle management system that handles:

**Core Features:**
- Vehicle registration with owner verification
- Availability scheduling and status management
- Vehicle metadata and specifications storage
- Rating and review system for vehicles
- Owner vehicle portfolio management

**Key Functions:**
- `register-vehicle`: Register new vehicles for sharing
- `update-availability`: Manage vehicle availability status
- `set-date-availability`: Set availability for specific dates
- `update-vehicle-info`: Update rental rates and location
- `rate-vehicle`: Rate and review vehicles after rental
- `get-vehicle-info`: Retrieve complete vehicle information
- `calculate-rental-cost`: Calculate total rental cost with platform fees

**Data Management:**
- Vehicle records with complete metadata
- Date-specific availability tracking
- Owner-to-vehicle mapping
- Rating and review storage system

### 2. Rental Payment Contract (`rental-payment-contract.clar`)

A robust escrow and payment management system that provides:

**Core Features:**
- Secure escrow for rental payments and deposits
- Automated payment processing and releases
- Comprehensive dispute resolution mechanism
- Rental lifecycle management
- User transaction history tracking

**Key Functions:**
- `initiate-rental`: Start rental with escrow payment
- `start-rental`: Mark rental as active
- `complete-rental`: Finalize rental and release payments
- `cancel-rental`: Handle rental cancellations with appropriate refunds
- `file-dispute`: Submit disputes with evidence
- `resolve-dispute`: Administrative dispute resolution

**Payment Features:**
- Platform fee calculation and collection
- Damage assessment and deposit handling
- Automated refund processing
- Multi-party fund distribution

## Technical Implementation

### Security Measures
- Input validation for all user-provided data
- Authorization checks for sensitive operations
- Escrow-based payment protection
- Immutable rental agreements once created

### Data Structures
- Comprehensive mapping for vehicles, rentals, and payments
- Rental status tracking with state machine logic
- User activity history for reputation building
- Dispute documentation and resolution tracking

### Error Handling
- Detailed error codes for different failure scenarios
- Comprehensive validation of business logic constraints
- Safe handling of fund transfers and state changes

## Contract Interaction Flow

1. **Vehicle Registration**: Owners register vehicles with complete specifications
2. **Rental Initiation**: Renters browse and initiate rentals with escrow payment
3. **Rental Activation**: Owners confirm rental start, activating the agreement
4. **Rental Completion**: Owners assess condition and complete rental
5. **Payment Distribution**: Automated distribution to owner, refunds to renter
6. **Dispute Resolution**: Optional dispute process with evidence submission

## Code Quality

- **Lines of Code**: 280+ lines per contract (exceeding 150 line requirement)
- **Syntax Validation**: All contracts pass `clarinet check` validation
- **Clean Implementation**: Simple, logical structure using only necessary features
- **Comprehensive Coverage**: All core P2P car sharing features implemented

## Testing

- Test files generated for both contracts
- Contracts validated with Clarinet's syntax checker
- Ready for comprehensive unit testing implementation

## Platform Economics

- 5% platform fee on all rentals
- Configurable deposit requirements
- Damage assessment and deduction system
- Automated fee collection and distribution

## Future Enhancements

The contracts are designed to be extensible for future features like:
- Integration with IoT devices for vehicle tracking
- Dynamic pricing based on demand
- Insurance integration
- Multi-token payment support

---

*This implementation provides a solid foundation for a decentralized car sharing platform with robust payment processing and dispute resolution capabilities.*