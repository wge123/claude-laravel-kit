<!--
template.md — fill-in skeleton for prompt-optimizer's output.

This is the literal shape to produce in chat (or in the saved file, if the
user asked to save). Four sections, always in this order, always these
headings. Delete this comment block before emitting — it is guidance, not
output.

How to use this file while drafting:
1. Copy the skeleton below.
2. Replace every <...> placeholder.
3. Replace every <!-- --> comment with real content, then delete the comment.
4. Run scripts/validate.sh against the result if you want a mechanical
   pre-flight check (section presence/order, code fence, table, banned
   model-name strings).
-->

## Diagnosis
<!--
One short paragraph. Two things only:
  (a) what the original prompt does well (if anything — "nothing" is a
      valid answer, say so plainly rather than padding with false praise)
  (b) the single LOAD-BEARING weakness — the one gap that would most
      damage the response, not a laundry list of every imperfection.
Reference the rubric slot by name (Intent / Context / Success criteria /
Constraints / Output shape) so the reader can see which one broke.
Do not restate the whole prompt back — assume the reader has it.
-->
<diagnosis paragraph>

## Recommended approach
<!--
Exactly one line. Two valid shapes:
  "Use this rewrite."
  "Consider <verbatim skill/command name from the injected skill list>
   instead — but here's the rewrite:"
Never invent a tool name here. If no matching skill exists, always use
the first shape. See reference.md's "Recommended approach decision table"
for the full set of cases (locked-artifact input, task-not-prompt asks,
one-shot vs conversational, etc.).
-->
<one line>

## Rewrite
<!--
The improved prompt, paste-ready, inside a fenced code block so the user
can copy it verbatim. Preserve the user's original intent — you are
sharpening, not replacing their goal. Mark every slot you had to infer
with `# assumed: <value> — override if wrong.` so the user can correct
in one edit instead of a question round-trip (only ask questions at all
if this is a live conversational thread — see SKILL.md step 5).
Prefer labeled slots ([INTENT] / [CONTEXT] / [REQUIREMENTS] /
[CONSTRAINTS] / [SUCCESS CRITERIA] / [OUTPUT]) when the original prompt
is complex enough to benefit from structure; a short prompt may only
need one or two of these tightened in place rather than the full
skeleton — don't force structure the input doesn't need.
-->
```
<the improved prompt>
```

## What changed and why
<!--
One row per MATERIAL change — skip cosmetic rewording that didn't fix a
failure mode. Slot column must be one of: Intent, Context, Success
criteria, Constraints, Output shape, or "—" for a cross-cutting change
(e.g. removing padding). Why column names the concrete failure the
change prevents, not a vague "clarity" gesture.
-->
| Change | Slot | Why |
| --- | --- | --- |
| <what you changed> | <rubric slot> | <the failure this prevents> |
