# hook-hunt — Reference

The hazard catalog and the hazard→guard mapping. Read this while running Step 2
(inventory) and Step 3 (map). Everything here is **read-only recon** — grep and
read, never execute.

## 1. Hazard catalog — what to grep for

### Class 1: Secrets at rest
```
# secret files present in the tree (exclude templates)
git ls-files | grep -iE '(^|/)\.env($|\.)|\.(pem|key|p12|pfx|jks|keystore)$|(^|/)(auth\.json|\.netrc|\.pgpass|credentials(\.json)?)$'
git ls-files | grep -iE '\.env\.(example|dist|sample|template)$'   # these are SAFE — note them as the allowlist
ls -a storage/ 2>/dev/null | grep -i oauth   # Laravel Passport keys
```
Also check whether `.env` is gitignored (it should be) and whether any secret is
tracked in git history — a tracked secret is a bigger problem than a hook can fix;
flag it separately.

### Class 2: Destructive DB commands
```
grep -rniE 'artisan (migrate|db:wipe|db:seed)' . --include=*.sh --include=Makefile --include=*.json --include=*.yml
grep -rniE '(DROP|TRUNCATE) (TABLE|DATABASE)' database/ app/
grep -rniE '::truncate\(\)|->truncate\(\)|->delete\(\)' database/seeders/
```
`migrate:status` is read-only — never a hazard.

### Class 3: Production / deploy paths
```
grep -rniE 'env[= ]production|APP_ENV=production|\.env\.production' .
ls vapor.yml Envoy.blade.php .forge* 2>/dev/null
grep -rniE 'vapor deploy|forge |envoyer|dep deploy|ssh [^ ]*@' . --include=*.sh --include=Makefile --include=*.yml
```
Record the exact deploy verbs — they become `EXTRA_PROD_PATTERNS`.

### Class 4: Irreversible / outbound actions
```
grep -rniE 'rm -rf|git push (--force|-f)|--force' . --include=*.sh --include=Makefile
grep -rniE '(Mail::|->send\(|Stripe|charge|Twilio|Slack::|Http::post)' app/ | head
```
These usually warrant a narrower per-repo guard or just an allowlist note, not a
blanket block.

### Class 5: Existing hook coverage
```
cat .claude/settings.json 2>/dev/null
cat .claude/settings.local.json 2>/dev/null
```
List matchers already wired so you never propose a duplicate. If a matcher is
already guarded, say "already covered" in the proposal, not a new hook.

## 2. Hazard → guard mapping

| Hazard found | Recommended guard | Source |
|---|---|---|
| `.env` / keys / `auth.json` readable | `block-secret-access.sh` | shipped (`hooks/`) |
| Passport / custom key filenames | `block-secret-access.sh` + add to `SECRET_FILES` | shipped, edited |
| `artisan migrate*`, `db:wipe` | `block-migrations.sh` | shipped |
| `--env=production`, deploy verbs | `block-production.sh` + fill `EXTRA_PROD_PATTERNS` | shipped, edited |
| `rm -rf`, force-push in scripts | new narrow Bash guard (propose script) | new |
| Outbound API/mail/charge in dev | allowlist note or narrow guard | judgment |
| Nothing found in a class | say so — do NOT propose a guard with no hazard | — |

## 3. Writing good recommendations

- **Rank by blast radius × likelihood.** A readable production `.env` outranks a
  theoretical `rm -rf` that only appears in a guarded CI script.
- **Cite evidence inline.** `secrets: storage/oauth-private.key (Passport key)` —
  the reader must be able to verify without re-running your recon.
- **Prefer editing a shipped hook over authoring a new one.** New scripts are new
  maintenance surface. Only propose new when the shipped three genuinely can't
  express the pattern.
- **Note the residual risk.** Hooks catch commands; they don't catch a secret
  already committed to git or a prod credential in a developer's shell env. Say
  what the hooks do NOT cover.

## 4. Common false-positive traps (don't over-propose)

- `.env.example` / `.env.testing` used by the test suite — safe to read.
- `migrate:status` — read-only.
- `env VAR=value command` — sets one var for a subprocess, not a dump.
- Seeders that truncate in a *testing* connection guarded by `DatabaseTransactions`.
- Deploy scripts that already require a manual confirmation prompt.
