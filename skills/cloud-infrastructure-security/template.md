<!--
TEMPLATE: Cloud Infrastructure Security Review
Fill every <placeholder>. Delete instructional comments (like this one) once filled.
Keep the section headers and their numbers exactly as-is — scripts/validate.sh checks for them by name.
-->

# Cloud Infrastructure Security Review — <Project / Deployment Name>

**Date:** <YYYY-MM-DD>
**Reviewer:** <name>
**Scope:** <environments/services actually reviewed, e.g. "prod AWS account 123456789, GitHub Actions CI for repo X, Cloudflare zone example.com">
**Cloud Providers:** <AWS / GCP / Azure / Cloudflare / Vercel / Railway / other — list all in scope>

<!-- Vague scope makes findings impossible to act on. Name accounts, repos, zones, not just "the cloud". -->

## Summary

<!-- 2-4 sentences: overall posture, the headline risk (if any), whether this blocks deployment. Write this LAST, after the sections below are filled. -->

**Overall Risk Rating:** <Critical | High | Medium | Low>
<!-- = the highest severity among open findings below. See reference.md "Severity rubric" for criteria. -->

**Deployment Recommendation:** <Block | Block until Critical/High findings fixed | Proceed with tracked follow-ups | Proceed>

---

## 1. IAM & Access Control

- [ ] No root account usage in production
- [ ] MFA enabled for all privileged accounts
- [ ] Service accounts use roles, not long-lived credentials
- [ ] IAM policies follow least privilege
- [ ] Regular access reviews conducted
- [ ] Unused credentials rotated or removed

**Findings:** <!-- one bullet per issue; write "No findings." if the section is clean -->
- **[<Severity>] <one-line title>** — <what's wrong and where (account/resource/repo)> → **Remediation:** <concrete fix — a command, config diff, or policy change>

## 2. Secrets Management

- [ ] All secrets stored in a cloud secrets manager (not env vars alone)
- [ ] Automatic rotation enabled for database credentials
- [ ] API keys rotated at least quarterly
- [ ] No secrets in code, logs, or error messages
- [ ] Audit logging enabled for secret access

**Findings:**
- **[<Severity>] <title>** — <detail> → **Remediation:** <fix>

## 3. Network Security

- [ ] Database not publicly accessible
- [ ] SSH/RDP ports restricted to VPN/bastion only
- [ ] Security groups follow least privilege
- [ ] Network ACLs configured
- [ ] VPC flow logs enabled

**Findings:**
- **[<Severity>] <title>** — <detail> → **Remediation:** <fix>

## 4. Logging & Monitoring

- [ ] CloudWatch/logging enabled for all services
- [ ] Failed authentication attempts logged
- [ ] Admin actions audited
- [ ] Log retention configured (90+ days for compliance)
- [ ] Alerts configured for suspicious activity
- [ ] Logs centralized and tamper-proof

**Findings:**
- **[<Severity>] <title>** — <detail> → **Remediation:** <fix>

## 5. CI/CD Pipeline Security

- [ ] OIDC used instead of long-lived credentials
- [ ] Secrets scanning in pipeline
- [ ] Dependency vulnerability scanning
- [ ] Container image scanning (if applicable)
- [ ] Branch protection rules enforced
- [ ] Code review required before merge
- [ ] Signed commits enforced

**Findings:**
- **[<Severity>] <title>** — <detail> → **Remediation:** <fix>

## 6. Cloudflare & CDN Security

<!-- If no CDN/edge layer is in scope, keep the header and write "N/A — no CDN/edge layer in scope." instead of checklist+findings. -->

- [ ] WAF enabled with OWASP rules
- [ ] Rate limiting configured
- [ ] Bot protection active
- [ ] DDoS protection enabled
- [ ] Security headers configured
- [ ] SSL/TLS strict mode enabled

**Findings:**
- **[<Severity>] <title>** — <detail> → **Remediation:** <fix>

## 7. Backup & Disaster Recovery

- [ ] Automated daily backups configured
- [ ] Backup retention meets compliance requirements
- [ ] Point-in-time recovery enabled
- [ ] Backup testing performed quarterly
- [ ] Disaster recovery plan documented
- [ ] RPO and RTO defined and tested

**Findings:**
- **[<Severity>] <title>** — <detail> → **Remediation:** <fix>

---

## Pre-Deployment Checklist

<!-- The final gate before ANY production cloud deployment. Every box must be checked (or explicitly N/A with a reason) before Deployment Recommendation can be "Proceed". -->

- [ ] **IAM**: Root account not used, MFA enabled, least privilege policies
- [ ] **Secrets**: All secrets in cloud secrets manager with rotation
- [ ] **Network**: Security groups restricted, no public databases
- [ ] **Logging**: CloudWatch/logging enabled with retention
- [ ] **Monitoring**: Alerts configured for anomalies
- [ ] **CI/CD**: OIDC auth, secrets scanning, dependency audits
- [ ] **CDN/WAF**: Cloudflare WAF enabled with OWASP rules (or N/A)
- [ ] **Encryption**: Data encrypted at rest and in transit
- [ ] **Backups**: Automated backups with tested recovery
- [ ] **Compliance**: GDPR/HIPAA/SOC2/PCI-DSS requirements met (if applicable, else N/A)
- [ ] **Documentation**: Infrastructure documented, runbooks created
- [ ] **Incident Response**: Security incident plan in place

## Findings Summary Table

<!-- One row per finding across ALL sections above, ordered by severity descending. Empty table ("no rows") means no findings — say so explicitly under the table. -->

| # | Severity | Category | Title | Status |
|---|----------|----------|-------|--------|
| 1 | <Critical/High/Medium/Low/Informational> | <section name> | <title> | <Open/Fixed/Accepted Risk/Deferred> |

## Sign-off

**Reviewer:** <name> — <date>
**Approved by:** <name> — <date, or "pending">
