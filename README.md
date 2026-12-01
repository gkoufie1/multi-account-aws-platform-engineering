# Multi-Account AWS Platform Engineering Environment

**A secure AWS foundation, built and deployed entirely from code, of the kind a platform team sets up before any application team writes a line of code.**

![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?logo=terraform) ![AWS](https://img.shields.io/badge/AWS-Organizations%20%7C%20SCPs%20%7C%20GuardDuty-FF9900?logo=amazonaws) ![CI](https://github.com/gkoufie1/multi-account-aws-platform-engineering/actions/workflows/platform.yml/badge.svg)

---

## In one minute

Most companies start on AWS with **one account for everything**. Testing, live customer systems and security logs all sit together. One mistake in a test can break production, anyone with access can reach everything, and auditors can't tell who did what.

I built the fix with **Terraform**:

- **Separate accounts for separate jobs**, organized with **AWS Organizations**.
- **Rules that can't be bypassed**, using **Service Control Policies (SCPs)**.
- **Security monitoring switched on from day one**: CloudTrail, GuardDuty, AWS Config and Security Hub.

Everything is code. I can build the whole environment in about **1 minute** and tear it down in about **1 minute**, and every run comes out the same.

**It is deployed, not just written.** The screenshots below are from my live AWS environment.

---

## What I built

```mermaid
flowchart TD
    M["Management account<br/>(billing + governance)"]
    M --> SEC["Security OU"]
    M --> SS["Shared Services OU"]
    M --> WL["Workloads OU"]
    M --> SB["Sandbox OU"]
    SEC --> SECA["Security account<br/>(pending AWS quota increase)"]
    SB --> SBA["Sandbox account ✅"]
    WL --> DEV["Dev / Prod accounts<br/>(planned)"]

    SCP1["🔒 Baseline guardrails SCP"] -.attached to.-> SEC & SS & WL & SB
    SCP2["🌎 Region restriction SCP"] -.attached to.-> WL & SB
```

| Building block | What it does in plain English |
|---|---|
| **AWS Organizations + 4 OUs** | Splits AWS into folders: **Security**, **Shared Services**, **Workloads** (dev/prod) and **Sandbox** (experiments). Each folder gets its own rules. |
| **Member accounts** | Real, separate AWS accounts created from code. The **Sandbox** account is live. |
| **Baseline guardrails (SCP)** | Every account in every folder **cannot** leave the organization, switch off the security tools, or use the all-powerful "root" login. |
| **Region restriction (SCP)** | Workload and Sandbox accounts can only use approved regions. This keeps data where it should be and stops surprise bills from forgotten resources in far-off regions. |
| **CloudTrail** | A security camera that records every action, in every region, into a locked-down storage bucket. |
| **GuardDuty** | Watches for threats such as stolen credentials or unusual activity. |
| **AWS Config** | Keeps a history of every resource and how it has changed, which auditors need. |
| **Security Hub** | One place to see all security findings. |
| **IAM roles** | A **Platform Engineer** role that can build and a **Read-Only Auditor** role that can only look, so people get least-privilege access. |
| **VPC networking** | A private network with public and private subnets across two data centers (availability zones). |
| **Budget alert** | A monthly spending limit with alerts. |
| **CI pipeline** | GitHub Actions checks the formatting and validates every change automatically. |

---

## Proof it's real: screenshots from the live environment

> Account IDs, organization IDs, usernames and emails are redacted on purpose.

### 1. The organization structure
![AWS Organization with Security, Shared Services, Workloads and Sandbox OUs](docs/screenshots/01-organization-structure.png)

**What you're seeing:** the four organizational units Terraform created under the organization root, with the management account at the bottom.

**Why it matters:** this is the core of a multi-account strategy. Splitting work into separate accounts means a mistake or a breach in one account **can't reach the others**. That's the setup enterprises and regulated industries expect.

---

### 2. The guardrail policies
![Service control policies list showing baseline guardrails and region restriction](docs/screenshots/02-service-control-policies.png)

**What you're seeing:** two custom Service Control Policies next to AWS's default `FullAWSAccess`.

**Why it matters:** SCPs are **preventive** controls. They don't just alert you after something bad happens; they **stop it from happening**, even for an account's own administrators. The custom policies only *subtract* permissions from `FullAWSAccess`, which is the safe way to layer them.

---

### 3. Inside the baseline guardrails policy
![Baseline guardrails SCP content showing DenyLeaveOrganization](docs/screenshots/03-baseline-guardrails-policy.png)

**What you're seeing:** the policy, written in Terraform and deployed to AWS. The first rule shown is `DenyLeaveOrganization`.

**Why it matters:** an attacker who takes over an account will often try to **pull it out of the organization** to escape central controls, or **switch off logging** to hide what they're doing. This policy blocks both. It also blocks the root user. It leaves one **break-glass** administrator role exempt, so a locked-out team can still fix things. That's the balance real security teams need.

---

### 4. Audit logging across every region
![CloudTrail multi-region trail](docs/screenshots/04-cloudtrail-trail.png)

**What you're seeing:** a CloudTrail trail with **Multi-region trail: Yes**, delivering to the central log bucket.

**Why it matters:** if something goes wrong, the first question is *"who did what, and when?"*. Because the trail covers every region, no activity slips through unrecorded, even in a region nobody is watching. (*Next step: turn this into an organization-wide trail stored in the Security account. See the roadmap below.*)

---

### 5. Tamper-resistant log storage
![S3 log bucket with versioning enabled](docs/screenshots/05-log-bucket-versioning.png)

**What you're seeing:** the log bucket with **versioning enabled**. It's also encrypted and blocks all public access.

**Why it matters:** audit logs are only useful if nobody can quietly delete or overwrite them. With versioning, every change keeps the previous copy. Public access is blocked at the bucket level, so the logs can't leak through a misconfiguration.

---

### 6. A new AWS account, created by code
![Sandbox member account created inside the Sandbox OU](docs/screenshots/06-sandbox-account-created.png)

**What you're seeing:** a brand-new **Sandbox** AWS account created by Terraform and placed straight into the Sandbox OU. It's **covered by the guardrail policies from its first second**.

**Why it matters:** this is **account vending**. New teams get a new account in minutes, with security rules already applied, instead of waiting days for a manual setup that might miss something.

---

## Engineering decisions and problems I solved

These are the parts I'd want to talk through in an interview.

| Situation | What I did |
|---|---|
| **The original code didn't pass `terraform validate`.** Several files packed multiple settings onto one line, which Terraform's language doesn't allow. | Fixed every file, then made `fmt` and `validate` run automatically in CI so it can't happen again. |
| **AWS Config would have failed when deployed.** It had no permission to write to its own storage bucket. | Spotted it in code review before deploying, and added a bucket policy that only Config, in *this* account, can use. This prevents the "confused deputy" problem, where another account tricks a service into acting for it. |
| **Security Hub's built-in checklists were the biggest ongoing cost**, because they run hundreds of AWS Config checks continuously. | Made them **off by default** with a one-line switch. Running cost fell from about **$5–15 a month to $1–4**. When I first turned them off, a check was still `PENDING` on AWS's side, so I found and cleared it by hand. |
| **Risk of deploying to the wrong AWS account.** | Locked Terraform to one approved account ID. It **refuses to run** anywhere else. The ID is kept in a git-ignored file, out of the public repo. |
| **SCPs fail silently if they aren't enabled** on the organization. | Added a **precondition check**: Terraform stops before making changes and prints the exact command to fix it. |
| **Teardown left storage buckets behind.** | Added a `force_destroy` setting so `terraform destroy` removes everything and nothing is left billing. It's off by default inside the modules, so nobody wipes logs by accident. |
| **AWS limited the new organization to 2 accounts** (the documented default is 10). | Found the real limit in Service Quotas, created the most valuable account first (Sandbox), and filed for an increase. The Security account is still in the plan and will be created on the next run with no code changes. |

---

## Cost

| Scenario | Cost |
|---|---|
| Build, explore, destroy the same day | about **$1–2** |
| Leave it running for a month | about **$1–4** (Security Hub standards off) |
| Organization, OUs, SCPs, IAM roles, VPC, member accounts | **free** |

---

## Skills demonstrated

- **Infrastructure as Code:** Terraform modules, input validation, preconditions, `for_each`, provider safety settings
- **AWS multi-account governance:** Organizations, OUs, account vending, Service Control Policies
- **Cloud security:** least privilege, preventive vs. detective controls, audit logging, threat detection, break-glass access
- **Cost management:** budgets, cost-aware defaults, clean teardown
- **DevOps:** GitHub Actions CI, plan-then-apply workflow, keeping secrets out of Git
- **Problem solving:** debugging real AWS behaviour (quotas, async service states) and documenting it

---

## Roadmap (what's next)

Being upfront about what isn't done yet:

- [x] Organization, OUs, guardrail SCPs, security services, IAM roles, VPC, budget, CI
- [x] Account vending (Sandbox account live)
- [ ] **Security account** (waiting on the AWS account-quota increase)
- [ ] **Prove the SCPs block real actions** from inside the Sandbox account, and capture the "explicit deny" errors as evidence
- [ ] **Organization-wide CloudTrail** and log archive in the Security account; delegated admin for GuardDuty, Security Hub and Config; Config aggregator
- [ ] Move the VPC to a Shared Services account and share subnets with AWS RAM
- [ ] **IAM Identity Center** single sign-on, with permission sets per account
- [ ] Tag policy and an account baseline applied automatically to every new account
- [ ] Architecture decision records, OIDC-based `terraform plan` and Checkov security scanning in CI

---

## Run it yourself

**Prerequisites:** an AWS account that is (or can become) an Organizations **management account**, Terraform 1.6 or later, and the AWS CLI.

```bash
# 1. One-time: create the organization and enable SCPs
aws organizations create-organization --feature-set ALL
aws organizations list-roots --query "Roots[0].Id" --output text
aws organizations enable-policy-type --root-id <root-id> --policy-type SERVICE_CONTROL_POLICY

# 2. Configure: lock to your account, optionally list member accounts to create
cd terraform/environments/dev
cp terraform.tfvars.example terraform.tfvars

# 3. Build
terraform init
terraform plan -out=tfplan
terraform apply tfplan

# 4. Tear down
terraform destroy
```

> **Heads-up:** member accounts are **closed** on destroy, and AWS keeps closed accounts for 90 days. During that time the organization itself can't be deleted. Create only the accounts you need.

---

## Repository structure

```text
.github/workflows/platform.yml        CI: format check + validate on every push
terraform/environments/dev/           The deployable environment (wires the modules together)
terraform/modules/
  organization/                       OUs + member accounts (account vending)
  service-control-policies/           Baseline guardrails + region restriction SCPs
  logging/                            CloudTrail + encrypted, versioned log bucket
  security-guardrails/                GuardDuty, Security Hub, AWS Config
  iam-roles/                          Platform Engineer + Read-Only Auditor roles
  networking/                         VPC, public/private subnets across 2 AZs
  budget/                             Monthly cost budget
  account-baseline/                   Placeholder for per-account baselines (roadmap)
docs/
  architecture.md                     Target architecture
  screenshots/                        Evidence from the live deployment
```
