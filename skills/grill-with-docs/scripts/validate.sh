#!/usr/bin/env bash
# grill-with-docs: validate the docs/adr/ and docs/glossary.md output of a
# grill-with-docs session against the structural rules in reference.md.
#
# Usage:
#   scripts/validate.sh <path-to-docs-dir>   # default: ./docs
#
# Checks (fail the run, exit 1):
#   - docs/adr/ contains at least one *.md file
#   - each ADR filename matches NNNN-kebab-title.md (4-digit, zero-padded)
#   - ADR numbers are unique (no two files share NNNN)
#   - each ADR has a "# ADR NNNN: <title>" heading whose number matches its
#     filename, and a Status: line, and ## Context / ## Decision /
#     ## Consequences sections
#   - each ADR's Status: value is one of the allowed lifecycle states
#   - glossary.md entries (### headings) are non-empty and unique
#     (case-insensitive)
#
# Warnings (printed, don't fail the run):
#   - ADR numbers have a gap (fine per reference.md — gaps are never
#     backfilled — but worth a human glance)
#   - glossary.md entries are not in alphabetical order
#   - a "Superseded by ADR-NNNN" reference points at a number that doesn't
#     exist in the directory
#
# Not checked (needs a human): whether a decision was actually significant
# enough to warrant an ADR, whether Consequences honestly include downsides,
# whether a glossary redefinition dropped meaning it shouldn't have.

set -uo pipefail

DOCS_DIR="${1:-docs}"
ADR_DIR="$DOCS_DIR/adr"
GLOSSARY="$DOCS_DIR/glossary.md"

errors=0
warnings=0

fail() { echo "FAIL: $1"; errors=$((errors + 1)); }
warn() { echo "WARN: $1"; warnings=$((warnings + 1)); }
pass() { echo "PASS: $1"; }

if [ ! -d "$DOCS_DIR" ]; then
  echo "FAIL: docs dir not found: $DOCS_DIR" >&2
  exit 2
fi

# --- ADR directory and filenames --------------------------------------------

if [ ! -d "$ADR_DIR" ]; then
  fail "no $ADR_DIR directory"
else
  adr_files=()
  while IFS= read -r f; do
    adr_files+=("$f")
  done < <(find "$ADR_DIR" -maxdepth 1 -type f -name '*.md' | sort)

  if [ "${#adr_files[@]}" -eq 0 ]; then
    fail "$ADR_DIR has no .md files"
  else
    pass "${#adr_files[@]} ADR file(s) found"

    numbers=()
    supersede_checks=()  # "base|target" pairs, resolved after numbers[] is complete
    for f in "${adr_files[@]}"; do
      base=$(basename "$f")
      file_errors_before=$errors

      if [[ "$base" =~ ^([0-9]{4})-[a-z0-9]+(-[a-z0-9]+)*\.md$ ]]; then
        num="${BASH_REMATCH[1]}"
        numbers+=("$num")
      else
        fail "filename doesn't match NNNN-kebab-title.md: $base"
        continue
      fi

      # Heading number must match filename number.
      heading=$(grep -m1 -E '^# ADR [0-9]{4}:' "$f" || true)
      if [ -z "$heading" ]; then
        fail "$base: missing '# ADR NNNN: <title>' heading"
      else
        heading_num=$(echo "$heading" | grep -oE '[0-9]{4}' | head -1)
        if [ "$heading_num" != "$num" ]; then
          fail "$base: heading number $heading_num doesn't match filename number $num"
        fi
      fi

      # Required sections.
      for section in "## Context" "## Decision" "## Consequences"; do
        if ! grep -qF "$section" "$f"; then
          fail "$base: missing section: $section"
        fi
      done

      # Status line and allowed values.
      status_line=$(grep -m1 -E '^-?[[:space:]]*Status:' "$f" || true)
      if [ -z "$status_line" ]; then
        fail "$base: missing 'Status:' line"
      else
        status_val=$(echo "$status_line" | sed -E 's/^-?[[:space:]]*Status:[[:space:]]*//')
        if [[ "$status_val" =~ ^Proposed$ ]] || \
           [[ "$status_val" =~ ^Accepted$ ]] || \
           [[ "$status_val" =~ ^Deprecated$ ]] || \
           [[ "$status_val" =~ ^Superseded\ by\ ADR-[0-9]{4}$ ]]; then
          :
        else
          fail "$base: Status '$status_val' is not Proposed/Accepted/Deprecated/Superseded by ADR-NNNN"
        fi

        if [[ "$status_val" =~ Superseded\ by\ ADR-([0-9]{4}) ]]; then
          supersede_checks+=("$base|${BASH_REMATCH[1]}")
        fi
      fi

      if [ "$errors" -eq "$file_errors_before" ]; then
        pass "$base: heading, sections, and status all valid"
      fi
    done

    # Resolve supersede targets now that numbers[] is complete (a superseding
    # ADR normally has a *higher* number than the one it supersedes, so this
    # can't be checked mid-loop above).
    for pair in "${supersede_checks[@]-}"; do
      [ -z "$pair" ] && continue
      s_base="${pair%%|*}"
      s_target="${pair##*|}"
      if ! printf '%s\n' "${numbers[@]-}" | grep -qx "$s_target"; then
        warn "$s_base: supersedes ADR-$s_target, which doesn't exist in $ADR_DIR"
      fi
    done

    # Duplicate numbers.
    dupes=$(printf '%s\n' "${numbers[@]-}" | sort | uniq -d)
    if [ -n "$dupes" ]; then
      fail "duplicate ADR number(s): $(echo "$dupes" | tr '\n' ' ')"
    else
      pass "ADR numbers are unique"
    fi

    # Gaps (warning only — gaps are expected and never backfilled).
    if [ "${#numbers[@]}" -gt 0 ]; then
      sorted=($(printf '%s\n' "${numbers[@]}" | sort))
      last_idx=$((${#sorted[@]} - 1))
      first=$((10#${sorted[0]}))
      last=$((10#${sorted[$last_idx]}))
      expected=$(( last - first + 1 ))
      if [ "${#sorted[@]}" -lt "$expected" ]; then
        warn "ADR numbers have gap(s) between ${sorted[0]} and ${sorted[$last_idx]} (expected, not backfilled — just flagging)"
      fi
    fi
  fi
fi

# --- Glossary ----------------------------------------------------------------

if [ ! -f "$GLOSSARY" ]; then
  warn "no $GLOSSARY (fine if no new terms came up yet)"
else
  terms=()
  while IFS= read -r line; do
    terms+=("$line")
  done < <(grep -E '^### ' "$GLOSSARY" | sed -E 's/^### //')

  if [ "${#terms[@]}" -eq 0 ]; then
    warn "$GLOSSARY has no '### Term' entries"
  else
    pass "${#terms[@]} glossary entry(ies) found"

    lower_terms=()
    for t in "${terms[@]}"; do
      lower_terms+=("$(echo "$t" | tr '[:upper:]' '[:lower:]')")
    done
    dupes=$(printf '%s\n' "${lower_terms[@]}" | sort | uniq -d)
    if [ -n "$dupes" ]; then
      fail "duplicate glossary term(s) (case-insensitive): $(echo "$dupes" | tr '\n' ' ')"
    else
      pass "glossary terms are unique"
    fi

    sorted_terms=()
    while IFS= read -r t; do
      sorted_terms+=("$t")
    done < <(printf '%s\n' "${lower_terms[@]}" | sort)
    is_sorted=1
    for i in "${!lower_terms[@]}"; do
      if [ "${lower_terms[$i]}" != "${sorted_terms[$i]}" ]; then
        is_sorted=0
        break
      fi
    done
    if [ "$is_sorted" -eq 1 ]; then
      pass "glossary entries are in alphabetical order"
    else
      warn "glossary entries are not in alphabetical order"
    fi

    # Each entry must have a non-empty body before the next heading/EOF.
    empty_count=$(awk '
      /^### / { if (seen && !hasbody) print heading; heading=$0; seen=1; hasbody=0; next }
      seen && NF { hasbody=1 }
      END { if (seen && !hasbody) print heading }
    ' "$GLOSSARY" | wc -l | tr -d ' ')
    if [ "$empty_count" -gt 0 ]; then
      fail "$empty_count glossary entry(ies) have no definition body"
    else
      pass "all glossary entries have a definition body"
    fi
  fi
fi

# --- Summary ------------------------------------------------------------------

echo
echo "$errors error(s), $warnings warning(s)"

if [ "$errors" -gt 0 ]; then
  exit 1
fi
exit 0
