# BookVerse 📚

A decentralized publishing platform built on the Stacks blockchain that revolutionizes how books are published through chapter-based releases and community-driven approval systems.

## Overview

BookVerse enables authors to submit book proposals, receive community feedback through reader pledges, and publish chapters incrementally. The platform uses a democratic approval system where readers stake STX tokens to vote on book proposals, creating a sustainable ecosystem for authors and engaged readers.

## Key Features

- **Decentralized Publishing**: Authors submit proposals directly to the blockchain
- **Community Approval**: Readers pledge STX tokens to vote on book proposals
- **Chapter-Based Releases**: Books are published incrementally, chapter by chapter
- **Transparent Funding**: Clear advance payments and chapter budgets
- **Democratic Decision Making**: 68% reader approval threshold for publication
- **Author Protection**: Only authors can manage their own book drafts

## Smart Contract Architecture

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MIN_READER_PLEDGE` | 400 µSTX | Minimum pledge required to vote |
| `REVIEW_PERIOD` | 1,200 blocks | ~12.5 days for community review |
| `READER_APPROVAL` | 680/1000 | 68% approval threshold |
| `MAX_BOOK_ADVANCE` | 900,000,000 µSTX | Maximum advance payment |
| `MIN_TITLE_LENGTH` | 8 characters | Minimum book title length |
| `MIN_SYNOPSIS_LENGTH` | 20 characters | Minimum synopsis/outline length |

### Data Structures

#### BookContracts
Stores comprehensive book information including:
- Author details and metadata
- Financial terms (advance, chapter budgets)
- Review timeline and status
- Community voting tallies

#### ChapterDrafts
Manages individual chapter information:
- Chapter budget allocation
- Outline and manuscript links
- Publication status

#### ReaderPledges
Tracks reader investments and votes:
- Pledge amounts and endorsements
- Committed funds per reader

## Usage Guide

### For Authors

#### 1. Submit a Book Proposal

```clarity
(contract-call? .bookverse submit-book-proposal
    "The Great Adventure"        ;; book-title (8-100 chars)
    "An epic journey through..." ;; genre-synopsis (20-500 chars)
    u50000000                    ;; total-advance (in µSTX)
    u8)                          ;; chapter-count (1-12 chapters)
```

**Requirements:**
- Title: 8-100 ASCII characters
- Synopsis: 20-500 ASCII characters
- Advance: 1 - 900,000,000 µSTX
- Chapters: 1-12 chapters maximum

#### 2. Draft Individual Chapters

```clarity
(contract-call? .bookverse draft-chapter
    u1                           ;; book-id
    u0                           ;; chapter-id (0-indexed)
    u5000000                     ;; chapter-budget (in µSTX)
    "Chapter 1 introduces...")   ;; chapter-outline (20+ chars)
```

#### 3. Upload Chapter Manuscripts

```clarity
(contract-call? .bookverse upload-chapter-manuscript
    u1                           ;; book-id
    u0                           ;; chapter-id
    "ipfs://Qm...")             ;; manuscript-link (IPFS/web URL)
```

### For Readers

#### Cast Your Review Vote

```clarity
(contract-call? .bookverse cast-reader-review
    u1          ;; book-id
    true        ;; endorse (true = approve, false = reject)
    u1000000)   ;; pledge-amount (min 400 µSTX)
```

**Voting Power:** Your influence is proportional to your pledge amount. Higher pledges = more voting weight in the approval decision.

**Timeline:** You have ~12.5 days (1,200 blocks) from proposal submission to cast your vote.

### For Publishers

#### Release Chapter Payments

```clarity
(contract-call? .bookverse release-chapter-payment
    u1    ;; book-id
    u0)   ;; chapter-id
```

**Authority:** Only the publisher chief (contract deployer) can release payments to authors after chapter completion.

## Workflow

```mermaid
graph TD
    A[Author Submits Proposal] --> B[Community Review Period]
    B --> C{68% Approval?}
    C -->|Yes| D[Book Approved - WRITING Status]
    C -->|No| E[Book Rejected]
    D --> F[Author Drafts Chapter]
    F --> G[Author Uploads Manuscript]
    G --> H[Publisher Reviews & Releases Payment]
    H --> I[Chapter Published]
    I --> J{More Chapters?}
    J -->|Yes| F
    J -->|No| K[Book Complete - BESTSELLER Status]
```

## Book Status Lifecycle

- **REVIEWING**: Community voting in progress
- **WRITING**: Approved, author working on chapters
- **BESTSELLER**: All chapters completed and published

## Chapter Status Lifecycle

- **DRAFTING**: Chapter outline created
- **EDITING**: Manuscript uploaded, awaiting review
- **PUBLISHED**: Chapter released and payment sent

## Read-Only Functions

### Query Book Information
```clarity
(contract-call? .bookverse get-book u1)
```

### Check Chapter Details
```clarity
(contract-call? .bookverse get-chapter u1 u0)
```

### View Reader Pledge
```clarity
(contract-call? .bookverse get-reader-pledge u1 'SP...)
```

### Get Publishing Decision
```clarity
(contract-call? .bookverse get-publishing-decision u1)
```
