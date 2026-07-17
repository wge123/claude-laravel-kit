# Cloud Infrastructure Security Review — Acme Metrics API (prod launch)

**Date:** 2026-06-02
**Reviewer:** J. Alvarez
**Scope:** prod AWS account 481920xxxxxx (us-east-1), GitHub Actions CI for `acme/metrics-api`, Cloudflare zone `api.acmemetrics.com`
**Cloud Providers:** AWS, Cloudflare, GitHub Actions

## Summary

Core network and CI controls are solid — OIDC is already in place and the DB isn't publicly reachable. Two findings block launch: an IAM policy on the ingestion Lambda grants `s3:*` on all buckets, and the RDS instance has no automated backups configured. Everything else is Medium/Low and can ship with tracked follow-ups.

**Overall Risk Rating:** High

**Deployment Recommendation:** Block until Critical/High fixed

---

## 1. IAM & Access Control

- [x] No root account usage in production
- [x] MFA enabled for all privileged accounts
- [x] Service accounts use roles, not long-lived credentials
- [ ] IAM policies follow least privilege
- [ ] Regular access reviews conducted
- [x] Unused credentials rotated or removed

**Findings:**
- **[High] Ingestion Lambda role has `s3:*` on `Resource: "*"`** — `lambda-ingest-role` policy grants full S3 access account-wide instead of scoping to the `acme-metrics-raw` bucket it actually reads/writes. → **Remediation:** replace with `s3:GetObject`, `s3:PutObject` scoped to `arn:aws:s3:::acme-metrics-raw/*`.
- **[Medium] No documented access review cadence** — no evidence of a periodic IAM access review; 3 IAM users have console access unused in 90+ days. → **Remediation:** deactivate the 3 stale users, set a quarterly access-review calendar reminder.

## 2. Secrets Management

- [x] All secrets stored in a cloud secrets manager
- [ ] Automatic rotation enabled for database credentials
- [x] API keys rotated at least quarterly
- [x] No secrets in code, logs, or error messages
- [x] Audit logging enabled for secret access

**Findings:**
- **[Medium] DB credential rotation not enabled** — `prod/db-password` secret exists in Secrets Manager but has no rotation Lambda attached. → **Remediation:** attach the standard RDS rotation Lambda, `AutomaticallyAfterDays=30`.

## 3. Network Security

- [x] Database not publicly accessible
- [x] SSH/RDP ports restricted to VPN/bastion only
- [x] Security groups follow least privilege
- [x] Network ACLs configured
- [x] VPC flow logs enabled

**Findings:**
No findings.

## 4. Logging & Monitoring

- [x] CloudWatch/logging enabled for all services
- [x] Failed authentication attempts logged
- [ ] Admin actions audited
- [x] Log retention configured (90+ days for compliance)
- [ ] Alerts configured for suspicious activity
- [x] Logs centralized and tamper-proof

**Findings:**
- **[Low] No CloudWatch alarm on repeated auth failures** — logs capture the events but nothing alerts on a spike. → **Remediation:** add a metric filter + alarm on >10 failed auths/5min from a single IP.

## 5. CI/CD Pipeline Security

- [x] OIDC used instead of long-lived credentials
- [x] Secrets scanning in pipeline
- [x] Dependency vulnerability scanning
- [ ] Container image scanning (if applicable)
- [x] Branch protection rules enforced
- [x] Code review required before merge
- [ ] Signed commits enforced

**Findings:**
- **[Low] No image scanning on the ingestion worker's Docker image** — build pushes to ECR unscanned. → **Remediation:** enable ECR scan-on-push.
- **[Informational] Signed commits not enforced** — team preference, not currently a blocker for this launch.

## 6. Cloudflare & CDN Security

- [x] WAF enabled with OWASP rules
- [x] Rate limiting configured
- [x] Bot protection active
- [x] DDoS protection enabled
- [x] Security headers configured
- [x] SSL/TLS strict mode enabled

**Findings:**
No findings.

## 7. Backup & Disaster Recovery

- [ ] Automated daily backups configured
- [ ] Backup retention meets compliance requirements
- [ ] Point-in-time recovery enabled
- [ ] Backup testing performed quarterly
- [ ] Disaster recovery plan documented
- [ ] RPO and RTO defined and tested

**Findings:**
- **[Critical] RDS instance has no automated backups** — `backup_retention_period = 0` on `acme-metrics-db`; a single instance failure would lose all data with no recovery path. → **Remediation:** set `backup_retention_period = 30`, `backup_window = "03:00-04:00"`, enable `deletion_protection`, and re-run this review's §7 checklist after applying.

---

## Pre-Deployment Checklist

- [x] **IAM**: Root account not used, MFA enabled, least privilege policies — *partial, see §1 finding*
- [x] **Secrets**: All secrets in cloud secrets manager with rotation — *partial, see §2 finding*
- [x] **Network**: Security groups restricted, no public databases
- [x] **Logging**: CloudWatch/logging enabled with retention
- [ ] **Monitoring**: Alerts configured for anomalies — *see §4 finding*
- [x] **CI/CD**: OIDC auth, secrets scanning, dependency audits
- [x] **CDN/WAF**: Cloudflare WAF enabled with OWASP rules
- [x] **Encryption**: Data encrypted at rest and in transit
- [ ] **Backups**: Automated backups with tested recovery — *see §7 finding, blocks launch*
- [ ] **Compliance**: N/A — no GDPR/HIPAA/PCI scope for this service
- [x] **Documentation**: Infrastructure documented, runbooks created
- [x] **Incident Response**: Security incident plan in place

## Findings Summary Table

| # | Severity | Category | Title | Status |
|---|----------|----------|-------|--------|
| 1 | Critical | Backup & DR | RDS instance has no automated backups | Open |
| 2 | High | IAM & Access Control | Ingestion Lambda role has `s3:*` on `Resource: "*"` | Open |
| 3 | Medium | IAM & Access Control | No documented access review cadence | Open |
| 4 | Medium | Secrets Management | DB credential rotation not enabled | Open |
| 5 | Low | Logging & Monitoring | No CloudWatch alarm on repeated auth failures | Open |
| 6 | Low | CI/CD Pipeline Security | No image scanning on ingestion worker | Open |
| 7 | Informational | CI/CD Pipeline Security | Signed commits not enforced | Accepted Risk |

## Sign-off

**Reviewer:** J. Alvarez — 2026-06-02
**Approved by:** pending (blocked on findings #1 and #2)
