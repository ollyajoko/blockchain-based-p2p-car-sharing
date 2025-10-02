# Blockchain-Based P2P Car Sharing Platform

## Overview

A decentralized platform for peer-to-peer car rentals and ride-sharing built on the Stacks blockchain using Clarity smart contracts. This platform enables direct transactions between car owners and renters without traditional intermediaries.

## System Architecture

The platform consists of two main smart contracts:

### 1. Car Registry Contract (`car-registry`)
- **Purpose**: Smart contract to register vehicles and manage availability
- **Features**:
  - Vehicle registration with owner verification
  - Availability scheduling and status management
  - Vehicle metadata and specifications storage
  - Location-based vehicle discovery

### 2. Rental Payment Contract (`rental-payment-contract`)
- **Purpose**: Smart contract to handle rental payments and deposits
- **Features**:
  - Secure escrow for rental payments
  - Deposit management and refund processing
  - Automated payment releases based on rental completion
  - Dispute resolution mechanisms

## Key Features

- **Decentralized Vehicle Registry**: Register and manage vehicle listings on-chain
- **Automated Payment Processing**: Smart contract-based escrow and payment system
- **Trustless Transactions**: Eliminate need for centralized authorities
- **Transparent Pricing**: All pricing and fees recorded on blockchain
- **Dispute Resolution**: Built-in mechanisms for handling rental disputes

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contracts**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet test suite

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

1. Clone the repository:
```bash
git clone https://github.com/ollyajoko/blockchain-based-p2p-car-sharing.git
cd blockchain-based-p2p-car-sharing
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Smart Contract Functions

### Car Registry Contract
- `register-vehicle`: Register a new vehicle for sharing
- `update-availability`: Update vehicle availability status
- `get-vehicle-info`: Retrieve vehicle information
- `list-available-vehicles`: Get list of available vehicles

### Rental Payment Contract
- `initiate-rental`: Start a rental agreement with payment
- `complete-rental`: Finalize rental and release payments
- `process-refund`: Handle deposit refunds
- `resolve-dispute`: Manage rental disputes

## Usage Examples

### Registering a Vehicle
```clarity
(contract-call? .car-registry register-vehicle 
  {
    make: "Toyota",
    model: "Camry",
    year: u2022,
    license-plate: "ABC123",
    daily-rate: u50000000
  }
)
```

### Initiating a Rental
```clarity
(contract-call? .rental-payment-contract initiate-rental 
  vehicle-id 
  rental-duration 
  total-amount
)
```

## Security Considerations

- All payments are held in escrow until rental completion
- Vehicle ownership is verified before registration
- Rental agreements are immutable once created
- Dispute resolution requires multi-party consensus

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests to ensure everything works
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions or support, please open an issue on GitHub.

## Roadmap

- [ ] Integration with GPS tracking for vehicle location
- [ ] Mobile app development
- [ ] Insurance integration
- [ ] Multi-city expansion
- [ ] Token rewards system

---

*Built with ❤️ on Stacks blockchain*