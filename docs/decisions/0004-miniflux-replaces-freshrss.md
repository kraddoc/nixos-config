# ADR-0004: Miniflux replaces FreshRSS

- Record created: 2026-12-16
- Historical change: 2026-10-10, commit `5fd9303`
- Status: Reconstructed historical record

## Context

The commit is titled “switched freshrss for miniflux”. The current self-hosted service aggregator imports Miniflux and does not import FreshRSS.

## Decision

- **Confirmed:** Miniflux replaced FreshRSS in the self-hosted service configuration.
- **Unknown:** the reason for the replacement, feature requirements, and migration or data-retention process.

## Alternatives

FreshRSS was the previous configured service. No other alternatives are recorded.

## Consequences

The active configuration runs Miniflux with a PostgreSQL container and persistent database directory. The history inspected here does not establish how any previous FreshRSS data was migrated or retained.

## Historical evidence

- **Confirmed:** commit `5fd9303` title and current import graph.
- **Unknown:** the commit title does not state the motivation or migration details.
