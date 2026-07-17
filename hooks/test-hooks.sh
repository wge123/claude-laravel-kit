#!/bin/sh
# test-hooks.sh — smoke-test the kit's PreToolUse guards.
# Runs each guard against crafted payloads and checks block (exit 2) vs allow
# (exit 0). Run after editing any guard: `sh hooks/test-hooks.sh`
set -u
cd "$(dirname "$0")"
pass=0; fail=0

# feed <script> <tool_name> <field> <value> -> prints exit code
feed() {
  script="$1"; tool="$2"; field="$3"; val="$4"
  # field is "command" or "file_path"
  esc=$(printf '%s' "$val" | sed 's/\\/\\\\/g; s/"/\\"/g')
  printf '{"tool_name":"%s","tool_input":{"%s":"%s"}}' "$tool" "$field" "$esc" \
    | sh "$script" >/dev/null 2>&1
  echo $?
}

expect() { # <label> <expected 0|2> <actual>
  if [ "$2" = "$3" ]; then pass=$((pass+1));
  else fail=$((fail+1)); printf 'FAIL: %s (expected %s, got %s)\n' "$1" "$2" "$3"; fi
}

S=./block-secret-access.sh
M=./block-migrations.sh
P=./block-production.sh

# --- secret access: should BLOCK (2) ---
expect "read .env"                 2 "$(feed $S Read file_path '/app/.env')"
expect "read .env.production"      2 "$(feed $S Read file_path '/app/.env.production')"
expect "read private key"          2 "$(feed $S Read file_path '/home/u/.ssh/id_rsa')"
expect "read storage/oauth-private.key" 2 "$(feed $S Read file_path 'storage/oauth-private.key')"
expect "read auth.json"            2 "$(feed $S Read file_path 'auth.json')"
expect "cat .env"                  2 "$(feed $S Bash command 'cat .env')"
expect "grep in .env"              2 "$(feed $S Bash command 'grep APP_KEY .env')"
expect "head .env.local"          2 "$(feed $S Bash command 'head -5 .env.local')"
expect "printenv"                  2 "$(feed $S Bash command 'printenv')"
expect "bare env dump"             2 "$(feed $S Bash command 'env')"
expect "redirect < .env"           2 "$(feed $S Bash command 'while read l; do :; done < .env')"

# --- secret access: should ALLOW (0) ---
expect "read .env.example"         0 "$(feed $S Read file_path '.env.example')"
expect "cp .env.example .env"      0 "$(feed $S Bash command 'cp .env.example .env')"
expect "read a normal file"        0 "$(feed $S Read file_path 'app/Models/User.php')"
expect "cat a php file"            0 "$(feed $S Bash command 'cat routes/web.php')"
expect "env VAR=x prefix cmd"      0 "$(feed $S Bash command 'env APP_ENV=testing php artisan test')"
expect "ls -la (lists .env)"       0 "$(feed $S Bash command 'ls -la')"

# --- migrations: should BLOCK ---
expect "artisan migrate"           2 "$(feed $M Bash command 'php artisan migrate')"
expect "migrate --force"           2 "$(feed $M Bash command 'php artisan migrate --force')"
expect "migrate:fresh"             2 "$(feed $M Bash command 'php artisan migrate:fresh --seed')"
expect "migrate:rollback"          2 "$(feed $M Bash command 'php artisan migrate:rollback')"
expect "db:wipe"                   2 "$(feed $M Bash command 'php artisan db:wipe')"
# --- migrations: should ALLOW ---
expect "migrate:status"            0 "$(feed $M Bash command 'php artisan migrate:status')"
expect "artisan test"              0 "$(feed $M Bash command 'php artisan test')"
expect "make (unrelated)"          0 "$(feed $M Bash command 'php artisan make:model Post -m')"

# --- production: should BLOCK ---
expect "--env=production"          2 "$(feed $P Bash command 'php artisan config:cache --env=production')"
expect "APP_ENV=production"        2 "$(feed $P Bash command 'APP_ENV=production php artisan tinker')"
expect ".env.production write"     2 "$(feed $P Bash command 'cp .env .env.production')"
# Forge-specific (pre-filled EXTRA_PROD_PATTERNS)
expect "forge deploy"              2 "$(feed $P Bash command 'forge deploy')"
expect "forge ssh"                 2 "$(feed $P Bash command 'forge ssh')"
expect "forge deploy hook curl"    2 "$(feed $P Bash command 'curl https://forge.laravel.com/servers/12/sites/34/deploy/http?token=abc')"
expect "ssh forge@ box"            2 "$(feed $P Bash command 'ssh forge@203.0.113.5')"
expect "forge database:delete"     2 "$(feed $P Bash command 'forge database:delete olddb')"
# --- production: should ALLOW ---
expect "local artisan"             0 "$(feed $P Bash command 'php artisan serve')"
expect "env=testing"               0 "$(feed $P Bash command 'php artisan test --env=testing')"
expect "forge site:list (read)"    0 "$(feed $P Bash command 'forge site:list')"
expect "forge server:list (read)"  0 "$(feed $P Bash command 'forge server:list')"

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = "0" ]
