# 16. Service auditing

Date: 2026-12-21

## Status

Accepted

## Context

We need an audit trail of changes and access to the service so we can establish who did what and when, support investigations and enable future monitoring.

## Decision

Use the [Audited gem](https://github.com/collectiveidea/audited) for model change tracking rather than bespoke logic. Store change history in a shared `audits` table, using JSONB for changed values.

Introduce coverage incrementally.

## Consequences

- Consistent change history captures the record, changed values, actor and time, with request ID and IP where available.
- Models must opt into auditing; operations that bypass Active Record callbacks are not captured.
- Audit history adds database storage and writes.
