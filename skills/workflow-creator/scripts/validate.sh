#!/usr/bin/env bash
# Validate a dynamic-workflow script before launching it.
# Usage: validate.sh <workflow-script.js>
# Checks the deterministic failure modes that kill a run at launch or mid-flight.
set -uo pipefail

f="${1:-}"
[ -n "$f" ] && [ -f "$f" ] || { echo "usage: validate.sh <workflow-script.js>"; exit 2; }

fail=0
err() { echo "FAIL: $1"; fail=1; }
warn() { echo "warn: $1"; }

# 1. meta block: must be the leading export, a pure literal with name + description
head -5 "$f" | grep -q '^export const meta = {' || err "script must start with 'export const meta = {' (pure literal)"
grep -q "^\s*name:\s*'" "$f" || grep -q '^\s*name:\s*"' "$f" || err "meta.name missing"
grep -q "^\s*description:\s*'" "$f" || grep -q '^\s*description:\s*"' "$f" || err "meta.description missing"
awk '/^export const meta = \{/,/^\}/' "$f" | grep -qE '\.\.\.|\$\{|[A-Za-z_]+\(' \
  && err "meta block looks computed (spread/interpolation/call) — must be a pure literal"

# 2. Banned calls (throw at runtime; break resume)
grep -nE 'Date\.now\(\)' "$f" && err "Date.now() is banned in workflow scripts"
grep -nE 'Math\.random\(\)' "$f" && err "Math.random() is banned in workflow scripts"
grep -nE 'new Date\(\)' "$f" && err "argless new Date() is banned in workflow scripts"

# 3. TypeScript syntax (fails to parse)
grep -nE '^\s*(interface |type [A-Za-z]+ =)' "$f" && err "TypeScript syntax found — scripts are plain JS"

# 4. Node/filesystem access (scripts coordinate agents; agents do I/O)
grep -nE "require\(|from 'fs'|from \"fs\"|process\.env" "$f" && err "no Node/filesystem APIs in workflow scripts"

# 5. Must actually orchestrate something
grep -qE '\bagent\(' "$f" || err "no agent() calls found"

# 6. Bare-args footgun: using args without a hardcoded fallback
if grep -qE '\bargs\.(map|filter|forEach|length)' "$f" && ! grep -qE 'Array\.isArray\(args\)' "$f"; then
  err "args used directly without Array.isArray(args) guard + hardcoded default (args can arrive undefined)"
fi

# 7. Phase title cross-check (warning only): every opts.phase / phase() title should be in meta.phases
meta_titles=$(awk '/^export const meta = \{/,/^\}/' "$f" | grep -oE "title: '[^']+'" | sed "s/title: '//;s/'$//")
used_titles=$(grep -oE "phase: '[^']+'" "$f" | sed "s/phase: '//;s/'$//" | sort -u)
for t in $used_titles; do
  echo "$meta_titles" | grep -qx "$t" || warn "opts.phase '$t' has no matching meta.phases title (gets its own group)"
done

# 8. Syntax check when node is available. The runtime wraps the body in an async context
# (top-level await AND top-level return are legal there) — replicate that before checking.
if command -v node >/dev/null 2>&1; then
  tmp=$(mktemp -t wfcheck).mjs
  {
    echo 'async function __wf(agent, parallel, pipeline, phase, log, args, budget, workflow) {'
    sed 's/^export const meta/const meta/' "$f"
    echo '}'
  } > "$tmp"
  if ! node --check "$tmp" 2>/tmp/wf-syntax-err; then
    err "syntax error: $(head -2 /tmp/wf-syntax-err | tr '\n' ' ')"
  fi
  rm -f "$tmp"
fi

[ $fail -eq 0 ] && echo "OK: $f passes workflow-script validation"
exit $fail
