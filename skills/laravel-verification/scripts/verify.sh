#!/usr/bin/env bash
# laravel-verification: fail-fast pipeline running Phases 1-7 from SKILL.md in order.
# Derived verbatim from the "Minimal flow" / "CI-style pipeline" examples in SKILL.md.
#
# Usage:
#   scripts/verify.sh            # run against the local PHP/Composer/Artisan
#   scripts/verify.sh --sail     # prefix php/artisan calls with ./vendor/bin/sail (Phase 1)
#   scripts/verify.sh --coverage # use XDEBUG_MODE=coverage php artisan test --coverage in Phase 3
#
# Any failing command aborts the run immediately (fail-fast).

set -euo pipefail

SAIL=false
COVERAGE=false

for arg in "$@"; do
  case "$arg" in
    --sail) SAIL=true ;;
    --coverage) COVERAGE=true ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [--sail] [--coverage]" >&2
      exit 1
      ;;
  esac
done

PHP_BIN="php"
ARTISAN_BIN="php artisan"
if [ "$SAIL" = true ]; then
  PHP_BIN="./vendor/bin/sail php"
  ARTISAN_BIN="./vendor/bin/sail artisan"
fi

phase() {
  echo
  echo "==> $1"
}

phase "Phase 1: Environment Checks"
$PHP_BIN -v
composer --version
$ARTISAN_BIN --version

phase "Phase 1.5: Composer and Autoload"
composer validate
composer dump-autoload -o

phase "Phase 2: Linting and Static Analysis"
vendor/bin/pint --test
vendor/bin/phpstan analyse
# If your project uses Psalm instead of PHPStan, swap the line above for:
#   vendor/bin/psalm

phase "Phase 3: Tests and Coverage"
if [ "$COVERAGE" = true ]; then
  XDEBUG_MODE=coverage $ARTISAN_BIN test --coverage
else
  $ARTISAN_BIN test
fi

phase "Phase 4: Security and Dependency Checks"
composer audit

phase "Phase 5: Database and Migrations"
$ARTISAN_BIN migrate --pretend
$ARTISAN_BIN migrate:status

phase "Phase 6: Build and Deployment Readiness"
$ARTISAN_BIN optimize:clear
$ARTISAN_BIN config:cache
$ARTISAN_BIN route:cache
$ARTISAN_BIN view:cache

phase "Phase 7: Queue and Scheduler Checks"
$ARTISAN_BIN schedule:list
$ARTISAN_BIN queue:failed
# If Horizon is used:
#   $ARTISAN_BIN horizon:status
# If queue:monitor is available:
#   $ARTISAN_BIN queue:monitor default --max=100
# The active queue-healthcheck dispatch (staging only) is not automated here —
# see SKILL.md Phase 7 for the manual tinker + queue:work --once steps.

echo
echo "All phases passed."
