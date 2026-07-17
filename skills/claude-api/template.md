# Template: Claude API Client Module

This is a fill-in skeleton for the artifact this skill actually produces: a
project's Claude API integration module (client setup + call wrapper + tool
loop + error handling). Copy the block for the language you're in, delete the
other, and fill every `# FILL:` / `// FILL:` slot. Delete any section
(streaming, tools, thinking) the project doesn't need — don't ship unused
scaffolding.

---

## Python (`claude_client.py`)

```python
import os
import anthropic

# FILL: pick the model per the Model Selection table in SKILL.md.
# Pin a dated snapshot for anything shipping to production — aliases like
# "claude-sonnet-5" move underneath you.
MODEL = "claude-sonnet-5"  # FILL: e.g. "claude-sonnet-5-20260115" for prod

# FILL: write the system prompt. If it's long/reused across calls, wrap it
# for prompt caching (see reference.md#prompt-caching).
SYSTEM_PROMPT = "FILL: role, constraints, output format"

# FILL: delete this block if the module makes no tool calls.
TOOLS = [
    {
        "name": "FILL_tool_name",  # snake_case, verb_noun
        "description": "FILL: what it does and when Claude should call it",
        "input_schema": {
            "type": "object",
            "properties": {
                # FILL: one entry per parameter, with a description each
            },
            "required": [],  # FILL
        },
    },
]


def _execute_tool(name: str, tool_input: dict):
    """FILL: dispatch to the real implementation. Raise on failure —
    the caller below turns exceptions into an error tool_result so the
    model can see and react to the failure instead of the loop crashing."""
    raise NotImplementedError(f"no handler for tool {name}")


def run(user_message: str, *, max_tokens: int = 1024) -> str:
    """FILL: one call, or the full agentic tool loop — pick based on
    whether TOOLS is non-empty. Delete the branch you don't need."""
    client = anthropic.Anthropic()  # reads ANTHROPIC_API_KEY from env — never hardcode the key
    messages = [{"role": "user", "content": user_message}]

    while True:
        try:
            response = client.messages.create(
                model=MODEL,
                max_tokens=max_tokens,
                system=SYSTEM_PROMPT,
                tools=TOOLS or None,
                messages=messages,
            )
        except anthropic.RateLimitError:
            # FILL: backoff-and-retry policy (see reference.md#error-hierarchy)
            raise
        except anthropic.APIError as e:
            # FILL: log e.status_code / e.message, decide retry vs. surface
            raise

        if response.stop_reason != "tool_use":
            # FILL: concatenate text blocks; there may be more than one
            return "".join(b.text for b in response.content if b.type == "text")

        messages.append({"role": "assistant", "content": response.content})
        tool_results = []
        for block in response.content:
            if block.type != "tool_use":
                continue
            try:
                result = _execute_tool(block.name, block.input)
                tool_results.append(
                    {"type": "tool_result", "tool_use_id": block.id, "content": str(result)}
                )
            except Exception as e:  # noqa: BLE001 — surfaced to the model, not swallowed
                tool_results.append(
                    {"type": "tool_result", "tool_use_id": block.id, "content": str(e), "is_error": True}
                )
        messages.append({"role": "user", "content": tool_results})
```

---

## TypeScript (`claude-client.ts`)

```typescript
import Anthropic from "@anthropic-ai/sdk";

// FILL: pick the model per the Model Selection table in SKILL.md; pin a
// dated snapshot for production.
const MODEL = "claude-sonnet-5"; // FILL

// FILL: system prompt — wrap for prompt caching if long/reused.
const SYSTEM_PROMPT = "FILL: role, constraints, output format";

// FILL: delete this block if the module makes no tool calls.
const TOOLS: Anthropic.Tool[] = [
  {
    name: "FILL_tool_name",
    description: "FILL: what it does and when Claude should call it",
    input_schema: {
      type: "object",
      properties: {
        // FILL
      },
      required: [],
    },
  },
];

async function executeTool(name: string, input: unknown): Promise<string> {
  // FILL: dispatch to the real implementation. Throw on failure — the
  // caller below converts it into an is_error tool_result.
  throw new Error(`no handler for tool ${name}`);
}

export async function run(userMessage: string, maxTokens = 1024): Promise<string> {
  const client = new Anthropic(); // reads ANTHROPIC_API_KEY from env — never hardcode the key
  const messages: Anthropic.MessageParam[] = [{ role: "user", content: userMessage }];

  while (true) {
    let response: Anthropic.Message;
    try {
      response = await client.messages.create({
        model: MODEL,
        max_tokens: maxTokens,
        system: SYSTEM_PROMPT,
        tools: TOOLS.length ? TOOLS : undefined,
        messages,
      });
    } catch (e) {
      // FILL: branch on Anthropic.APIError subclass (see reference.md#error-hierarchy)
      throw e;
    }

    if (response.stop_reason !== "tool_use") {
      // FILL: concatenate text blocks; there may be more than one
      return response.content
        .filter((b): b is Anthropic.TextBlock => b.type === "text")
        .map((b) => b.text)
        .join("");
    }

    messages.push({ role: "assistant", content: response.content });
    const toolResults: Anthropic.ToolResultBlockParam[] = [];
    for (const block of response.content) {
      if (block.type !== "tool_use") continue;
      try {
        const result = await executeTool(block.name, block.input);
        toolResults.push({ type: "tool_result", tool_use_id: block.id, content: result });
      } catch (e) {
        toolResults.push({
          type: "tool_result",
          tool_use_id: block.id,
          content: String(e),
          is_error: true,
        });
      }
    }
    messages.push({ role: "user", content: toolResults });
  }
}
```

---

## Slots checklist (both languages)

- [ ] `MODEL` — dated snapshot if this is going to production
- [ ] `SYSTEM_PROMPT` — filled, and wrapped with `cache_control` if long/reused
- [ ] `TOOLS` — deleted entirely if unused, else every property has a description
- [ ] `_execute_tool` / `executeTool` — real dispatch, raises/throws on failure (don't swallow)
- [ ] Rate-limit / API-error branches — decide retry vs. surface, don't leave `raise`/`throw e` as the final answer in production code
- [ ] `max_tokens` — sized to the expected output, not left at a placeholder default
