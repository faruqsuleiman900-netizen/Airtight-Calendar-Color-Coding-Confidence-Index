## Overview

This PR introduces two smart contracts that quantify and predict the relationship between calendar organization and actual productivity outcomes on the Stacks blockchain.

## Changes

### Contract 1: Meeting Acceptance to Outcome Dissonance

Models how "optional" meetings consume mandatory energy by tracking:

- Meeting metadata (type, duration, attendees)
- Energy expenditure metrics per meeting
- Satisfaction ratings and outcome values
- Dissonance scores between expected and actual meeting value
- User statistics across all attended meetings

**Key Features:**
- `register-meeting` - Create new meeting records with expected parameters
- `log-attendance` - Track user participation and energy spent
- `rate-meeting` - Collect satisfaction ratings post-meeting
- `complete-meeting` - Calculate final dissonance scores
- `calculate-meeting-efficiency` - Analyze expected vs actual outcomes

### Contract 2: Calendar Block Evaporation Forecast

Predicts the half-life of focus blocks under stakeholder pressure by monitoring:

- Focus block creation with priority levels
- Real-time interruption tracking with severity ratings
- Stakeholder pressure indices
- Evaporation rate calculations
- Block survival forecasting

**Key Features:**
- `create-focus-block` - Schedule new focus time with duration and priority
- `start-focus-block` - Activate a scheduled block
- `record-interruption` - Log stakeholder interruptions with severity
- `complete-focus-block` - Calculate evaporation rate and half-life
- `forecast-block-survival` - Predict future block completion probability

## Technical Implementation

**Data Structures:**
- Maps for meetings, focus blocks, interruptions, and user statistics
- Constants for meeting types, priority levels, and status codes
- Comprehensive error handling with descriptive error codes

**Business Logic:**
- Evaporation rate calculation based on duration loss and interruption frequency
- Half-life prediction using exponential decay models
- Dissonance scoring between expected and actual values
- Stakeholder reputation tracking based on interruption patterns

**Read-Only Functions:**
- Platform-wide statistics aggregation
- Individual meeting and block queries
- User performance metrics
- Pressure impact analysis

## Contract Specifications

**Meeting Acceptance to Outcome Dissonance:**
- 287 lines of Clarity code
- 5 public functions, 6 read-only functions, 2 private helpers
- Comprehensive error handling (9 error codes)
- User statistics tracking and aggregation

**Calendar Block Evaporation Forecast:**
- 391 lines of Clarity code
- 5 public functions, 7 read-only functions, 3 private helpers
- Advanced forecasting algorithms
- Multi-dimensional data tracking

## Testing

Contracts validated with `clarinet check` - all syntax checks passed with 2 contracts verified.

## Benefits

1. **Transparency**: Immutable on-chain records of productivity patterns
2. **Insights**: Data-driven understanding of meeting effectiveness
3. **Forecasting**: Predictive analytics for calendar planning
4. **Accountability**: Stakeholder pressure tracking and reputation scores
5. **Privacy**: Pseudonymous participation with optional disclosure

## Future Enhancements

- Integration with external calendar APIs
- Machine learning models for enhanced predictions
- Token rewards for productivity achievements
- Cross-organizational benchmarking capabilities
- DAO governance for metric definitions
