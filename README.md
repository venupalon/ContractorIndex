# ContractorIndex

A decentralized reputation and escrow management system for independent contractors built on the Stacks blockchain. This smart contract enables trustless job agreements, client attestations, and dispute resolution while maintaining transparent contractor reputation scores.

## Overview

ContractorIndex provides a comprehensive framework for managing contractor-client relationships through blockchain technology. The system tracks delivery reliability, quality ratings, and client satisfaction while offering built-in escrow functionality and dispute resolution mechanisms.

## Features

- **Contractor Registration**: On-chain contractor profiles with reputation tracking
- **Escrow-Based Job Management**: Secure fund holding until job completion
- **Multi-Dimensional Ratings**: Track delivery, quality, and satisfaction scores separately
- **Reputation Scoring**: Automated calculation of contractor reputation (0-100 scale)
- **Client Attestations**: Immutable proof of job completion and quality
- **Dispute Resolution**: Built-in dispute mechanism with multiple resolution options
- **Transparency**: All ratings, jobs, and disputes are publicly verifiable on-chain

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Version**: 1.0.0

### Rating System

- Rating Scale: 1-5 for each category
- Categories: Delivery, Quality, Satisfaction
- Reputation Score: Calculated as average of completion rate and rating performance (0-100)

### Financial Parameters

- Dispute Fee: 1 STX (1,000,000 micro-STX)
- Escrow: Client-defined amount per job

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ContractorIndex
```

2. Navigate to the contract directory:
```bash
cd ContractorIndex_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run Clarinet checks:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Register as a Contractor

```clarity
(contract-call? .ContractorIndex register-contractor)
```

### Create a Job with Escrow

```clarity
(contract-call? .ContractorIndex create-job
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; contractor address
  u5000000                                       ;; 5 STX in micro-STX
  "Website redesign project")                     ;; job description
```

### Attest Job Completion (Client)

```clarity
(contract-call? .ContractorIndex attest-job
  u0                                    ;; job-id
  u5                                    ;; delivery score (1-5)
  u4                                    ;; quality score (1-5)
  u5                                    ;; satisfaction score (1-5)
  "Excellent work, delivered on time")  ;; comments
```

### Query Contractor Reputation

```clarity
(contract-call? .ContractorIndex get-contractor-reputation-score
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Raise a Dispute

```clarity
(contract-call? .ContractorIndex raise-dispute
  u0                                           ;; job-id
  "Work not completed according to specifications")  ;; reason
```

## Contract Functions Documentation

### Public Functions

#### register-contractor
Registers the caller as a contractor in the system.

**Parameters**: None

**Returns**: `(response bool uint)`

**Errors**:
- `ERR-ALREADY-EXISTS (u101)`: Contractor already registered

---

#### create-job
Creates a new job with escrow funds locked in the contract.

**Parameters**:
- `contractor` (principal): Address of the contractor
- `amount` (uint): Escrow amount in micro-STX
- `description` (string-ascii 256): Job description

**Returns**: `(response uint uint)` - Job ID on success

**Errors**:
- `ERR-NOT-FOUND (u102)`: Contractor not registered
- `ERR-INSUFFICIENT-FUNDS (u104)`: Insufficient STX balance

---

#### attest-job
Client attests to job completion with ratings, releasing escrow to contractor.

**Parameters**:
- `job-id` (uint): ID of the job
- `delivery-score` (uint): Delivery rating (1-5)
- `quality-score` (uint): Quality rating (1-5)
- `satisfaction-score` (uint): Satisfaction rating (1-5)
- `comments` (string-ascii 500): Review comments

**Returns**: `(response bool uint)`

**Errors**:
- `ERR-NOT-FOUND (u102)`: Job not found
- `ERR-NOT-AUTHORIZED (u100)`: Caller is not the client
- `ERR-ALREADY-ATTESTED (u105)`: Job already attested
- `ERR-INVALID-RATING (u103)`: Rating outside valid range

---

#### raise-dispute
Raises a dispute for a job (client or contractor only).

**Parameters**:
- `job-id` (uint): ID of the disputed job
- `reason` (string-ascii 500): Dispute reason

**Returns**: `(response uint uint)` - Dispute ID on success

**Errors**:
- `ERR-NOT-FOUND (u102)`: Job not found
- `ERR-NOT-AUTHORIZED (u100)`: Caller not associated with job
- `ERR-DISPUTE-ALREADY-EXISTS (u107)`: Dispute already exists for job
- `ERR-CANNOT-DISPUTE (u110)`: Job already completed
- `ERR-INSUFFICIENT-FUNDS (u104)`: Insufficient funds for dispute fee

---

#### resolve-dispute
Resolves a dispute (contract owner only).

**Parameters**:
- `dispute-id` (uint): ID of the dispute
- `resolution` (string-ascii 20): Resolution type ("resolved-client", "resolved-contractor", or "resolved-split")
- `resolution-notes` (string-ascii 500): Resolution explanation

**Returns**: `(response bool uint)`

**Errors**:
- `ERR-DISPUTE-NOT-FOUND (u109)`: Dispute not found
- `ERR-NOT-FOUND (u102)`: Associated job not found
- `ERR-NOT-AUTHORIZED (u100)`: Caller is not contract owner
- `ERR-INVALID-STATUS (u108)`: Dispute not in open status

**Resolution Options**:
- `resolved-client`: Full escrow returned to client
- `resolved-contractor`: Full escrow paid to contractor
- `resolved-split`: Escrow split 50/50 between parties

---

#### deactivate-contractor
Deactivates the caller's contractor account.

**Parameters**: None

**Returns**: `(response bool uint)`

**Errors**:
- `ERR-NOT-FOUND (u102)`: Contractor not registered

---

#### reactivate-contractor
Reactivates the caller's contractor account.

**Parameters**: None

**Returns**: `(response bool uint)`

**Errors**:
- `ERR-NOT-FOUND (u102)`: Contractor not registered

---

### Read-Only Functions

#### get-contractor
Retrieves contractor profile information.

**Parameters**:
- `contractor` (principal): Contractor address

**Returns**: `(optional {total-jobs: uint, completed-jobs: uint, total-rating-points: uint, registration-block: uint, is-active: bool})`

---

#### get-job
Retrieves job details.

**Parameters**:
- `job-id` (uint): Job identifier

**Returns**: Job record with all details including status, ratings, and parties involved

---

#### get-attestation
Retrieves attestation details for a job.

**Parameters**:
- `job-id` (uint): Job identifier

**Returns**: Attestation record with scores and comments

---

#### get-dispute
Retrieves dispute details.

**Parameters**:
- `dispute-id` (uint): Dispute identifier

**Returns**: Dispute record with status and resolution information

---

#### get-contractor-average-rating
Calculates the average rating for a contractor.

**Parameters**:
- `contractor` (principal): Contractor address

**Returns**: `(response uint uint)` - Average rating (1-5 scale)

---

#### get-contractor-reputation-score
Calculates the overall reputation score for a contractor.

**Parameters**:
- `contractor` (principal): Contractor address

**Returns**: `(response uint uint)` - Reputation score (0-100 scale)

**Calculation**: `(completion_rate + rating_score) / 2`
- `completion_rate`: (completed_jobs / total_jobs) * 100
- `rating_score`: (average_rating / 5) * 100

## Deployment Guide

### Deploy to Devnet

1. Start Clarinet console:
```bash
clarinet integrate
```

2. Deploy the contract:
```clarity
::deploy_contract
```

### Deploy to Testnet

1. Configure settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

### Deploy to Mainnet

1. Review and update `settings/Mainnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --mainnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/)

## Job Lifecycle

1. **Creation**: Client creates job with escrow funds locked in contract
2. **In Progress**: Contractor completes work (status: "pending")
3. **Completion Path A - Normal**:
   - Client attests with ratings
   - Escrow released to contractor
   - Reputation updated
4. **Completion Path B - Disputed**:
   - Either party raises dispute (pays 1 STX fee)
   - Contract owner reviews and resolves
   - Funds distributed based on resolution

## Job Status States

- `pending`: Job created, awaiting completion
- `completed`: Successfully attested and paid
- `disputed`: Dispute raised, awaiting resolution
- `resolved`: Dispute resolved by contract owner

## Security Notes

### Access Controls

- Only registered contractors can receive jobs
- Only clients can attest to their own jobs
- Only job participants (client or contractor) can raise disputes
- Only contract owner can resolve disputes
- Contractors can manage their own account activation status

### Financial Security

- Escrow funds are locked in the contract until completion or dispute resolution
- Dispute fee discourages frivolous disputes
- All STX transfers use `stx-transfer?` with proper error handling
- No re-entrancy vulnerabilities due to Clarity's design

### Data Integrity

- Attestations are immutable once submitted
- Jobs cannot be attested twice
- Disputes cannot be raised after completion
- Only one dispute allowed per job
- All ratings validated within 1-5 range

### Recommendations

1. **For Clients**:
   - Only create jobs with registered contractors
   - Verify contractor reputation before engaging
   - Document job requirements off-chain
   - Review work thoroughly before attestation

2. **For Contractors**:
   - Maintain active status for visibility
   - Complete jobs as specified to build reputation
   - Communicate clearly with clients
   - Only raise disputes when genuinely warranted

3. **For Contract Owner**:
   - Review dispute evidence thoroughly
   - Document resolution reasoning
   - Apply consistent resolution standards
   - Consider implementing multi-sig ownership for production

## Error Codes Reference

| Code | Name | Description |
|------|------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission for action |
| u101 | ERR-ALREADY-EXISTS | Entity already exists (e.g., contractor already registered) |
| u102 | ERR-NOT-FOUND | Requested entity not found |
| u103 | ERR-INVALID-RATING | Rating outside valid range (1-5) |
| u104 | ERR-INSUFFICIENT-FUNDS | Insufficient STX balance |
| u105 | ERR-ALREADY-ATTESTED | Job already has attestation |
| u106 | ERR-ESCROW-NOT-FOUND | Escrow record not found |
| u107 | ERR-DISPUTE-ALREADY-EXISTS | Dispute already exists for job |
| u108 | ERR-INVALID-STATUS | Invalid status for operation |
| u109 | ERR-DISPUTE-NOT-FOUND | Dispute not found |
| u110 | ERR-CANNOT-DISPUTE | Cannot dispute completed job |

## Data Structures

### Contractor Profile
```clarity
{
  total-jobs: uint,
  completed-jobs: uint,
  total-rating-points: uint,
  registration-block: uint,
  is-active: bool
}
```

### Job Record
```clarity
{
  contractor: principal,
  client: principal,
  amount: uint,
  description: (string-ascii 256),
  created-at: uint,
  completed-at: (optional uint),
  status: (string-ascii 20),
  delivery-rating: (optional uint),
  quality-rating: (optional uint),
  satisfaction-rating: (optional uint),
  attested: bool
}
```

### Attestation Record
```clarity
{
  client: principal,
  delivery-score: uint,
  quality-score: uint,
  satisfaction-score: uint,
  comments: (string-ascii 500),
  attested-at: uint
}
```

### Dispute Record
```clarity
{
  job-id: uint,
  raised-by: principal,
  reason: (string-ascii 500),
  status: (string-ascii 20),
  created-at: uint,
  resolved-at: (optional uint),
  resolution-notes: (optional (string-ascii 500))
}
```

## License

This project is provided as-is for educational and commercial use.

## Contributing

Contributions are welcome. Please ensure all tests pass and follow Clarity best practices.

## Support

For issues, questions, or contributions, please open an issue in the repository.
