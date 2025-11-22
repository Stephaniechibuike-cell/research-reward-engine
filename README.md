# Research Reward Engine

A crowdsourced research reward protocol built on Stacks blockchain where anyone can post scientific questions and fund bounties for verified research submissions.

## Overview

The Research Reward Engine enables a decentralized marketplace for scientific research challenges. Researchers can propose questions, funders can create bounties, and contributors submit research that gets verified and rewarded with STX tokens.

## Features

- **Create Research Challenges**: Anyone can post scientific questions and fund them with STX
- **Escrow Management**: Rewards are securely held in escrow until submissions are verified
- **Submission System**: Researchers submit their work with IPFS content hashes
- **Verification & Distribution**: Challenge creators verify submissions and distribute prizes
- **Transparent Tracking**: All challenges, submissions, and rewards are tracked on-chain

## Smart Contracts

### reward-core

The core contract that manages the entire research reward lifecycle:
- Creates and tracks research challenges
- Handles STX escrow for rewards
- Manages research submissions
- Verifies submissions and distributes prizes
- Tracks challenge and submission states

## Project Structure

```
research-reward-engine/
├── contracts/
│   └── reward-core.clar      # Main reward system contract
├── tests/
│   └── reward-core.test.ts    # Contract unit tests
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml              # Project configuration
└── package.json               # Test dependencies
```

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Smart contract development tool
- Node.js and npm - For running tests

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd research-reward-engine

# Install test dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Open Clarinet console for interactive testing
clarinet console
```

## Usage

### Creating a Challenge

Challenge creators call `create-challenge` with:
- Question title and IPFS content hash
- Reward amount in STX
- Submission deadline

### Submitting Research

Researchers call `submit-research` with:
- Challenge ID
- IPFS hash of their research submission

### Verifying and Rewarding

Challenge creators verify submissions and distribute rewards:
- Call `verify-submission` to approve research
- System automatically transfers reward from escrow to researcher

## Testing

The project includes comprehensive unit tests covering:
- Challenge creation and funding
- Research submission workflow
- Verification and reward distribution
- Error handling and edge cases

Run tests with:
```bash
npm test
```

## Deployment

Deploy to different networks using Clarinet:

```bash
# Deploy to Devnet
clarinet deploy --devnet

# Deploy to Testnet
clarinet deploy --testnet

# Deploy to Mainnet
clarinet deploy --mainnet
```

## License

MIT

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.
