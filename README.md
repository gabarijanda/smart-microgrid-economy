A blockchain-based energy trading and settlement system for community microgrids that tracks energy production, consumption, and facilitates peer-to-peer energy trading using tokenized energy credits.

## Overview

This smart contract system enables community members to participate in a decentralized microgrid economy where:

- Energy producers (solar panels, wind turbines, etc.) earn tokens for contributing energy to the grid
- Energy consumers spend tokens when drawing power from the grid
- Real-time settlement of energy transactions
- Transparent tracking of energy contributions and usage
- Incentivization of renewable energy production
- Community-driven energy distribution

## Core Features

### Energy Credit Management
- Mint energy credits for energy producers based on kWh contributed
- Burn energy credits when consumers draw power
- Track individual balances and transaction history
- Support for micro-transactions (fractional kWh units)

### Grid Node Registration
- Register community members as grid participants
- Track node types (producer, consumer, prosumer)
- Monitor node status and activity metrics
- Manage grid capacity and distribution

### Energy Transaction Settlement
- Record energy contributions with timestamps
- Process energy consumption requests
- Automated credit/debit settlements
- Transaction verification and audit trails

### Billing and Rewards
- Calculate periodic bills based on net energy usage
- Distribute rewards to consistent producers
- Implement tiered pricing for peak/off-peak hours
- Track cumulative contributions and usage

### Grid Administration
- Configure energy credit rates and pricing
- Set minimum balance requirements
- Manage grid parameters and thresholds
- Emergency controls and circuit breakers

## Technical Details

### Contract Functions
- Energy credit minting and burning
- Node registration and management
- Transaction recording and settlement
- Balance queries and reporting
- Administrative controls

### Data Structures
- User accounts with balance tracking
- Energy transaction logs
- Node registration database
- Pricing and rate configurations
- Historical usage statistics

## Usage

### For Energy Producers
1. Register as a grid node
2. Connect energy generation equipment
3. Automatic credit minting for energy contributed
4. Monitor earnings and production metrics

### For Energy Consumers
1. Register as a grid consumer
2. Maintain minimum credit balance
3. Energy automatically debited during usage
4. Track consumption patterns and costs

### For Prosumers
1. Register with dual capability
2. Credits adjust based on net production/consumption
3. Benefit from both producer rewards and consumer access

## Getting Started

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Deploy to testnet
clarinet deploy --testnet
```

## Configuration

Edit `Clarinet.toml` to adjust contract settings and deployment parameters.

## License

MIT License
