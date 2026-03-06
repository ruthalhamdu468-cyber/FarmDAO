
FarmDAO is a decentralized cooperative farming system built on Stacks blockchain using Clarity smart contracts. It enables farmers to pool resources, share costs, and distribute revenues transparently through blockchain technology.

## System Features

### Core Functionality
- **Farmer Registration**: Farmers can register and become members of the cooperative
- **Contribution Tracking**: Track individual farmer contributions (land, equipment, labor, seeds)
- **Expense Management**: Pool and track shared farming expenses
- **Revenue Distribution**: Automatically distribute profits based on contribution ratios
- **Farming Cycles**: Manage complete farming seasons from planting to harvest
- **Voting System**: Democratic decision-making for important cooperative matters

### Key Benefits
- Transparent revenue sharing
- Reduced individual farming costs
- Risk distribution among members
- Automated profit distribution
- Democratic governance
- On-chain proof of contributions

## Smart Contract Architecture

### Main Contract: `farm-dao.clar`
The core contract implements:

1. **Member Management**
   - Farmer registration and profiles
   - Contribution tracking system
   - Member status management

2. **Financial Operations**
   - Contribution pooling
   - Expense tracking
   - Revenue collection and distribution
   - Automated profit sharing calculations

3. **Governance**
   - Proposal creation and voting
   - Democratic decision-making
   - Member consensus requirements

4. **Farming Operations**
   - Farming cycle management
   - Harvest recording
   - Production tracking

## Data Structures

### Farmer Profile
- Principal address
- Total contributions (STX)
- Contribution percentage
- Join date
- Active status

### Farming Cycle
- Cycle ID
- Start/end dates
- Total contributions
- Total expenses
- Revenue generated
- Distribution status

### Proposals
- Proposal ID
- Description
- Voting period
- Vote counts
- Execution status

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository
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

## Usage Examples

### Register as a Farmer
```clarity
(contract-call? .farm-dao register-farmer u1000) ;; Contribute 1000 STX
```

### Contribute to Expenses
```clarity
(contract-call? .farm-dao contribute-expense u500) ;; Contribute 500 STX for expenses
```

### Claim Revenue Share
```clarity
(contract-call? .farm-dao claim-revenue-share u1) ;; Claim share from cycle 1
```

## Testing

The project includes comprehensive tests covering:
- Farmer registration and management
- Contribution and expense tracking
- Revenue distribution calculations
- Governance and voting mechanisms
- Edge cases and error handling

## Deployment

Deploy to Stacks testnet:
```bash
clarinet deploy --testnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and ensure they pass
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Contact

For questions or support, please open an issue on GitHub.