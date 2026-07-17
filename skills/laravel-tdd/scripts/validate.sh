#!/usr/bin/env bash
# Validate a Laravel test file produced by the laravel-tdd skill against the
# conventions in SKILL.md / template.md. Heuristic, not a substitute for
# actually running the test — this only checks shape.
#
# Usage: scripts/validate.sh <path-to-test-file.php>

set -uo pipefail

fail=0
warn=0

note_pass() { printf '  \xe2\x9c\x93 %s\n' "$1"; }
note_fail() { printf '  \xe2\x9c\x97 %s\n' "$1"; fail=1; }
note_warn() { printf '  ! %s\n' "$1"; warn=1; }

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <path-to-test-file.php>" >&2
    exit 2
fi

file="$1"

if [[ ! -f "$file" ]]; then
    echo "File not found: $file" >&2
    exit 2
fi

echo "Validating $file"

# 1. Naming convention: *Test.php
if [[ "$file" == *Test.php ]]; then
    note_pass "filename ends in Test.php"
else
    note_fail "filename must end in Test.php (got: $(basename "$file"))"
fi

# 2. Lives under tests/Unit, tests/Feature, or tests/Integration
if [[ "$file" == */tests/Unit/* || "$file" == */tests/Feature/* || "$file" == */tests/Integration/* ]]; then
    note_pass "located under tests/Unit, tests/Feature, or tests/Integration"
else
    note_fail "must live under tests/Unit/, tests/Feature/, or tests/Integration/ (per SKILL.md Test Layers)"
fi

# 3. PHP syntax check, if php is available
if command -v php >/dev/null 2>&1; then
    if php -l "$file" >/dev/null 2>&1; then
        note_pass "php -l syntax check"
    else
        note_fail "php -l reports a syntax error"
        php -l "$file" | sed 's/^/    /'
    fi
else
    note_warn "php not on PATH — skipped syntax check"
fi

# 4. At least one test definition (Pest test()/it(), or PHPUnit test_ method / #[Test])
if grep -qE '^\s*(test|it)\(' "$file"; then
    note_pass "found Pest test()/it() block(s)"
elif grep -qE '(public function test_|#\[Test\]|@test\b)' "$file"; then
    note_pass "found PHPUnit test method(s)"
else
    note_fail "no test definition found (expected Pest test()/it(), or PHPUnit test_*/#[Test])"
fi

# 5. At least one assertion
if grep -qE '(assert[A-Za-z]*\(|->assert[A-Za-z]*\()' "$file"; then
    note_pass "found at least one assertion"
else
    note_fail "no assertion call found — a test with no assertions can't fail meaningfully"
fi

# 6. DB trait present when the file touches the database
touches_db=0
grep -qE '(::factory\(\)|assertDatabaseHas|assertDatabaseMissing|assertDatabaseCount|DB::table)' "$file" && touches_db=1

if [[ "$touches_db" -eq 1 ]]; then
    if grep -qE '(RefreshDatabase|DatabaseTransactions|DatabaseMigrations)' "$file"; then
        note_pass "database touched and a DB trait is present"
    else
        note_fail "file uses factories/DB assertions but no RefreshDatabase/DatabaseTransactions/DatabaseMigrations trait (see reference.md § Database Trait Decision Table)"
    fi
else
    note_pass "no database interaction detected (DB trait not required)"
fi

# 7. Flakiness smells
if grep -qE '\bsleep\(' "$file"; then
    note_warn "sleep() found — likely a source of flaky/slow tests; fake time or the underlying async boundary instead"
fi
if grep -qE 'now\(\)' "$file" && ! grep -qE 'setTestNow' "$file"; then
    note_warn "now() used without Carbon::setTestNow() — time-dependent assertions may flake (see reference.md § Edge Cases)"
fi

echo
if [[ "$fail" -eq 1 ]]; then
    echo "FAIL: one or more required checks failed."
    exit 1
elif [[ "$warn" -eq 1 ]]; then
    echo "PASS with warnings."
    exit 0
else
    echo "PASS."
    exit 0
fi
