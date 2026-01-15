# ResidentVote

A community-driven voting protocol for local improvement projects and residential initiatives built on the Stacks blockchain. ResidentVote enables residents to submit proposals for local improvements, vote with escrowed STX funds, and disburse treasury funds to approved projects through decentralized governance.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

ResidentVote implements a decentralized governance system where community members can:

1. Register as voters to participate in governance
2. Deposit STX into a voting escrow to gain voting power
3. Submit proposals requesting treasury funds for local improvements
4. Vote on active proposals with escrowed funds as stake
5. Execute passed proposals to disburse funds to recipients

The protocol uses stake-weighted voting where the amount of escrowed STX determines voting power, ensuring participants have skin in the game when making governance decisions.

## Features

### Voter Registration System
- Open registration for any Stacks wallet address
- Registration tracking with block height timestamps
- Total voter count maintained for quorum calculations

### Voting Escrow Mechanism
- Deposit STX into personal escrow accounts
- Withdraw available (non-locked) escrow funds at any time
- Escrow funds are locked during active voting periods
- Automatic unlock after proposal finalization

### Proposal Management
- Submit proposals with title, description, and funding request
- Configurable voting duration (1-30 days in blocks)
- Proposal lifecycle: active -> passed/rejected -> executed
- Only registered voters can submit proposals

### Stake-Weighted Voting
- Vote weight determined by escrowed STX amount
- Minimum vote amount of 1 STX required
- One vote per address per proposal
- Votes locked until proposal is finalized

### Treasury System
- Community-funded treasury for project disbursement
- Proposals must request amounts within treasury balance
- Automatic fund transfer upon proposal execution

### Quorum Requirements
- 10% quorum threshold based on total registered voters
- Proposals require majority yes votes to pass
- Failed quorum results in proposal rejection

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Bitcoin Layer 2 |
| Language | Clarity | Smart contract language |
| Min Proposal Duration | 144 blocks | Approximately 1 day |
| Max Proposal Duration | 4320 blocks | Approximately 30 days |
| Min Vote Amount | 1,000,000 microSTX | 1 STX minimum |
| Quorum Percentage | 10% | Of total registered voters |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission |
| u101 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID |
| u102 | ERR-PROPOSAL-EXPIRED | Voting period ended |
| u103 | ERR-PROPOSAL-NOT-ACTIVE | Proposal not in active state |
| u104 | ERR-ALREADY-VOTED | Duplicate vote attempt |
| u105 | ERR-INSUFFICIENT-FUNDS | Not enough balance |
| u106 | ERR-INVALID-AMOUNT | Amount is zero or invalid |
| u107 | ERR-PROPOSAL-STILL-ACTIVE | Cannot finalize active proposal |
| u108 | ERR-ALREADY-EXECUTED | Proposal already executed |
| u109 | ERR-QUORUM-NOT-MET | Insufficient participation |
| u110 | ERR-ESCROW-NOT-FOUND | No vote record found |
| u111 | ERR-CANNOT-WITHDRAW | Already claimed |
| u112 | ERR-INVALID-DURATION | Duration out of bounds |
| u113 | ERR-TREASURY-INSUFFICIENT | Treasury cannot cover request |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16.0.0 or higher
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/ResidentVote.git
cd ResidentVote
```

2. Install dependencies:

```bash
cd ResidentVote_contract
npm install
```

3. Verify the installation:

```bash
clarinet check
```

4. Run tests:

```bash
clarinet test
```

### Project Structure

```
ResidentVote/
├── README.md
├── ResidentVote_contract/
│   ├── Clarinet.toml          # Clarinet configuration
│   ├── contracts/
│   │   └── ResidentVote.clar  # Main contract
│   ├── tests/                 # Test files
│   ├── settings/              # Network configurations
│   ├── package.json
│   ├── tsconfig.json
│   └── vitest.config.js
└── .gitignore
```

## Usage Examples

### Using Clarinet Console

Start the Clarinet console for interactive testing:

```bash
cd ResidentVote_contract
clarinet console
```

### Register as a Voter

```clarity
(contract-call? .ResidentVote register-voter)
```

### Deposit STX into Escrow

Deposit 100 STX (100,000,000 microSTX) into your voting escrow:

```clarity
(contract-call? .ResidentVote deposit-escrow u100000000)
```

### Fund the Treasury

Contribute 50 STX to the community treasury:

```clarity
(contract-call? .ResidentVote fund-treasury u50000000)
```

### Submit a Proposal

Create a proposal requesting 25 STX for a community garden project with a 7-day voting period (approximately 1008 blocks):

```clarity
(contract-call? .ResidentVote submit-proposal
    "Community Garden Project"
    "Funding request for soil, seeds, and tools to establish a community garden in the central park area."
    u25000000
    'ST1RECIPIENT...
    u1008
)
```

### Cast a Vote

Vote YES on proposal #1 with 10 STX voting power:

```clarity
(contract-call? .ResidentVote cast-vote u1 true u10000000)
```

Vote NO on proposal #1 with 5 STX voting power:

```clarity
(contract-call? .ResidentVote cast-vote u1 false u5000000)
```

### Finalize a Proposal

After the voting period ends, finalize the proposal:

```clarity
(contract-call? .ResidentVote finalize-proposal u1)
```

### Execute a Passed Proposal

Disburse treasury funds to the proposal recipient:

```clarity
(contract-call? .ResidentVote execute-proposal u1)
```

### Claim Vote Escrow

Reclaim your escrowed vote amount after proposal finalization:

```clarity
(contract-call? .ResidentVote claim-vote-escrow u1)
```

### Query Functions

Check proposal details:

```clarity
(contract-call? .ResidentVote get-proposal u1)
```

Get your escrow balance:

```clarity
(contract-call? .ResidentVote get-escrow-balance tx-sender)
```

Check treasury balance:

```clarity
(contract-call? .ResidentVote get-treasury-balance)
```

Get proposal voting statistics:

```clarity
(contract-call? .ResidentVote get-proposal-stats u1)
```

## Contract Functions

### Public Functions

#### `register-voter`
Registers the caller as a voter in the system.

- **Parameters:** None
- **Returns:** `(response bool uint)`
- **Access:** Public

#### `deposit-escrow (amount uint)`
Deposits STX into the caller's voting escrow account.

- **Parameters:**
  - `amount`: Amount in microSTX to deposit
- **Returns:** `(response uint uint)` - New escrow balance
- **Access:** Public

#### `withdraw-escrow (amount uint)`
Withdraws available STX from the caller's escrow account.

- **Parameters:**
  - `amount`: Amount in microSTX to withdraw
- **Returns:** `(response uint uint)` - Remaining escrow balance
- **Access:** Public

#### `fund-treasury (amount uint)`
Contributes STX to the community treasury.

- **Parameters:**
  - `amount`: Amount in microSTX to contribute
- **Returns:** `(response uint uint)` - New treasury balance
- **Access:** Public

#### `submit-proposal (title, description, requested-amount, recipient, duration)`
Creates a new funding proposal.

- **Parameters:**
  - `title`: Proposal title (max 100 ASCII characters)
  - `description`: Proposal description (max 500 ASCII characters)
  - `requested-amount`: Funding amount in microSTX
  - `recipient`: Address to receive funds if approved
  - `duration`: Voting period in blocks (144-4320)
- **Returns:** `(response uint uint)` - New proposal ID
- **Access:** Registered voters only

#### `cast-vote (proposal-id, vote-for, vote-amount)`
Casts a vote on an active proposal.

- **Parameters:**
  - `proposal-id`: ID of the proposal
  - `vote-for`: `true` for yes, `false` for no
  - `vote-amount`: STX amount to stake (min 1 STX)
- **Returns:** `(response bool uint)`
- **Access:** Public (requires escrow balance)

#### `finalize-proposal (proposal-id)`
Finalizes a proposal after its voting period ends.

- **Parameters:**
  - `proposal-id`: ID of the proposal to finalize
- **Returns:** `(response bool uint)` - Whether proposal passed
- **Access:** Public

#### `execute-proposal (proposal-id)`
Executes a passed proposal, disbursing treasury funds.

- **Parameters:**
  - `proposal-id`: ID of the passed proposal
- **Returns:** `(response bool uint)`
- **Access:** Public

#### `claim-vote-escrow (proposal-id)`
Reclaims escrowed vote amount after proposal finalization.

- **Parameters:**
  - `proposal-id`: ID of the finalized proposal
- **Returns:** `(response uint uint)` - Amount reclaimed
- **Access:** Public (original voter only)

### Read-Only Functions

#### `get-proposal (proposal-id)`
Returns proposal details.

#### `get-vote (proposal-id, voter)`
Returns vote details for a specific voter on a proposal.

#### `get-escrow-balance (voter)`
Returns the escrow balance for a voter.

#### `get-treasury-balance`
Returns the current treasury balance.

#### `get-proposal-count`
Returns the total number of proposals created.

#### `get-total-voters`
Returns the total number of registered voters.

#### `is-registered-voter (voter)`
Checks if an address is a registered voter.

#### `is-proposal-active (proposal-id)`
Checks if a proposal is currently active for voting.

#### `get-proposal-stats (proposal-id)`
Returns voting statistics including yes/no votes, total votes, status, and remaining blocks.

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet devnet:

```bash
cd ResidentVote_contract
clarinet devnet start
```

2. Deploy the contract:

```bash
clarinet deploy --devnet
```

### Testnet Deployment

1. Configure your testnet wallet in `settings/Testnet.toml`

2. Get testnet STX from the [Stacks Testnet Faucet](https://explorer.stacks.co/sandbox/faucet?chain=testnet)

3. Deploy to testnet:

```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Configure your mainnet wallet in `settings/Mainnet.toml`

2. Ensure sufficient STX for deployment fees

3. Deploy to mainnet:

```bash
clarinet deploy --mainnet
```

**Warning:** Mainnet deployment is irreversible. Thoroughly test on devnet and testnet before deploying to mainnet.

### Post-Deployment Verification

After deployment, verify the contract:

1. Check contract on [Stacks Explorer](https://explorer.stacks.co/)
2. Call read-only functions to verify state
3. Test a complete proposal lifecycle with small amounts

## Security Considerations

### Access Control
- Only registered voters can submit proposals
- Contract owner is set at deployment and cannot be changed
- Escrow withdrawals are limited to available (non-locked) balances

### Fund Safety
- Voting escrow funds are locked during active proposals
- Treasury disbursements require proposal approval and execution
- All fund transfers use Clarity's native `stx-transfer?` with proper error handling

### Known Limitations
- No proposal cancellation mechanism
- No delegation or vote proxy system
- Quorum calculation is based on voter count, not total staked amount
- No time-lock on executed proposals

### Audit Recommendations
- Conduct a professional security audit before mainnet deployment
- Test all edge cases including:
  - Zero-amount transactions
  - Proposal expiration boundaries
  - Multiple simultaneous proposals
  - Maximum values for all parameters

### Best Practices for Users
- Verify proposal recipient addresses before voting
- Monitor proposal deadlines to ensure timely voting
- Claim vote escrow promptly after proposal finalization
- Review proposal descriptions thoroughly before approval

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue or pull request on the project repository.
