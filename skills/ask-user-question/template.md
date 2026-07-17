# Template: a clarification round

This skill's output is conversational, not a file — this is the response structure a round of
clarification should follow: the tool call shape, then the plain-language fallback for when the
tool isn't available (sub-agent contexts, non-interactive runs), then how to close the loop once
answers are in. Copy the shape, fill the bracketed slots, delete the comments.

## 1. Decision-point note (internal — think this before asking)

<!-- Not shown to the user. Do this pass first so the questions you ask are the ones that would
     actually change the implementation, not busywork. -->

- Decision 1: [what's genuinely undetermined] — matters because [what breaks/gets redone if wrong]
- Decision 2: [...]
- (3-4 max per round — see reference.md's decision table if you have more)

## 2. The AskUserQuestion call

```
questions: [
  {
    question: "[Clear, specific question — one sentence, answerable from the options below]",
    header: "[2-4 word label, e.g. 'Auth Strategy' — shown as the tab title, not the question]",
    multiSelect: false,  <!-- true only if options are independent toggles, not mutually exclusive -->
    options: [
      { label: "[Option A]", description: "[tradeoff in ~1 sentence: what you get, what you give up]" },
      { label: "[Option B]", description: "[same] — this is my pick if you have a lean, say why here" },
      { label: "[Option C]", description: "[same]" }
      <!-- 2-4 options total. If you need a 5th, the question is probably two questions. -->
    ]
  }
  <!-- up to 4 questions per call. Order architecture/scope decisions before implementation
       details — a later question shouldn't depend on an answer this same round hasn't given yet. -->
]
```

<!-- Mark your actual recommendation by naming it plainly in that option's description
     ("Recommended — ...") when you have a real opinion. Don't recommend when you're genuinely
     neutral; a false recommendation defeats the point of asking. -->

## 3. Plain-language fallback (no tool available, or a single throwaway confirmation)

```
[Question text]
- [Option A] — [tradeoff]
- [Option B] (Recommended) — [why]
- [Option C] — [tradeoff]
```

## 4. Closing the loop (after answers land)

<!-- One or two sentences, not a recap of the whole Q&A. Name the decisions so they're anchored
     for the rest of the session, then move straight into the work. -->

Going with [decision 1 summary] and [decision 2 summary]. [First concrete next step].

<!-- If a round 2 is needed because round 1's answers opened new questions (Progressive
     Refinement, see reference.md), repeat from step 1 with the new decision points — don't
     silently expand round 1's scope. -->
