#!/bin/sh
# json.sh — tiny stdin-JSON field extractor shared by the kit's PreToolUse hooks.
#
# Claude Code sends each hook a JSON payload on stdin, e.g.
#   {"tool_name":"Bash","tool_input":{"command":"php artisan migrate"}}
#   {"tool_name":"Read","tool_input":{"file_path":"/app/.env"}}
#
# Usage (source this file, then):
#   HOOK_JSON=$(cat)                       # read stdin ONCE into a variable
#   cmd=$(hook_field "$HOOK_JSON" tool_input.command)
#   path=$(hook_field "$HOOK_JSON" tool_input.file_path)
#
# Extraction engine, first available wins:
#   1. jq   — fast (~5ms), the common path on a dev machine
#   2. php  — guaranteed present on a Laravel machine (~60ms), zero extra install
# If neither exists the field comes back empty and the hook fails OPEN (allows
# the call) rather than hard-blocking every tool use — a broken extractor must
# never wedge the session. The guards are a safety net, not an access-control
# system; treat a missed block as a bug to fix, not a breach.

hook_field() {
  # $1 = the JSON string, $2 = dotted path (our own literal, never user input)
  _hf_json="$1"
  _hf_path="$2"

  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$_hf_json" | jq -r ".${_hf_path} // empty" 2>/dev/null
    return
  fi

  if command -v php >/dev/null 2>&1; then
    printf '%s' "$_hf_json" | php -r '
      $path = $argv[1];
      $d = json_decode(stream_get_contents(STDIN), true);
      foreach (explode(".", $path) as $k) {
        if (!is_array($d) || !array_key_exists($k, $d)) { exit; }
        $d = $d[$k];
      }
      if (is_string($d) || is_numeric($d)) { echo $d; }
    ' "$_hf_path" 2>/dev/null
    return
  fi

  # No extractor available — emit nothing (fail open).
  printf ''
}
