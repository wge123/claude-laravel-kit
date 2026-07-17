<!--
Worked example of grill-with-docs output. Scenario: mid-interview about a
notification-delivery redesign, the user settled on retry semantics for
failed webhook deliveries. This is the pair of files that turn wrote — not
a transcript of the questions that led here. Filled from template.md.
-->

<!-- ============================================================ -->
<!-- docs/adr/0003-webhook-retries-are-exponential-with-a-cap.md   -->
<!-- ============================================================ -->

# ADR 0003: Webhook retries use exponential backoff with a 6-attempt cap

- Status: Accepted
- Date: 2026-07-14

## Context

Outbound `webhook delivery` currently retries on a fixed 30-second interval
forever, which means a customer endpoint that's down for a day generates
2,880 retry requests and can page the customer's own on-call for something
we already know is failing. We needed a bounded, back-off retry policy
before turning on delivery for the new `order.shipped` event, which is
higher volume than what shipped this fixed-interval scheme originally.

## Decision

Retries use exponential backoff — 30s, 1m, 2m, 4m, 8m, 16m — capped at 6
attempts total. After the 6th failure the delivery is marked `dead` and
surfaced in the customer's dashboard instead of retrying further. The
recommended alternative (unlimited retries with a longer fixed interval)
was rejected because it still pages downstream systems indefinitely for a
permanently broken endpoint, just less often.

## Consequences

- Bounds worst-case retry traffic per delivery to 6 requests instead of
  unbounded — removes the on-call-paging failure mode.
- A customer endpoint that recovers after the cap window (~31 minutes) gets
  no further automatic retry; they must replay from the dashboard. This is
  a real gap for slow-to-notice outages and is accepted for v1.
- Requires a `dead` delivery state and a manual-replay action, which is new
  surface area — tracked as follow-up implementation work, not a new
  decision.

<!-- ============================================================ -->
<!-- docs/glossary.md — new entry, inserted alphabetically         -->
<!-- ============================================================ -->

### webhook delivery

One attempt (or retry attempt) to POST an event payload to a customer's
configured endpoint URL. A delivery transitions `pending` → `succeeded` on
a 2xx response, or through up to 6 backoff retries to `dead` if every
attempt fails. See ADR 0003.
