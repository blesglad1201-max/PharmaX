# PharmaX - Token Pharmacy Wallet

A decentralized subsidized prescription management system built on Stacks blockchain using Clarity smart contracts.

## Overview

PharmaX is a blockchain-based pharmacy wallet system that manages subsidized prescriptions through tokenized healthcare benefits. The system enables patients to receive prescription subsidies, track their medication usage, and manage their healthcare funds transparently on the blockchain.

## Features

### Core Functionality
- **Subsidized Prescription Management**: Track and manage prescription subsidies for patients
- **Token-based Payments**: Use blockchain tokens for prescription transactions  
- **Prescription Tracking**: Monitor medication usage and refill schedules
- **Subsidy Distribution**: Automated distribution of healthcare subsidies to eligible patients
- **Healthcare Provider Integration**: Interface for pharmacies and healthcare providers

### Key Benefits
- **Transparency**: All transactions recorded on blockchain for audit trail
- **Security**: Cryptographic security for sensitive healthcare data
- **Accessibility**: Decentralized access to prescription benefits
- **Cost Efficiency**: Reduced administrative overhead through smart contracts
- **Fraud Prevention**: Immutable records prevent prescription fraud

## Smart Contracts

The PharmaX system consists of two main smart contracts:

1. **Pharmacy Wallet Contract** (`pharmacy-wallet.clar`)
   - Manages patient wallet balances and subsidy distributions
   - Handles prescription payments and refunds
   - Tracks patient eligibility and benefit limits

2. **Prescription Manager Contract** (`prescription-manager.clar`)
   - Manages prescription records and metadata
   - Tracks medication inventory and availability
   - Handles prescription authorization and fulfillment

## Technical Architecture

### Blockchain Platform
- Built on Stacks blockchain
- Smart contracts written in Clarity language
- Utilizes Bitcoin's security through Proof of Transfer

### Data Management
- Patient information stored securely on-chain
- Prescription data with privacy considerations
- Subsidy calculations and distributions automated

### Integration Points
- Healthcare provider APIs
- Pharmacy management systems
- Insurance and benefit providers
- Patient mobile applications

## Getting Started

### Prerequisites
- Clarinet CLI tool installed
- Node.js and npm for testing
- Git for version control

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd PharmaX

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development
```bash
# Create new contract
clarinet contract new <contract-name>

# Check all contracts
clarinet check

# Run contract tests
clarinet test
```

## Usage

### For Patients
1. Register wallet with healthcare provider
2. Receive subsidy tokens based on eligibility
3. Use tokens to pay for prescriptions at participating pharmacies
4. Track prescription history and remaining benefits

### For Pharmacies
1. Register as authorized provider in the system
2. Process prescription payments using smart contracts
3. Submit claims for subsidy reimbursement
4. Access patient prescription history (with consent)

### For Healthcare Providers
1. Issue prescription authorizations on-chain
2. Distribute subsidy tokens to eligible patients
3. Monitor prescription compliance and usage
4. Generate reports on healthcare outcomes

## Security Considerations

- Patient data privacy protection
- Access control for healthcare providers
- Prescription authentication and anti-fraud measures
- Secure token distribution and management

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For technical support or questions about PharmaX:
- Create an issue in the GitHub repository
- Contact the development team
- Check the documentation wiki

## Roadmap

- [ ] Mobile application integration
- [ ] Insurance provider API connections
- [ ] Multi-language support
- [ ] Enhanced privacy features
- [ ] Cross-chain compatibility

---

**Disclaimer**: This system handles sensitive healthcare data. Ensure compliance with HIPAA, GDPR, and other applicable healthcare data protection regulations in your jurisdiction.
