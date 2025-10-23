# CredentialDAO

A decentralized skill attestation protocol with a peer verification layer built on the Stacks blockchain using Clarity smart contracts.

## Overview

CredentialDAO enables users to issue, verify, and manage skill credentials in a decentralized manner. The protocol implements a reputation-based system where peers can verify attestations, creating a trustworthy credential ecosystem without relying on centralized authorities.

## Features

- **Decentralized Credential Issuance**: Any user can issue skill credentials to others
- **Peer Verification System**: Community-driven verification with reputation requirements
- **Reputation Scoring**: Dynamic reputation system that rewards positive contributions
- **Trust Metrics**: Calculate credential trustworthiness based on verification patterns
- **Credential Management**: Issue, verify, and revoke credentials with proper authorization
- **Anti-Gaming Mechanisms**: Prevents self-verification and duplicate verifications
- **Onboarding Support**: Initial reputation grants for new users to bootstrap participation

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Contract Name**: CredentialDAO
- **Version**: 1.0.0
- **Epoch**: Latest

### Data Structures

#### User Reputation
Tracks reputation metrics for each user:
- `reputation-score`: Accumulated reputation points
- `total-verifications`: Number of verifications performed
- `total-attestations`: Number of credentials issued

#### Credentials
Stores skill attestation records:
- `issuer`: Principal who issued the credential
- `holder`: Principal who holds the credential
- `skill-name`: ASCII string (max 50 characters)
- `description`: UTF-8 string (max 256 characters)
- `timestamp`: Block height when issued
- `verification-count`: Number of approvals
- `rejection-count`: Number of rejections
- `is-active`: Status flag

#### Verifications
Records peer verification activities:
- `credential-id`: Reference to verified credential
- `verifier`: Principal who performed verification
- `is-approved`: Approval/rejection flag
- `comment`: UTF-8 string (max 256 characters)
- `timestamp`: Block height when verified

### Constants

- `min-reputation-to-verify`: 10 (minimum reputation required to verify credentials)

### Error Codes

- `err-owner-only` (u100): Action restricted to contract owner
- `err-not-found` (u101): Requested resource not found
- `err-already-exists` (u102): Resource already exists
- `err-unauthorized` (u103): Unauthorized action
- `err-invalid-verification` (u104): Invalid verification attempt
- `err-self-verification` (u105): User cannot verify their own credentials
- `err-insufficient-reputation` (u106): Insufficient reputation to perform action

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js (v14 or higher)
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CredentialDAO
```

2. Navigate to the contract directory:
```bash
cd CredentialDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the installation:
```bash
clarinet --version
```

### Development Environment

The project includes configuration files for:
- Devnet (local development)
- Testnet (public testing)
- Mainnet (production deployment)

Configuration files are located in `CredentialDAO_contract/settings/`

## Usage Examples

### Issuing a Credential

```clarity
(contract-call? .CredentialDAO issue-credential
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; holder
  "Solidity"                                      ;; skill-name
  u"Expert in smart contract development"         ;; description
)
```

**Returns**: `(ok credential-id)`

### Verifying a Credential

Before verifying, ensure your reputation score is at least 10.

```clarity
(contract-call? .CredentialDAO verify-credential
  u0                                              ;; credential-id
  true                                            ;; is-approved
  u"Verified through code review"                 ;; comment
)
```

**Returns**: `(ok verification-id)`

**Reputation Impact**:
- Verifier receives: +2 reputation
- If approved: Holder receives +5 reputation
- If rejected: Holder receives -2 reputation

### Granting Initial Reputation

New users need initial reputation to participate in verifications:

```clarity
(contract-call? .CredentialDAO grant-initial-reputation
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
)
```

**Returns**: `(ok u10)`

**Note**: Can only be called once per user (when reputation is 0).

### Revoking a Credential

Only the issuer or holder can revoke a credential:

```clarity
(contract-call? .CredentialDAO revoke-credential
  u0  ;; credential-id
)
```

**Returns**: `(ok true)`

### Querying Reputation

```clarity
(contract-call? .CredentialDAO get-user-reputation
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
)
```

**Returns**:
```clarity
(ok {
  reputation-score: u15,
  total-verifications: u3,
  total-attestations: u2
})
```

### Getting Credential Details

```clarity
(contract-call? .CredentialDAO get-credential u0)
```

**Returns**:
```clarity
(ok (some {
  issuer: ST...,
  holder: ST...,
  skill-name: "Solidity",
  description: u"Expert in smart contract development",
  timestamp: u1000,
  verification-count: u5,
  rejection-count: u1,
  is-active: true
}))
```

### Calculating Trust Score

```clarity
(contract-call? .CredentialDAO get-credential-trust-score u0)
```

**Returns**: `(ok u4)` (verification-count minus rejection-count)

### Checking Verification Status

```clarity
(contract-call? .CredentialDAO has-verified-credential
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u0
)
```

**Returns**: `(ok true)` or `(ok false)`

## Contract Functions Documentation

### Public Functions

#### `issue-credential`
Issues a new skill credential.

**Parameters**:
- `holder` (principal): Recipient of the credential
- `skill-name` (string-ascii 50): Name of the skill
- `description` (string-utf8 256): Detailed description

**Returns**: `(ok credential-id)` or error

**Effects**:
- Creates a new credential entry
- Increments issuer's total-attestations counter
- Assigns credential to holder's credential list

#### `verify-credential`
Submits a peer verification for a credential.

**Parameters**:
- `credential-id` (uint): ID of credential to verify
- `is-approved` (bool): Approval status
- `comment` (string-utf8 256): Verification comment

**Returns**: `(ok verification-id)` or error

**Requirements**:
- Verifier must have reputation >= 10
- Cannot verify own credentials
- Cannot verify same credential twice
- Credential must be active

**Effects**:
- Records verification entry
- Updates credential verification/rejection counts
- Adjusts holder reputation (+5 if approved, -2 if rejected)
- Rewards verifier with +2 reputation
- Increments verifier's total-verifications counter

#### `revoke-credential`
Revokes an active credential.

**Parameters**:
- `credential-id` (uint): ID of credential to revoke

**Returns**: `(ok true)` or error

**Authorization**: Only issuer or holder can revoke

**Effects**:
- Sets credential `is-active` to false

#### `grant-initial-reputation`
Grants initial reputation to bootstrap new users.

**Parameters**:
- `user` (principal): User to receive initial reputation

**Returns**: `(ok u10)` or error

**Requirements**:
- User must have 0 reputation (can only be called once per user)

**Effects**:
- Sets user reputation-score to 10

### Read-Only Functions

#### `get-user-reputation`
Retrieves reputation data for a user.

**Parameters**:
- `user` (principal): User to query

**Returns**: `(ok reputation-data)`

#### `get-credential`
Retrieves credential details.

**Parameters**:
- `credential-id` (uint): Credential to query

**Returns**: `(ok (some credential-data))` or `(ok none)`

#### `get-verification`
Retrieves verification details.

**Parameters**:
- `verification-id` (uint): Verification to query

**Returns**: `(ok (some verification-data))` or `(ok none)`

#### `has-verified-credential`
Checks if a user has verified a specific credential.

**Parameters**:
- `user` (principal): User to check
- `credential-id` (uint): Credential to check

**Returns**: `(ok true)` or `(ok false)`

#### `get-user-credential-count`
Gets the number of credentials held by a user.

**Parameters**:
- `user` (principal): User to query

**Returns**: `(ok count)`

#### `get-user-credential-at-index`
Retrieves a credential ID from a user's credential list.

**Parameters**:
- `user` (principal): User to query
- `index` (uint): Index in credential list

**Returns**: `(ok (some credential-id))` or `(ok none)`

#### `get-credential-trust-score`
Calculates net trust score for a credential.

**Parameters**:
- `credential-id` (uint): Credential to evaluate

**Returns**: `(ok score)` where score = verifications - rejections

## Deployment Guide

### Local Deployment (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .CredentialDAO grant-initial-reputation tx-sender)
```

### Testnet Deployment

1. Configure your testnet wallet in `settings/Testnet.toml`

2. Check the contract:
```bash
clarinet check
```

3. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

## Testing

### Running Tests

```bash
clarinet test
```

### Manual Testing

Use the Clarinet console for interactive testing:

```bash
clarinet console
```

Example test sequence:
```clarity
;; Grant initial reputation
(contract-call? .CredentialDAO grant-initial-reputation tx-sender)

;; Issue a credential
(contract-call? .CredentialDAO issue-credential
  tx-sender
  "Testing"
  u"Test credential")

;; Check credential
(contract-call? .CredentialDAO get-credential u0)

;; Check reputation
(contract-call? .CredentialDAO get-user-reputation tx-sender)
```

## Security Notes

### Design Considerations

1. **Reputation Requirements**: The 10-point minimum reputation threshold for verification prevents spam and ensures verifiers have some stake in the system.

2. **Self-Verification Prevention**: Users cannot verify their own credentials, preventing reputation gaming.

3. **One Verification Per User**: Each user can only verify a credential once, preventing vote stuffing.

4. **Dual Authorization for Revocation**: Both issuers and holders can revoke credentials, providing flexibility while maintaining control.

5. **Reputation Floor**: Reputation scores cannot go below zero, preventing negative spiral effects.

### Known Limitations

1. **Bootstrap Problem**: New users need someone to grant them initial reputation before they can verify credentials. Consider implementing additional onboarding mechanisms.

2. **No Verification Weight**: All verifications are weighted equally regardless of verifier reputation. Higher-reputation verifiers might deserve more weight.

3. **Immutable Verifications**: Once submitted, verifications cannot be changed or deleted.

4. **No Dispute Resolution**: The contract doesn't include a mechanism for resolving disputes about incorrect verifications.

5. **Block Height Timestamps**: Uses block height instead of actual timestamps, which may be less intuitive for time-based queries.

### Best Practices

- **Initial Reputation**: Use `grant-initial-reputation` judiciously and consider implementing additional verification for new users
- **Skill Naming**: Establish community standards for skill naming to ensure consistency
- **Verification Comments**: Encourage detailed, constructive comments to improve credential quality
- **Regular Audits**: Monitor reputation scores and verification patterns for gaming attempts
- **Gas Optimization**: Batch operations when possible to reduce transaction costs

### Audit Recommendations

Before mainnet deployment:
- Conduct formal security audit by qualified auditors
- Perform extensive testing with multiple user scenarios
- Test edge cases for reputation calculations
- Verify all access controls and authorization checks
- Test gas costs under various load conditions
- Review all arithmetic operations for overflow/underflow risks

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with clear description

## License

Specify your license here (e.g., MIT, Apache 2.0, GPL-3.0)

## Support

For questions and support:
- Open an issue in the repository
- Refer to [Clarity documentation](https://docs.stacks.co/clarity)
- Join the Stacks community forums

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Bitcoin's security for decentralized credential verification.
