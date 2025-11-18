
A decentralized autonomous organization designed to fund and support emerging digital creators through community-driven grant proposals and voting mechanisms.

## Overview

CreateDAO enables digital creators to submit grant proposals, community members to vote on funding decisions, and transparent distribution of grants to approved projects. The system manages treasury funds, proposal lifecycles, member participation, and voting power distribution.

## Core Features

### Proposal Management
- Creators submit detailed grant proposals with funding amounts and project descriptions
- Proposals track status through submission, voting, approval, and execution phases
- Community members review and vote on active proposals
- Automatic execution of approved proposals after voting period

### Member System
- Register as DAO members to gain voting rights
- Accumulate voting power through participation and contribution
- Delegate voting power to trusted community representatives
- Track member activity and reputation scores

### Treasury Management
- Secure fund storage and allocation
- Transparent tracking of deposits and disbursements
- Multi-signature style approval for large withdrawals
- Emergency withdrawal controls for governance

### Voting Mechanism
- Time-bound voting periods for each proposal
- Weighted voting based on member voting power
- Quorum requirements to ensure sufficient participation
- Protection against duplicate voting and manipulation

## Technical Architecture

Built entirely in Clarity smart contract language for Stacks blockchain, ensuring:
- Immutable voting records
- Transparent fund management
- Decentralized decision making
- No external dependencies or cross-contract calls

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity and Stacks blockchain

### Installation

```bash
cd create-dao
clarinet check
```

### Running Tests

```bash
clarinet test
```

## Usage

### For Creators
1. Register as a DAO member
2. Submit grant proposal with project details and funding request
3. Engage with community during voting period
4. Receive funding upon approval

### For Members
1. Register with the DAO
2. Review active proposals
3. Cast votes based on project merit
4. Delegate voting power if needed

### For Administrators
1. Monitor treasury levels
2. Update system parameters via governance
3. Handle emergency situations through proper channels

## Contract Functions

### Public Functions
- `register-member` - Join the DAO as a voting member
- `submit-proposal` - Create new grant proposal
- `cast-vote` - Vote on active proposals
- `execute-proposal` - Finalize approved proposals
- `deposit-funds` - Add funds to treasury
- `delegate-votes` - Transfer voting power to another member

### Read-Only Functions
- `get-proposal-details` - Retrieve proposal information
- `get-member-info` - View member statistics
- `get-treasury-balance` - Check available funds
- `get-voting-status` - View proposal voting progress

## Governance Parameters

- Minimum proposal amount: 100 STX
- Maximum proposal amount: 10,000 STX
- Voting period: 1,440 blocks (~10 days)
- Quorum requirement: 20% of total voting power
- Approval threshold: 60% of votes cast

## Security Considerations

- All state changes require proper authorization
- Voting power cannot exceed reasonable limits
- Treasury withdrawals validated against approved proposals
- Time-locks prevent premature execution
- Member registration prevents sybil attacks

## License

MIT License

## Contributing

Contributions welcome. Please submit proposals through the DAO governance process for major changes.

## Support

For questions or issues, reach out through community channels or create an issue in the project repository.
