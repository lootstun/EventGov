# EventGov

Collaborative voting contract for community event organization and venue selection through participatory preference aggregation and event fund pooling.

## Overview

EventGov is a Clarity smart contract built for the Stacks blockchain that enables communities to organize events through decentralized governance. Community members can propose venue options, vote on their preferences, and pool funds together to support events. The contract implements a weighted voting system where contribution amounts influence voting power, creating an incentive-aligned mechanism for community decision-making.

## Features

- **Event Creation**: Organizers can create events with customizable titles, descriptions, and voting deadlines
- **Venue Proposals**: Community members can propose up to 10 venue options per event with location details and cost estimates
- **Weighted Voting**: Voting power scales with STX contributions (1 base vote + 1 additional vote per STX contributed)
- **Fund Pooling**: Contributors can pool STX to support event funding
- **Event Lifecycle Management**: Full lifecycle support including active, voting-closed, finalized, and cancelled states
- **Refund System**: Automatic refund capability for cancelled events
- **Organizer Controls**: Event organizers can close voting, finalize events, and withdraw pooled funds

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Epoch | Latest |
| Max Venues Per Event | 10 |
| Vote Weight Formula | 1 + (contribution / 1,000,000 microSTX) |

### Event Status Codes

| Status | Code | Description |
|--------|------|-------------|
| Active | 1 | Event is open for venue proposals and voting |
| Voting Closed | 2 | Voting has ended, awaiting finalization |
| Finalized | 3 | Winner declared, funds available for withdrawal |
| Cancelled | 4 | Event cancelled, refunds available |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | u100 | Caller lacks permission for this action |
| ERR-EVENT-NOT-FOUND | u101 | Specified event does not exist |
| ERR-VENUE-NOT-FOUND | u102 | Specified venue does not exist |
| ERR-ALREADY-VOTED | u103 | User has already voted for this event |
| ERR-EVENT-NOT-ACTIVE | u104 | Event is not in active status |
| ERR-VOTING-CLOSED | u105 | Voting deadline has passed |
| ERR-INVALID-AMOUNT | u106 | Contribution amount is invalid |
| ERR-INSUFFICIENT-FUNDS | u107 | Insufficient funds for operation |
| ERR-EVENT-NOT-FINALIZED | u108 | Event has not been finalized |
| ERR-ALREADY-CLAIMED | u109 | Refund has already been claimed |
| ERR-NO-CONTRIBUTION | u110 | No contribution found for user |
| ERR-INVALID-STATUS | u111 | Invalid status transition |
| ERR-MAX-VENUES-REACHED | u112 | Maximum venue limit reached |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)
- Node.js v16+ (optional, for testing frameworks)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/EventGov.git
cd EventGov
```

2. Navigate to the contract directory:
```bash
cd EventGov_contract
```

3. Verify the setup:
```bash
clarinet check
```

4. Run the test suite:
```bash
clarinet test
```

## Usage Examples

### Creating an Event

```clarity
;; Create a new event with a voting deadline at block 150000
(contract-call? .EventGov create-event
    "Community Meetup Q1 2025"
    "Quarterly gathering for community members to network and discuss upcoming projects."
    u150000
)
;; Returns: (ok u0) - the event ID
```

### Adding a Venue Option

```clarity
;; Add a venue to event ID 0
(contract-call? .EventGov add-venue
    u0
    "Downtown Convention Center"
    "123 Main Street, Downtown District"
    u5000000000  ;; 5000 STX estimated cost
)
;; Returns: (ok u0) - the venue ID
```

### Contributing Funds

```clarity
;; Contribute 100 STX to event ID 0
(contract-call? .EventGov contribute-to-event
    u0
    u100000000  ;; 100 STX in microSTX
)
;; Returns: (ok true)
```

### Voting for a Venue

```clarity
;; Vote for venue ID 1 in event ID 0
(contract-call? .EventGov vote-for-venue u0 u1)
;; Returns: (ok true)
```

### Organizer Operations

```clarity
;; Close voting for event ID 0 (organizer only)
(contract-call? .EventGov close-voting u0)

;; Finalize event with winning venue ID 1 (organizer only)
(contract-call? .EventGov finalize-event u0 u1)

;; Withdraw pooled funds after finalization (organizer only)
(contract-call? .EventGov withdraw-event-funds u0)

;; Cancel event if needed (organizer only)
(contract-call? .EventGov cancel-event u0)
```

### Claiming Refunds

```clarity
;; Claim refund for cancelled event
(contract-call? .EventGov claim-refund u0)
;; Returns: (ok u<refund-amount>)
```

## Contract Functions Documentation

### Public Functions

#### create-event
Creates a new event for community voting.

**Parameters:**
- `title` (string-ascii 100): Event title
- `description` (string-ascii 500): Event description
- `voting-deadline` (uint): Block height when voting closes

**Returns:** `(response uint uint)` - Event ID on success

---

#### add-venue
Adds a venue option to an existing event.

**Parameters:**
- `event-id` (uint): Target event ID
- `name` (string-ascii 100): Venue name
- `location` (string-ascii 200): Venue address/location
- `estimated-cost` (uint): Estimated cost in microSTX

**Returns:** `(response uint uint)` - Venue ID on success

---

#### vote-for-venue
Casts a weighted vote for a venue option.

**Parameters:**
- `event-id` (uint): Target event ID
- `venue-id` (uint): Target venue ID

**Returns:** `(response bool uint)` - Success status

---

#### contribute-to-event
Contributes STX to an event's fund pool.

**Parameters:**
- `event-id` (uint): Target event ID
- `amount` (uint): Amount in microSTX

**Returns:** `(response bool uint)` - Success status

---

#### close-voting
Closes voting for an event (organizer only).

**Parameters:**
- `event-id` (uint): Target event ID

**Returns:** `(response bool uint)` - Success status

---

#### finalize-event
Finalizes event and declares winning venue (organizer only).

**Parameters:**
- `event-id` (uint): Target event ID
- `winning-venue-id` (uint): ID of the winning venue

**Returns:** `(response bool uint)` - Success status

---

#### cancel-event
Cancels an event and enables refunds (organizer only).

**Parameters:**
- `event-id` (uint): Target event ID

**Returns:** `(response bool uint)` - Success status

---

#### claim-refund
Claims refund for a cancelled event.

**Parameters:**
- `event-id` (uint): Target event ID

**Returns:** `(response uint uint)` - Refund amount on success

---

#### withdraw-event-funds
Withdraws pooled funds after event finalization (organizer only).

**Parameters:**
- `event-id` (uint): Target event ID

**Returns:** `(response uint uint)` - Withdrawn amount on success

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-event` | event-id | optional tuple | Get event details |
| `get-venue` | event-id, venue-id | optional tuple | Get venue details |
| `get-user-vote` | event-id, voter | optional tuple | Get user's vote |
| `get-contribution` | event-id, contributor | optional tuple | Get contribution details |
| `get-event-count` | none | uint | Get total number of events |
| `has-voted` | event-id, voter | bool | Check if user has voted |
| `get-status-name` | status | string | Get human-readable status |
| `get-winning-venue` | event-id | optional tuple | Get winning venue for finalized event |
| `calculate-vote-weight` | event-id, voter | uint | Calculate potential vote weight |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd EventGov_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply the deployment:
```bash
clarinet deployments apply --mainnet
```

## Security Notes

### Access Control
- Only event organizers can close voting, finalize events, cancel events, and withdraw funds
- The contract validates organizer identity through the stored `organizer` field for each event

### Fund Safety
- Contributed funds are held by the contract until event finalization or cancellation
- Refunds are only available for cancelled events
- Each contribution can only be refunded once (tracked via `claimed` flag)
- Withdrawal is only possible after event finalization

### Voting Integrity
- Each address can only vote once per event
- Votes cannot be changed after submission
- Voting is blocked after the deadline block height
- Vote weight is calculated at voting time based on current contribution

### Important Considerations
- The organizer manually selects the winning venue during finalization; the contract does not automatically select the highest-voted venue
- Voting deadline is based on block height, not timestamp
- Maximum of 10 venues per event prevents storage exhaustion
- STX transfers use the standard `stx-transfer?` function with proper authorization

### Recommended Practices
- Verify event details before contributing funds
- Check voting deadlines before participating
- Review venue proposals thoroughly before voting
- Event organizers should communicate winning criteria to participants

## Project Structure

```
EventGov/
├── README.md
└── EventGov_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── EventGov.clar
    └── settings/
        ├── Devnet.toml
        ├── Testnet.toml
        └── Mainnet.toml
```

## License

This project is open source. See the LICENSE file for details.

## Contributing

Contributions are welcome. Please submit pull requests with clear descriptions of changes and ensure all tests pass before submission.
