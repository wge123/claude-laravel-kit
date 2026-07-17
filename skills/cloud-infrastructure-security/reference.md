# Cloud Infrastructure Security — Reference

Deeper material that doesn't belong in the SKILL.md workflow core. Read this when:
- the deployment target isn't AWS/Cloudflare/GitHub Actions (SKILL.md's examples skew AWS-centric) — see "Provider cross-reference" below
- you need to know which finding is Critical vs Medium — see "Severity rubric"
- the client mentions GDPR/HIPAA/SOC2/PCI-DSS — see "Compliance mapping"
- you're hunting for misconfigurations beyond the two SKILL.md calls out (S3, RDS) — see "Extended misconfiguration catalog"

## Severity rubric

Use this to assign `<Severity>` in template.md findings. Pick the highest tier that applies.

| Severity | Criteria | Examples |
|---|---|---|
| **Critical** | Immediately exploitable, no auth required, or already exposed to the internet | Public S3 bucket with sensitive data; RDS `publicly_accessible = true` with default creds; hardcoded prod API key in a public repo; root account with no MFA |
| **High** | Exploitable with minimal effort, or a single control failure away from Critical | Overly broad IAM policy (`s3:*` on `*`); CI pipeline using long-lived cloud credentials; security group open on 0-65535 to 0.0.0.0/0; secrets in env vars with no rotation |
| **Medium** | Requires chained conditions or insider access; degrades defense-in-depth | Missing MFA on a non-admin account; log retention under 90 days; no automated dependency scanning; missing WAF rate limiting |
| **Low** | Best-practice gap with low blast radius | No signed commits; backup testing not on a schedule; missing security headers beyond the core set |
| **Informational** | Worth recording, not a security gap | Runbook could be more detailed; naming convention drift |

Deployment Recommendation mapping (for template.md):
- Any open Critical → **Block**
- Any open High, no Critical → **Block until Critical/High fixed**
- Only Medium/Low open → **Proceed with tracked follow-ups**
- Nothing open → **Proceed**

## Provider cross-reference

SKILL.md's checklist items are provider-agnostic; the code samples are AWS/Cloudflare/GitHub Actions. Equivalent controls on other stacks:

| Control | AWS | GCP | Azure | Vercel / Railway |
|---|---|---|---|---|
| Secrets manager | AWS Secrets Manager | Secret Manager | Key Vault | Vercel/Railway encrypted env vars (no native rotation — rotate manually or via CI) |
| Least-privilege identity | IAM policies + roles | IAM bindings + service accounts | RBAC + Managed Identity | Team-scoped project tokens; no fine-grained resource IAM — compensate with org-level 2FA + limited team membership |
| Short-lived CI credentials | OIDC → `sts:AssumeRoleWithWebIdentity` | Workload Identity Federation | OIDC → federated credential | Deploy tokens scoped per-project; rotate manually, no OIDC support as of skill authoring |
| Network isolation | VPC + security groups | VPC + firewall rules | VNet + NSGs | N/A (serverless/edge — rely on WAF + rate limiting instead of network ACLs) |
| WAF/edge | AWS WAF + CloudFront | Cloud Armor | Azure Front Door WAF | Cloudflare in front (see SKILL.md §6), or platform's built-in edge protections |
| Backup/PITR | RDS automated backups + snapshots | Cloud SQL automated backups + PITR | Azure SQL automated backups + PITR | Delegate to the managed DB provider (Neon, PlanetScale, Supabase) fronting the app |
| Audit logging | CloudTrail | Cloud Audit Logs | Azure Activity Log | Platform's deployment/audit log (often thinner — compensate with app-level audit logging) |

When the deployment is on a platform not in this table, map each SKILL.md checklist item to the closest native equivalent before marking it N/A — don't skip a control just because the vendor name doesn't match the example.

## Extended misconfiguration catalog

SKILL.md covers S3 public buckets and RDS public access. Additional patterns worth checking, roughly ordered by how often they show up in real reviews:

- **IAM policy wildcards on `Resource`**: `"Resource": "*"` paired with a write/delete action (`s3:PutObject`, `iam:PassRole`) is a privilege-escalation path even if the action list looks narrow. Check `iam:PassRole` specifically — it lets a low-privilege identity hand its permissions to a role it can assume.
- **Cross-account trust with wildcard principal**: `"Principal": {"AWS": "*"}` on a role trust policy or KMS key policy grants access to any AWS account, not just your org.
- **Terraform state with secrets in plaintext**: local or unencrypted-remote `.tfstate` often contains DB passwords, TLS keys, generated secrets in plain JSON. Require remote state with encryption (S3 + SSE, or Terraform Cloud) and restrict read access.
- **GitHub Actions `pull_request_target` with checkout of PR head**: runs workflow with repo secrets against untrusted fork code — a classic secrets-exfiltration vector. Prefer `pull_request` (no secrets) or explicitly pin to a reviewed ref.
- **Unpinned third-party GitHub Actions**: `uses: some/action@main` (or a mutable tag) instead of a pinned SHA lets an upstream compromise inject code into your pipeline silently.
- **Container images pulled by mutable tag** (`:latest`) in production manifests — no guarantee of what's actually running; pin by digest.
- **Public container registries / ECR repos**: default-private is correct, but check org-level defaults haven't been flipped, and that CI doesn't push intermediate build images to a public registry by accident.
- **Kubernetes RBAC**: `cluster-admin` bound to a default service account, or overly broad `ClusterRole` used where a namespaced `Role` would do.
- **Missing KMS key rotation**: customer-managed keys (CMKs) default to no automatic rotation unless explicitly enabled; check `enable_key_rotation` on CMKs handling long-lived data.
- **Unencrypted EBS volumes/snapshots**, and snapshots shared publicly for "convenience" during debugging and never revoked.
- **CORS misconfiguration on storage buckets**: `AllowedOrigins: ["*"]` on a bucket serving authenticated content lets any origin read responses via credentialed fetches if paired with permissive bucket policy.
- **DNS / subdomain takeover**: a CNAME pointing at a deprovisioned cloud resource (old S3 bucket, decommissioned Heroku/Vercel app) that an attacker can re-claim and serve content from your domain.
- **VPC peering / transit gateway over-sharing**: peering connections that expose more subnets than the consuming account needs, especially across orgs.
- **npm/pip supply-chain**: typosquatted package names in `package.json`/`requirements.txt`, or `postinstall` scripts pulled in via transitive deps with network egress. `npm audit`/`pip-audit` catch known CVEs but not typosquats or novel malicious packages — a manual diff of new dependencies on major version bumps is the only real check.
- **Secrets echoed into CI logs**: a `run:` step that `echo`s or `env`s out a secret for "debugging" — GitHub Actions masks known secret values in logs, but only if the secret was referenced via `secrets.*`, not if it was fetched from an external API mid-job and printed.

## Compliance mapping

Not exhaustive legal guidance — a starting point for which checklist sections a compliance mention should sharpen your focus on.

| Framework | Sections to weight heavily | Typical extra asks beyond the base checklist |
|---|---|---|
| **GDPR** | §2 Secrets, §4 Logging, §7 Backup | Data residency (region pinning), right-to-erasure support in backups/logs, documented data processing agreements with sub-processors |
| **HIPAA** | §1 IAM, §3 Network, §4 Logging, §7 Backup | BAA with cloud provider, encryption at rest AND in transit non-negotiable, audit log retention 6+ years, access logging on PHI reads not just writes |
| **SOC 2** | §1 IAM, §4 Logging, §5 CI/CD | Documented change-management process, evidence of periodic access reviews (not just a checkbox — auditors want a dated log), formal incident response plan |
| **PCI-DSS** | §1 IAM, §3 Network, §2 Secrets | Network segmentation of cardholder data environment, quarterly vulnerability scans by an ASV, no cardholder data in logs ever |

## Verification command reference

Quick commands for spot-checking findings during a review (AWS-centric; see "Provider cross-reference" for other clouds).

```bash
# Is a bucket public?
aws s3api get-bucket-policy-status --bucket <name>
aws s3api get-public-access-block --bucket <name>

# Is an RDS instance publicly accessible?
aws rds describe-db-instances --db-instance-identifier <name> \
  --query 'DBInstances[0].PubliclyAccessible'

# Find IAM policies granting "*" on "*"
aws iam list-policies --scope Local --query \
  'Policies[?PolicyName!=`null`]' | \
  xargs -I{} aws iam get-policy-version ...   # then inspect Statement for Action:* + Resource:*

# Root account recent activity (should be none)
aws cloudtrail lookup-events --lookup-attributes \
  AttributeKey=Username,AttributeValue=root

# Security groups open to the world
aws ec2 describe-security-groups --filters \
  Name=ip-permission.cidr,Values=0.0.0.0/0
```

## Failure modes in the review process itself

- **Checking config, not runtime state**: Terraform/CloudFormation source can be perfectly locked-down while the live account has manual console changes (drift) that reopened something. Always verify against the live account (`aws` CLI / console), not just IaC source, when the stakes are Critical/High.
- **Scoping only the "new" resources**: a review triggered by one feature deploy often ignores pre-existing account-level misconfig (e.g., an old public bucket from 2 years ago) sitting in the same account. State the review's scope explicitly in template.md and flag if a full-account sweep wasn't performed.
- **Treating N/A as "pass"**: a control marked N/A (e.g., no CDN in scope) is not evidence of security — it's evidence of not-applicable. Don't let N/A rows inflate the "Proceed" recommendation; only genuinely-checked-and-passing rows count.
- **Stale findings**: a finding fixed since last review but still listed "Open" erodes trust in the report. Cross-check the Findings Summary Table status against actual current state before finalizing, not just against last review's notes.
