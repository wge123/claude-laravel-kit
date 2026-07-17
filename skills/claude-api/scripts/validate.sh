#!/usr/bin/env bash
# validate.sh — deterministic sanity checks for Claude API integration code.
#
# Usage: scripts/validate.sh <file-or-dir> [file-or-dir ...]
#
# Scans Python/TypeScript files for common Claude API misuse: hardcoded API
# keys, missing max_tokens, deprecated model families, tool_result blocks
# missing tool_use_id, and bare exception handlers that would swallow API
# errors silently. Exits 1 if any ERROR-level finding exists; warnings alone
# exit 0.

set -uo pipefail

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 <file-or-dir> [file-or-dir ...]" >&2
    exit 2
fi

errors=0
warnings=0

check_file() {
    local f="$1"
    case "$f" in
        *.py|*.ts|*.tsx|*.js|*.mjs) ;;
        *) return 0 ;;
    esac

    # 1. Hardcoded API key (real keys start sk-ant-api followed by a version digit pair)
    if grep -nE "sk-ant-api[0-9]{2}-[A-Za-z0-9_-]{20,}" "$f" >/dev/null 2>&1; then
        echo "ERROR: $f: hardcoded Anthropic API key literal found — use ANTHROPIC_API_KEY env var"
        errors=$((errors + 1))
    fi

    # 2. api_key passed as a string literal instead of reading env
    if grep -nE 'Anthropic\(\s*api_key\s*=\s*"[^"]' "$f" >/dev/null 2>&1 || \
       grep -nE 'new Anthropic\(\s*\{\s*apiKey:\s*"[^"]' "$f" >/dev/null 2>&1; then
        echo "ERROR: $f: api key passed as a string literal — let the SDK read ANTHROPIC_API_KEY from env"
        errors=$((errors + 1))
    fi

    # 3. messages.create / messages.stream calls without max_tokens nearby.
    # Heuristic: for each call site line, check the next 15 lines for max_tokens.
    while IFS=: read -r lineno _rest; do
        window_end=$((lineno + 15))
        window=$(sed -n "${lineno},${window_end}p" "$f")
        if ! grep -q "max_tokens" <<<"$window"; then
            echo "ERROR: $f:$lineno: messages.create/stream call has no max_tokens in the surrounding lines (required param)"
            errors=$((errors + 1))
        fi
    done < <(grep -nE '\.messages\.(create|stream)\(' "$f" 2>/dev/null)

    # 4. Deprecated / retired model families
    if grep -nE '"claude-(1|2|instant)[^"]*"|'"'"'claude-(1|2|instant)[^'"'"']*'"'"'' "$f" >/dev/null 2>&1; then
        echo "WARN: $f: references a deprecated model family (claude-1/2/instant) — migrate to a current model (see SKILL.md Model Selection)"
        warnings=$((warnings + 1))
    fi

    # 5. tool_result blocks: flag ones missing tool_use_id on the same/next line
    if grep -n '"type"[[:space:]]*:[[:space:]]*"tool_result"\|type:[[:space:]]*"tool_result"' "$f" >/dev/null 2>&1; then
        while IFS=: read -r lineno _rest; do
            window_end=$((lineno + 3))
            window=$(sed -n "${lineno},${window_end}p" "$f")
            if ! grep -q "tool_use_id" <<<"$window"; then
                echo "ERROR: $f:$lineno: tool_result block missing tool_use_id"
                errors=$((errors + 1))
            fi
        done < <(grep -n '"type"[[:space:]]*:[[:space:]]*"tool_result"\|type:[[:space:]]*"tool_result"' "$f")
    fi

    # 6. Bare except that could swallow API errors silently (Python only)
    if grep -nE '^\s*except\s*:\s*$' "$f" >/dev/null 2>&1; then
        echo "WARN: $f: bare 'except:' present — Anthropic API errors (rate limits, auth) may be silently swallowed"
        warnings=$((warnings + 1))
    fi
}

for target in "$@"; do
    if [ -d "$target" ]; then
        while IFS= read -r -d '' f; do
            check_file "$f"
        done < <(find "$target" -type f \( -name '*.py' -o -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.mjs' \) -print0)
    elif [ -f "$target" ]; then
        check_file "$target"
    else
        echo "WARN: $target: not found, skipping"
        warnings=$((warnings + 1))
    fi
done

echo "---"
echo "validate.sh: $errors error(s), $warnings warning(s)"

if [ "$errors" -gt 0 ]; then
    exit 1
fi
exit 0
