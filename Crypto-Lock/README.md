# TimeCapsule - Decentralized Time-Locked Memory Preservation Platform

A sophisticated blockchain system for creating, preserving, and sharing time-locked personal memories built on the Stacks blockchain using the Clarity smart contract language.

## Overview

TimeCapsule enables users to create digital time capsules that unlock automatically after specified durations. This decentralized platform provides a secure and immutable way to preserve memories, messages, and content for future access.

## Features

- **Time-Locked Storage**: Create capsules that unlock automatically after a specified duration
- **Privacy Controls**: Choose between public and private capsules
- **Designated Viewers**: Assign specific users who can access private capsules
- **Discovery System**: Find random public capsules that have been unlocked
- **User Management**: Track and manage multiple capsules per user
- **Metadata Support**: Rich metadata including titles, descriptions, and content types
- **Administrative Controls**: Owner-only functions to manage system parameters

## Contract Architecture

### Core Data Structures

The contract uses several maps to store capsule data:

- `capsule-creators`: Maps capsule IDs to creator addresses
- `capsule-content-hashes`: Stores content hash fingerprints
- `capsule-unlock-block-heights`: Time lock expiration blocks
- `capsule-privacy-settings`: Privacy mode flags
- `capsule-designated-viewers`: Authorized viewer addresses
- `user-owned-capsules`: User's capsule collections

### System Parameters

- **Minimum Lock Duration**: 1 block (configurable)
- **Maximum Lock Duration**: 52,560 blocks (~1 year, configurable)
- **Maximum Capsules Per User**: 127 capsules (configurable)

## Core Functions

### Creating Time Capsules

```clarity
(create-time-capsule 
  content-hash-fingerprint
  display-title
  detailed-description
  content-format-type
  lock-duration-blocks
  enable-privacy-mode
  designated-viewer-address
  has-designated-viewer-set)
```

Creates a new time capsule with the specified parameters. All text fields are required and cannot be empty.

### Unlocking Time Capsules

```clarity
(unlock-time-capsule capsule-identifier)
```

Unlocks a time capsule if the time lock has expired and the caller has appropriate permissions.

### Managing Capsules

```clarity
(deactivate-time-capsule capsule-identifier)
(reset-capsule-access-history capsule-identifier)
```

Creator-only functions to deactivate capsules or reset access tracking.

## Read-Only Functions

### Capsule Information

- `get-capsule-full-information`: Retrieve complete capsule data
- `get-capsule-time-lock-info`: Check time lock status and remaining time
- `check-capsule-discoverability`: Verify if a capsule is discoverable

### Discovery System

- `discover-random-public-capsule`: Find a random unlocked public capsule

### User Management

- `get-user-capsule-collection`: Get all capsules owned by a user
- `get-total-capsule-count`: Get total number of capsules in the system

### System Parameters

- `get-minimum-lock-duration`
- `get-maximum-lock-duration`
- `get-maximum-capsules-per-user`
- `get-all-system-parameters`

## Administrative Functions

Contract owner can update system parameters:

- `update-minimum-lock-duration`
- `update-maximum-lock-duration`
- `update-maximum-capsules-per-user`
- `update-system-parameters`: Update multiple parameters atomically

## Error Codes

- `ERR-OWNER-ONLY (100)`: Function restricted to contract owner
- `ERR-CAPSULE-ALREADY-OPENED (101)`: Capsule has already been accessed
- `ERR-TIME-LOCK-NOT-EXPIRED (102)`: Time lock period has not yet expired
- `ERR-CAPSULE-NOT-FOUND (103)`: Capsule does not exist or is inactive
- `ERR-UNAUTHORIZED-VIEWER (104)`: User lacks permission to access capsule
- `ERR-INVALID-INPUT-PARAMETERS (105)`: Invalid function parameters provided
- `ERR-NOT-CAPSULE-CREATOR (106)`: Function restricted to capsule creator
- `ERR-NO-DISCOVERABLE-CAPSULES (107)`: No public capsules available for discovery
- `ERR-USER-CAPSULE-LIMIT-REACHED (108)`: User has reached maximum capsule limit
- `ERR-REQUIRED-FIELD-EMPTY (109)`: Required text field cannot be empty
- `ERR-INVALID-DESIGNATED-VIEWER (110)`: Invalid designated viewer address
- `ERR-INVALID-PARAMETER-VALUE (111)`: Parameter value outside acceptable range

## Usage Examples

### Creating a Public Capsule

```clarity
(create-time-capsule 
  "QmHash123..." 
  "My 2025 Predictions" 
  "Predictions about technology in 2025" 
  "text/plain" 
  u5256  ; ~6 months
  false  ; public
  'SP000000000000000000002Q6VF78  ; no designated viewer
  false)
```

### Creating a Private Capsule with Designated Viewer

```clarity
(create-time-capsule 
  "QmHash456..." 
  "Anniversary Message" 
  "Special message for our 10th anniversary" 
  "text/plain" 
  u10512  ; ~1 year
  true   ; private
  'SP1234567890ABCDEF  ; designated viewer
  true)
```

### Unlocking a Capsule

```clarity
(unlock-time-capsule u42)
```

### Discovering Random Public Capsules

```clarity
(discover-random-public-capsule)
```

## Privacy and Access Control

### Public Capsules
- Accessible by anyone after time lock expires
- Discoverable through the discovery system
- Access is automatically tracked

### Private Capsules
- Only accessible by creator and designated viewer (if set)
- Not discoverable through public discovery system
- Access by non-creators is tracked

## Security Considerations

- All capsule content should be stored off-chain with only content hashes stored on-chain
- Time locks are enforced at the block level and cannot be bypassed
- Private capsule access is strictly controlled
- Input validation prevents empty required fields and invalid parameters
- User capsule limits prevent storage abuse