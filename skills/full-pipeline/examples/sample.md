# Sample run — standard pipeline, TDD verdict `partial`

Invocation:

```
/full-pipeline "Add a ShiftSwapRequestService that validates two employees'
shifts don't overlap before approving a swap, and restyle the shift-swap
modal's Alpine toggle so it slides open instead of fading"
```

Output:

```
Full pipeline (standard): "Add a ShiftSwapRequestService that validates two
employees' shifts don't overlap before approving a swap, and restyle the
shift-swap modal's Alpine toggle so it slides open instead of fading"

── TDD assessment ─────────────────────────────────
  verdict: partial
  reason:  service + validation-rule signals matched (2, "yes" side); the
           Alpine toggle restyle is a "no"-side signal — the overlap-check
           slice is testable, the modal animation is not
  override: pass --tdd or --no-tdd to force

── Step 1/6: Blueprint ─────────────────────────────
Plan created: plans/2026-07-14-shift-swap-request.md (3 steps, 1 marked tdd: skip)

── Step 2/6: Blueprint Review ──────────────────────
No CRITICAL findings. 1 MEDIUM (missing index on shift_swap_requests.employee_id)
left informational.

── Step 3/6: Test Authoring ────────────────────────
2 Pest tests added on branch, committed as
"test: add reproducers for shift swap overlap validation". Both RED for the
right reason (ShiftSwapRequestService does not exist yet).
Files: tests/Feature/ShiftSwapRequestServiceTest.php

── Step 4/6: Autopilot ─────────────────────────────
3/3 steps executed. 2/2 required tests GREEN. 2 checkpoint commits made.
The tdd: skip step (modal toggle restyle) was implemented directly.

── Step 5/6: Post-Flight ───────────────────────────
Build passed. Coverage 82% (floor 80%, PASS). 1 reviewer finding (LOW),
informational only.

── Step 6/6: Review & Close ────────────────────────
Change log written: plans/2026-07-14-shift-swap-request-changelog.md

What changed:
  Step 1 — Overlap validation
  - app/Services/ShiftSwapRequestService.php — swap requests are now rejected
    when the two employees' shifts overlap in time; the rejection carries a
    human-readable reason
  - tests/Feature/ShiftSwapRequestServiceTest.php — reproducers for the
    overlapping and non-overlapping swap cases (both GREEN)
  Step 2 — Surface rejection in UI
  - app/Livewire/ShiftSwapModal.php — the modal now shows the service's
    rejection reason instead of failing silently
  Step 3 — Modal restyle (tdd: skip)
  - resources/views/livewire/shift-swap-modal.blade.php — the modal slides
    open instead of fading, per the Alpine transition change

Pipeline complete. 6/6 steps finished.
  Plan:        plans/2026-07-14-shift-swap-request.md
  Tests:       tests/Feature/ShiftSwapRequestServiceTest.php (2/2 GREEN)
  Post-flight: build passed, coverage 82% (PASS, floor 80%)
  Change log:  plans/2026-07-14-shift-swap-request-changelog.md
  Manual test plan: see post-flight output above — attempt an overlapping
    swap (should reject), a valid swap (should approve), and confirm the
    modal now slides open instead of fading
```
