# Output template — prompt-builder

This is the exact skeleton every response must follow. Three sections, in this
order, nothing before, nothing after. Copy the structure, replace every
`<...>` slot, delete every comment line (comments start with `//`).

````
## Recommended approach
<One line.>
// Either "Use this prompt." or "Consider <tool> instead — but here's the
// prompt:". <tool> must be a skill/command/agent name that actually appeared
// in this session's injected skill list, or "a slash command" / "a
// sub-agent" / "a hook" generically if none exists yet (see reference.md
// § Routing decision table). Never invent a name.

## Prompt
```
<the paste-ready prompt — built from the scaffold below>
```

## Why this works
- <bullet 1>
- <bullet 2>
- <bullet 3>
// 3–5 bullets. Each one names a rubric slot (Intent / Context / Success
// criteria / Constraints / Output) or a specific failure mode it prevents.
// "This is clear" is not a bullet — "Constraints disable the failure mode
// the user named (style nitpicking)" is.
````

## The prompt scaffold (goes inside the ```` ```...``` ```` fence above)

Drop any bracket section that doesn't apply to this goal — don't leave empty
headers.

```
[ROLE — only if Step 2 in SKILL.md picked Role]
// A persona line, e.g. "You are a senior security auditor reviewing
// third-party dependencies." Only include when the persona changes what a
// good answer looks like, not as flavor text.

[INTENT]
<One imperative sentence: "Do X so that Y.">
// Maps to rubric slot: Intent. The "so that Y" clause is what stops the
// assistant from solving a plausible-but-wrong problem. If you can't write
// the "so that" clause, you don't have enough input yet — go back to
// Step 1 in SKILL.md, don't guess here.

[CONTEXT]
<Bullets: stack, files, prior decisions, audience>
// Maps to rubric slot: Context. Only non-obvious facts — things a generic
// assistant with no memory of this conversation would get wrong without
// them. Skip anything discoverable by reading the repo.

[REQUIREMENTS]
- <Must-have 1>
- <Must-have 2>
// What the output must contain or do. Concrete and checkable, not "be
// thorough."

[CONSTRAINTS]
- <Off-limits / scope cap / style>
// Maps to rubric slot: Constraints. Name the specific failure mode this
// blocks (over-reach, scope creep, wrong style) — that's what earns this
// section a bullet in "Why this works" later.

[SUCCESS CRITERIA]
- <Checkable 1>
- <Checkable 2>
// Maps to rubric slot: Success criteria. Each line must be answerable
// yes/no by re-reading the output — "every finding cites a line" not
// "high quality."

[OUTPUT]
<Format, length, structure — e.g. "Markdown table, three columns.">
// Maps to rubric slot: Output shape. Name the format so the user never has
// to reformat by hand. "Well-formatted" is not a format.
```

## When a slot has no content

Delete the bracket header entirely rather than leaving it empty or writing
"N/A" — an absent section is cleaner than a filled placeholder that says
nothing. The only sections that are ever mandatory are `[INTENT]` and
`[OUTPUT]`; a prompt without either of those isn't finished.
