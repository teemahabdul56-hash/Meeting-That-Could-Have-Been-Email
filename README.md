# Meeting-That-Could-Have-Been-Email

## Overview

**Meeting-That-Could-Have-Been-Email** is a blockchain-powered smart contract system designed to transform calendar invites into actionable summaries and provide merciful declines when meetings lack substance. Built on the Stacks blockchain using Clarity, this project aims to reduce meeting fatigue by analyzing meeting agendas and extracting meaningful action items.

## Problem Statement

In modern work environments, meetings often consume valuable time without delivering proportional value. Many meetings could have been handled via email or async communication. This system provides:

- **Automated agenda analysis** to detect when meeting goals are unclear or dissolve into vague discussions
- **Action item extraction** to distill concrete tasks from lengthy meetings
- **Transparent, immutable records** of meeting effectiveness stored on-chain

## Smart Contracts

This project consists of two core smart contracts:

### 1. agenda-entropy-analyzer

**Purpose**: Detects when meeting goals dissolve into vibes and measures agenda clarity.

**Key Features**:
- Analyzes meeting agenda structure and content
- Assigns entropy scores based on goal clarity
- Tracks meeting effectiveness over time
- Provides historical data for pattern recognition
- Enables users to rate and flag low-quality meeting invites

**Use Cases**:
- Identify meetings with unclear objectives before they happen
- Build organizational awareness of meeting quality
- Create accountability for meeting organizers

### 2. action-item-distiller

**Purpose**: Extracts 3 real tasks from 60 minutes of nodding.

**Key Features**:
- Parses meeting notes and transcripts
- Extracts concrete, actionable tasks
- Assigns ownership and priorities
- Tracks action item completion status
- Links action items back to source meetings

**Use Cases**:
- Automatically generate meeting summaries with action items
- Track task completion rates from meetings
- Measure actual productivity output from meeting time
- Provide clear post-meeting deliverables

## Architecture

The system is designed with the following principles:

- **Decentralized**: No central authority controls meeting records or analysis
- **Transparent**: All meeting data and scores are publicly auditable
- **Immutable**: Historical records cannot be tampered with
- **Simple**: No complex cross-contract dependencies or trait systems
- **Privacy-aware**: Sensitive meeting content can be hashed rather than stored directly

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet test suite with Vitest

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (v16+) for testing
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone <repository-url>

# Navigate to project directory
cd Meeting-That-Could-Have-Been-Email

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Project Structure

```
Meeting-That-Could-Have-Been-Email/
├── contracts/
│   ├── agenda-entropy-analyzer.clar
│   └── action-item-distiller.clar
├── tests/
│   ├── agenda-entropy-analyzer_test.ts
│   └── action-item-distiller_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Usage

### Analyzing Meeting Agendas

```clarity
;; Submit a meeting agenda for analysis
(contract-call? .agenda-entropy-analyzer analyze-agenda 
  u12345 
  "Quarterly sync to touch base on synergies"
  u1699876543)
```

### Extracting Action Items

```clarity
;; Extract action items from meeting notes
(contract-call? .action-item-distiller extract-items
  u12345
  "Meeting notes content..."
  (list "Update docs" "Review PR" "Schedule follow-up"))
```

## Data Models

### Meeting Record
- Meeting ID (unique identifier)
- Organizer address
- Title/agenda text
- Timestamp
- Entropy score
- Participant count
- Status (scheduled/completed/cancelled)

### Action Item
- Item ID
- Source meeting ID
- Description
- Assigned owner
- Priority level
- Status (pending/in-progress/completed)
- Completion timestamp

## Security Considerations

- All write operations require sender authentication
- Only meeting organizers can update their meeting records
- Action item ownership is explicitly tracked
- Historical data is immutable once recorded

## Future Enhancements

- Integration with calendar APIs
- AI-powered meeting content analysis
- Reputation system for meeting organizers
- Token rewards for efficient meetings
- DAO governance for system parameters

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

This project is open source and available under the MIT License.

## Contact

For questions or support, please open an issue in the GitHub repository.

---

**Remember**: The best meeting is the one that never had to happen. 📧 > 📅
