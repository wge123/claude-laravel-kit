# Light Plan: Crew Assignment Drag-Drop Page

**Date:** 2026-07-14
**Branch:** feature/crew-assignment
**Scope:** single-session

## Objective

Add a page at `/crews/assign` where a dispatcher can drag an unassigned crew
onto a job task to assign it, replacing the current workflow of editing the
task record's crew field by hand.

## Acceptance Criteria

- [ ] Navigating to `/crews/assign` renders two columns: "Unassigned Crews"
      (left) and today's job tasks grouped by site (right)
- [ ] Dragging a crew card onto a task card assigns that crew to the task
      and moves the crew card out of the unassigned column
- [ ] The assignment persists on page refresh (reads from `odc_main.job_task`,
      not client-side state)
- [ ] Dragging a crew onto a task that already has a crew assigned shows a
      confirmation prompt before overwriting
- [ ] Assigning a crew that's already assigned elsewhere today shows a
      warning but allows the override

## Scope

### Files to create

- `app/Livewire/CrewAssignment.php` — Livewire component holding drag state
  and the assign action
- `resources/views/livewire/crew-assignment.blade.php` — two-column
  drag-drop layout
- `routes/web.php` — add `/crews/assign` route entry (modify, not new file;
  listed here for visibility)

### Files to modify

- `app/Models/Crew.php` — add `currentAssignment()` relationship if not
  already present
- `routes/web.php` — register the new route

### Out of scope

- Multi-day assignment planning (this page is today-only)
- Mobile/touch drag support — desktop dispatcher use only for this pass
- Notifying the crew of their new assignment (separate feature)

## Key Decisions

- Use Livewire's native `wire:model` + Alpine for drag state rather than
  pulling in a JS drag-drop library — the interaction is simple (single
  list-to-list drag) and the project already leans Livewire-first per
  CLAUDE.md conventions
- Assignment writes go through `Crew::assignTo()` (existing model method)
  rather than a raw query, so the multi-database join with
  `odc_main.job_task` stays in one place

## Risk Areas

- `odc_main.crew` and `odc_main.job_task` live in different databases
  (multi-database join) — confirm `Crew::currentAssignment()` uses the
  existing cross-connection pattern from `app/Models/Concerns/CrossDb.php`
  rather than a naive Eloquent relation, which will silently fail across
  connections
- Drag-drop libraries can be flaky with Livewire's DOM diffing on
  re-render — verify the crew card doesn't visually "snap back" before the
  server round-trip confirms the assignment

## Manual Test Hints

- Drag an unassigned crew onto an empty task → task shows the crew, crew
  disappears from the unassigned column, refresh keeps the assignment
- Drag a crew onto a task that already has one assigned → confirmation
  prompt appears; cancelling leaves the original assignment untouched
- Assign a crew that's already on another task today → warning shown, but
  the override still succeeds and the crew moves
- Refresh mid-drag (before drop) → no partial/corrupt assignment state
- Load the page with zero unassigned crews → left column shows an empty
  state, not a blank area or an error
