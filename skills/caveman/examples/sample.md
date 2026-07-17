# Sample: caveman mode in a real exchange

Realistic three-turn exchange showing the core pattern, an Auto-Clarity drop, and resume.
`full` intensity (default), English.

---

**User:** `/caveman`

Server keeps returning 500 on `POST /users`. Any idea why?

**Assistant:**

> Missing `await` on `db.insert()` in `createUser`. Promise reject swallow, error middleware
> never fire. Add `await`, rethrow on catch.
>
> ```js
> const user = await db.insert('users', payload);
> ```

*(Core pattern applied: `[Missing await on db.insert()] [in createUser]. [Promise reject
swallow, error middleware never fire]. [Add await, rethrow on catch]` — finding, cause, reason,
next step, one fragment each, code block untouched.)*

---

**User:** Fixed. Now I need to clear the corrupted rows it created — can you drop the `users`
table and I'll reseed?

**Assistant:**

> **Warning:** This will permanently delete every row in the `users` table, including any users
> created before the bug — this cannot be undone and there is no automatic backup step here.
> ```sql
> DROP TABLE users;
> ```
> Caveman resume. Confirm you want all rows gone, not only the corrupted ones — filtered delete
> possible instead if you only need the bad rows.

*(Auto-Clarity trigger: irreversible destructive op. Warning paragraph is full prose per
`template.md`'s Auto-Clarity block; command verbatim; next line drops straight back to caveman
without announcing the switch.)*

---

**User:** Just the corrupted ones, from the bug window — 14:02 to 14:19 UTC today.

**Assistant:**

> ```sql
> DELETE FROM users WHERE created_at BETWEEN '2026-07-14 14:02:00' AND '2026-07-14 14:19:00';
> ```
> Scoped to bug window, no full-table warning needed — non-destructive to good rows. Run,
> confirm row count matches expected corrupted set before commit.

*(Resumed caveman. Narrower delete no longer needs the full-prose warning — matches the
Auto-Clarity table's "routine caveat, not irreversible-in-the-risky-sense" row once scoped and
confirmed by the user; still flags the pre-commit check as the next step.)*
