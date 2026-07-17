# Example: Order-status support agent (Python)

Realistic small agentic tool-use loop: a support bot that answers order
questions by calling an internal `get_order_status` tool, with a cached
system prompt (reused across every support request) and proper error
surfacing back to the model.

## Task

"Build a Claude-backed handler that answers customer questions about their
order using our internal order lookup, and don't lose the user's original
question or crash the request if the lookup fails."

## Code

```python
import anthropic

MODEL = "claude-sonnet-5-20260115"  # pinned snapshot, this ships to prod

SYSTEM_PROMPT = [
    {
        "type": "text",
        "text": (
            "You are a support agent for Northwind Outfitters. Answer "
            "questions about order status using the get_order_status tool. "
            "Be concise. Never invent an order status — if the tool errors, "
            "apologize and tell the user to contact support@northwind.example."
        ),
        "cache_control": {"type": "ephemeral"},  # reused on every request — worth caching
    }
]

TOOLS = [
    {
        "name": "get_order_status",
        "description": "Look up the current status and ETA for a customer order by order ID.",
        "input_schema": {
            "type": "object",
            "properties": {
                "order_id": {"type": "string", "description": "e.g. 'NW-48213'"},
            },
            "required": ["order_id"],
        },
    }
]


def _get_order_status(order_id: str) -> str:
    # Stand-in for a real DB/API call.
    if order_id == "NW-48213":
        return "Shipped, arriving 2026-07-17 via UPS."
    raise LookupError(f"no order found for {order_id}")


def answer_support_question(user_message: str) -> str:
    client = anthropic.Anthropic()
    messages = [{"role": "user", "content": user_message}]

    while True:
        try:
            response = client.messages.create(
                model=MODEL,
                max_tokens=512,
                system=SYSTEM_PROMPT,
                tools=TOOLS,
                messages=messages,
            )
        except anthropic.RateLimitError:
            raise  # caller's queue retries with backoff
        except anthropic.APIError as e:
            raise RuntimeError(f"Claude API error {e.status_code}: {e.message}") from e

        if response.stop_reason != "tool_use":
            return "".join(b.text for b in response.content if b.type == "text")

        messages.append({"role": "assistant", "content": response.content})
        tool_results = []
        for block in response.content:
            if block.type != "tool_use":
                continue
            try:
                result = _get_order_status(**block.input)
                tool_results.append(
                    {"type": "tool_result", "tool_use_id": block.id, "content": result}
                )
            except LookupError as e:
                tool_results.append(
                    {
                        "type": "tool_result",
                        "tool_use_id": block.id,
                        "content": str(e),
                        "is_error": True,
                    }
                )
        messages.append({"role": "user", "content": tool_results})


if __name__ == "__main__":
    print(answer_support_question("Where's my order NW-48213?"))
```

## Expected behavior

1. First `messages.create` call: `stop_reason` is `tool_use`, Claude requests `get_order_status(order_id="NW-48213")`.
2. `_get_order_status` returns the shipped status; it's sent back as a `tool_result`.
3. Second `messages.create` call: `stop_reason` is `end_turn`, Claude answers something like *"Your order NW-48213 has shipped and is arriving 2026-07-17 via UPS."*
4. On the second call, `usage.cache_read_input_tokens` should be non-zero — the system prompt was cached from a prior request instead of recharged in full. (Only visible once a second request with the same prefix has actually run — the very first call in a cold cache will show `cache_creation_input_tokens` instead.)
5. If the order ID isn't found, `_get_order_status` raises, the loop sends `is_error: true` back instead of crashing, and Claude apologizes and points to support — it never fabricates a status.
