<!--
EXAMPLE: a filled handoff prompt, as it would be printed and saved after a
real brainstorming session. Compare against template.md — this is that
skeleton with every placeholder resolved from an actual conversation.

Scenario: ~20-minute session about adding offline support to a note-taking
app. The user opened with "should we add offline mode?", the conversation
explored sync-conflict approaches, ruled out a full CRDT rewrite, and
converged on a scoped first version. This is what "handoff" produced.
-->

## Objective
Add offline support to the notes app so users can keep reading and editing
notes without a connection, with changes syncing automatically once they're
back online.

## Key Decisions Made
- Local-first writes: every edit lands in local storage immediately; sync to
  the server happens in the background, not on the critical path of saving.
- Conflict strategy is last-write-wins at the note level (not field-level
  merge, not a full CRDT) — acceptable because notes are single-owner in this
  app, no concurrent multi-device editing is supported yet.
- Sync runs on reconnect and every 60s while online, not on every keystroke.
- Offline state surfaces as a small persistent banner, not a modal or toast —
  it shouldn't interrupt typing.

## Scope
- **In scope:** local write queue, background sync on reconnect, offline
  indicator in the UI, last-write-wins conflict resolution.
- **Out of scope:** multi-device concurrent editing, field-level merge/CRDTs,
  offline support for search or attachments (deferred — separate effort).

## Constraints
The app already uses IndexedDB for a local cache layer (see `db/cache.ts`) —
reuse that instead of introducing a second storage mechanism. The existing
sync endpoint (`PATCH /notes/:id`) has no `updatedAt` conflict check today,
so last-write-wins needs that field added server-side before the client can
rely on it.

## Acceptance Criteria
- Editing a note with no network connection saves locally and shows the
  offline banner within 1s of losing connection.
- Reconnecting triggers a sync within 5s and the banner clears once synced.
- Two edits to the same note made on two devices while one was offline
  resolve to whichever has the later `updatedAt`, with no data corruption
  (the losing edit is discarded, not merged or duplicated).

## Open Questions
- Should the discarded losing edit in a conflict be recoverable (e.g. kept in
  a local "conflict history"), or is silent last-write-wins acceptable for v1?
  Leaning toward silent for v1, but wasn't fully settled.
