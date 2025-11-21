# ArenaMint

ArenaMint is an esports protocol for minting synthetic tokens tied to competitive gaming revenue, streaming platforms, and esports market capitalization. Built on the Stacks blockchain using Clarity smart contracts, ArenaMint enables users to gain exposure to esports markets through collateralized synthetic assets.

## Overview

ArenaMint allows users to mint synthetic tokens (arena-tokens) that track the value of various esports markets. Users deposit STX as collateral and mint synthetic tokens representing different esports market segments, including competitive gaming revenue, streaming platform metrics, and overall market capitalization.

## Features

- **Collateralized Synthetic Token Minting**: Mint arena-tokens backed by STX collateral with a minimum 150% collateralization ratio
- **Multiple Esports Markets**: Support for various esports market categories with independent pricing
- **Oracle Price Feeds**: Authorized oracles update market prices to reflect real-world esports market data
- **Collateral Management**: Deposit and withdraw STX collateral with automatic position tracking
- **Position Tracking**: Monitor synthetic token positions with entry prices and timestamps
- **Fee Structure**: Configurable minting and burning fees (default 0.25% each, max 5%)
- **Emergency Controls**: Contract pause functionality and market activation toggles
- **Treasury Management**: Fee collection to designated treasury address
- **SIP-010 Compatibility**: Arena-token follows the fungible token standard

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Token Standard**: SIP-010 Fungible Token
- **Clarity Version**: 3
- **Minimum Collateral Ratio**: 150%
- **Precision**: 1,000,000 (for calculations)
- **Default Minting Fee**: 0.25% (25/10000)
- **Default Burning Fee**: 0.25% (25/10000)
- **Maximum Fees**: 5% (500/10000)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (v16 or higher)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ArenaMint
```

2. Navigate to the contract directory:
```bash
cd ArenaMint_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Initialize an Esports Market

Only the contract owner can initialize markets:

```clarity
(contract-call? .ArenaMint initialize-market
    u1
    "CS:GO Revenue"
    u1000000)
```

Parameters:
- `market-id`: Unique identifier for the market (e.g., u1)
- `name`: Market name (max 50 characters)
- `initial-price`: Initial price in micro-STX

### Deposit Collateral

Users must deposit STX as collateral before minting:

```clarity
(contract-call? .ArenaMint deposit-collateral u10000000)
```

Parameters:
- `amount`: Amount of STX to deposit (in micro-STX)

### Mint Synthetic Tokens

Mint arena-tokens against deposited collateral:

```clarity
(contract-call? .ArenaMint mint-synthetic u1 u1000)
```

Parameters:
- `market-id`: ID of the esports market
- `amount`: Number of synthetic tokens to mint

Requirements:
- Sufficient collateral (150% of token value)
- Market must be active
- Contract must not be paused

### Burn Synthetic Tokens

Burn synthetic tokens to reclaim collateral:

```clarity
(contract-call? .ArenaMint burn-synthetic u1 u500)
```

Parameters:
- `market-id`: ID of the esports market
- `amount`: Number of synthetic tokens to burn

### Withdraw Collateral

Withdraw excess collateral (above required 150% ratio):

```clarity
(contract-call? .ArenaMint withdraw-collateral u5000000)
```

Parameters:
- `amount`: Amount of STX to withdraw

### Query Market Data

Get information about a specific market:

```clarity
(contract-call? .ArenaMint get-market u1)
```

Returns:
- `name`: Market name
- `price`: Current price in micro-STX
- `last-updated`: Block height of last price update
- `active`: Market status
- `total-supply`: Total synthetic tokens minted for this market

### Check User Position

View a user's position in a specific market:

```clarity
(contract-call? .ArenaMint get-position <principal> u1)
```

Returns:
- `synthetic-amount`: Amount of synthetic tokens held
- `collateral-amount`: Collateral locked for this position
- `entry-price`: Price at position creation
- `timestamp`: Block height when position was created/updated

### Get Token Balance

Check arena-token balance:

```clarity
(contract-call? .ArenaMint get-balance <principal>)
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions

**initialize-market**
```clarity
(initialize-market (market-id uint) (name (string-ascii 50)) (initial-price uint))
```
Creates a new esports market. Owner only.

**set-oracle-authorization**
```clarity
(set-oracle-authorization (oracle principal) (authorized bool))
```
Authorizes or revokes oracle permissions. Owner only.

**update-market-price**
```clarity
(update-market-price (market-id uint) (new-price uint))
```
Updates market price. Owner or authorized oracle only.

**toggle-market**
```clarity
(toggle-market (market-id uint) (active bool))
```
Activates or deactivates a market. Owner only.

**set-contract-paused**
```clarity
(set-contract-paused (paused bool))
```
Pauses or unpauses the contract. Owner only.

**set-fees**
```clarity
(set-fees (minting-fee-new uint) (burning-fee-new uint))
```
Updates minting and burning fees. Max 5%. Owner only.

**set-treasury**
```clarity
(set-treasury (new-treasury principal))
```
Updates treasury address for fee collection. Owner only.

#### User Functions

**deposit-collateral**
```clarity
(deposit-collateral (amount uint))
```
Deposits STX as collateral for minting synthetic tokens.

**withdraw-collateral**
```clarity
(withdraw-collateral (amount uint))
```
Withdraws excess collateral above required ratio.

**mint-synthetic**
```clarity
(mint-synthetic (market-id uint) (amount uint))
```
Mints synthetic tokens backed by collateral.

**burn-synthetic**
```clarity
(burn-synthetic (market-id uint) (amount uint))
```
Burns synthetic tokens and reclaims proportional collateral.

**transfer**
```clarity
(transfer (amount uint) (sender principal) (recipient principal))
```
Transfers arena-tokens between accounts.

### Read-Only Functions

**get-market**
```clarity
(get-market (market-id uint))
```
Returns market data for a specific market ID.

**get-position**
```clarity
(get-position (user principal) (market-id uint))
```
Returns user's position data for a specific market.

**get-user-collateral**
```clarity
(get-user-collateral (user principal))
```
Returns total collateral deposited by user.

**get-balance**
```clarity
(get-balance (account principal))
```
Returns arena-token balance for an account.

**get-total-supply**
```clarity
(get-total-supply)
```
Returns total supply of arena-tokens.

**get-contract-info**
```clarity
(get-contract-info)
```
Returns contract state including pause status, fees, and treasury.

**is-oracle-authorized**
```clarity
(is-oracle-authorized (oracle principal))
```
Checks if an address is an authorized oracle.

**get-collateral-ratio**
```clarity
(get-collateral-ratio (user principal) (market-id uint))
```
Calculates collateral ratio for a user's position.

### Error Codes

- `u100`: Owner only operation
- `u101`: Not authorized
- `u102`: Invalid amount
- `u103`: Insufficient balance
- `u104`: Market not found
- `u105`: Invalid price
- `u106`: Market paused
- `u107`: Invalid collateral
- `u108`: Exceeds limit

## Deployment Guide

### Local Deployment (Clarinet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract (automatically deployed in console)

3. Initialize markets and configure the contract as needed

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Audit the contract thoroughly before mainnet deployment

2. Configure mainnet settings:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

5. Initialize markets and configure oracles

### Post-Deployment Configuration

After deployment, the contract owner should:

1. Initialize esports markets with appropriate names and prices
2. Authorize oracle addresses for price updates
3. Set the treasury address for fee collection
4. Configure minting and burning fees if defaults need adjustment
5. Test all functionality on testnet before mainnet usage

## Security Notes

### Collateralization Requirements

- All positions must maintain a minimum 150% collateralization ratio
- Users cannot withdraw collateral that would drop them below this ratio
- Under-collateralized positions may require liquidation mechanisms (not implemented in v1.0.0)

### Oracle Security

- Only authorized oracles can update market prices
- Contract owner maintains oracle authorization control
- Price updates should be validated and sourced from reliable esports data providers
- Consider implementing price deviation limits in future versions

### Access Controls

- Contract owner has privileged access to administrative functions
- Owner should be a multi-sig wallet or DAO for production deployments
- Emergency pause functionality allows owner to halt operations if needed

### Known Limitations

1. **No Liquidation Mechanism**: Version 1.0.0 does not include automated liquidations for under-collateralized positions. This should be added before production use.

2. **Simplified Collateral Calculation**: The `get-required-collateral` function is a placeholder. A production version should calculate total required collateral across all user positions.

3. **No Price Feeds**: The contract relies on manual oracle updates. Consider integrating with decentralized oracle networks for production.

4. **No Position Limits**: There are no caps on individual position sizes, which could pose risks for market manipulation.

5. **Single Collateral Type**: Only STX is supported as collateral. Multi-collateral support could improve capital efficiency.

### Best Practices

- Always test on testnet before mainnet deployment
- Use multi-signature wallets for contract ownership
- Implement comprehensive monitoring for oracle price updates
- Set appropriate fee levels to sustain protocol operations
- Establish clear liquidation procedures for under-collateralized positions
- Consider time-locks for administrative operations
- Maintain sufficient treasury reserves for protocol upgrades
- Document all market initializations and oracle authorizations

### Audit Recommendations

Before production deployment, conduct:
- Formal security audit by a reputable smart contract auditing firm
- Economic model review to ensure sustainable fee structures
- Stress testing with various market conditions
- Review of oracle reliability and data sources
- Assessment of liquidation requirements and mechanisms

## License

This project is provided as-is for educational and development purposes. Ensure compliance with applicable regulations regarding synthetic assets and esports betting in your jurisdiction.

## Support and Contact

For questions, issues, or contributions, please open an issue in the repository or contact the development team.

## Version History

- **v1.0.0**: Initial release with core minting, burning, and collateral management functionality

## Acknowledgments

Built on Stacks blockchain using Clarity smart contract language. Special thanks to the Stacks and Clarity communities for their tools and documentation.
