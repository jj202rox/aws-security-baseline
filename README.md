# aws-security-baseline

Terraform that turns a fresh AWS account into a monitored, locked-down baseline: tamper-evident audit
logging, account-wide guardrails, real-time security alerts and cost alarms, built to cost close to
nothing and checked by a security-scanning CI pipeline on every change.

## What it builds

| Module | Resources | Why |
|---|---|---|
| `audit-logging` | CloudTrail trail with log file validation; S3 log bucket (SSE-S3, versioning, public access blocked, ACLs disabled, TLS-only, 90-day lifecycle) | A record of every management API call that can't be quietly altered: validation digests prove integrity, and versioning keeps overwritten or deleted logs. |
| `account-guardrails` | Account-wide S3 Block Public Access; default EBS encryption; optional IAM Access Analyzer | Prevents the most common cloud data leaks by default, not by remembering. Access Analyzer (off by default, see constraints) flags anything shared outside the account. |
| `security-alerts` | SNS topic with email subscription; five EventBridge rules (six with Access Analyzer) | Emails within minutes when someone tampers with the trail, changes S3 public access, opens a security group to the internet, disables a guardrail or uses the root user, plus Access Analyzer findings when enabled. |
| `cost-guardrails` | Monthly AWS Budget with 20% / 80% actual and 100% forecast alerts | Measures usage **before** credits, so spending is visible even while credits hide it on the bill. |
| `bootstrap/` | Encrypted, versioned S3 bucket for Terraform state | Remote state with S3-native locking (`use_lockfile`, Terraform 1.10+), no DynamoDB table needed. |

## Design decisions

- **Least privilege for AWS services.** The log bucket lets CloudTrail write only when `aws:SourceArn` is this
  trail, and the SNS topic accepts messages only from this project's EventBridge rules. Both block the
  "confused deputy" problem, where another account's resource tricks a service into using your permissions.
- **EventBridge instead of CloudWatch Logs metric filters.** EventBridge receives the same CloudTrail
  management events at no charge; sending CloudTrail to CloudWatch Logs bills for ingestion.
- **Readable alerts.** Input transformers turn raw events into one line: what happened, who did it, from which
  IP, and when.
- **Every scanner exception is documented.** Checkov runs with zero failures. The 13 skipped checks each have
  an inline reason, such as a KMS customer key ($1/month each) where the default SSE-S3 encryption meets the
  need, or multi-Region and replication checks that the account's single-Region policy doesn't allow.
- **Secrets and identifiers stay out of git.** The alert email and backend settings live in
  `terraform.tfvars` and `backend.hcl`, which are ignored; `.example` files show the format.
- **Teardown is one command.** `force_destroy` on the buckets means `terraform destroy` removes everything,
  logs included.

## Constraints this was built under

The target account is an AWS "new experience" project on the free plan: one Region only (us-east-2),
AWS-managed IAM for people, and a strict no-charges budget. As a result:

- the trail is single-Region (multi-Region trails aren't allowed);
- GuardDuty, Security Hub, Inspector and Config are left out; they aren't free and the first three aren't
  offered on this plan; and
- there's no IAM password policy, because people sign in through AWS-managed identities, not IAM users; and
- IAM Access Analyzer is behind `enable_access_analyzer` (default `false`). The first deploy found that the plan's
  service control policy denies every Access Analyzer action, even listing analyzers, so the analyzer and its alert
  rule are created only where that flag is turned on.

On a standard account the same structure extends naturally: make the trail multi-Region, add a KMS key,
set `enable_access_analyzer = true`, and enable GuardDuty and Security Hub.

## Home-lab alert delivery (optional, pull-only)

Set `enable_homelab_queue = true` and every alert is also copied from SNS into an SQS queue (`modules/homelab-queue`). An n8n workflow in my home lab polls the queue once a minute, sends each alert to a local-LLM triage workflow with human approval in Discord, and deletes the message only after triage accepted it.

- **Nothing in the home lab is exposed to the internet.** The home lab calls out; AWS never calls in.
- **Least privilege.** The poller is an IAM user that can only receive and delete messages on this one queue, optionally only from the home public IP (`homelab_source_cidrs`). Its access key is created outside Terraform, so the secret never lands in state, and goes straight into n8n's encrypted credential store.
- **Durable.** Unprocessed messages stay in the queue for 4 days, so a home-lab outage loses nothing.
- **Free.** Polling once a minute is about 90K requests a month; SQS is always free up to 1M.
- **Tested.** A test security group rule open to `0.0.0.0/0` reached the home-lab triage about 40 seconds after the API call. The local model rated it suspicious / high / misconfiguration and it went to Discord for approval.

## Cost

| Item | Monthly cost |
|---|---|
| CloudTrail: first copy of management events | $0 |
| S3: a few MB of logs plus about 10,000 log-delivery PUT requests | about $0.05 |
| EventBridge rules on AWS service events | $0 |
| SNS: email notifications, first 1,000 per month | $0 |
| AWS Budgets, Block Public Access, default EBS encryption (and Access Analyzer external access, if enabled) | $0 |
| **Total** | **under $0.10** |

## CI pipeline

`.github/workflows/terraform-ci.yml` runs on every push and pull request:

1. `terraform fmt -check`
2. `terraform validate` for the main stack and the bootstrap
3. **tflint** with the AWS ruleset
4. **Checkov** security scan; any new finding fails the build

The pipeline has a read-only token and no AWS credentials: it can't change infrastructure. Third-party actions
are pinned to full commit SHAs, which protects against tag hijacking in the supply chain.

## Usage

```bash
# 1. One-time: create the state bucket (local state for this small stack)
cd bootstrap
terraform init
terraform apply -var aws_profile=lab
cd ..

# 2. Configure (both files are git-ignored)
cp backend.hcl.example backend.hcl            # set the bucket name printed by step 1
cp terraform.tfvars.example terraform.tfvars  # set alert_email

# 3. Deploy the baseline
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
# Confirm the SNS subscription email AWS sends, or alerts won't arrive.

# Teardown
terraform destroy
cd bootstrap && terraform destroy -var aws_profile=lab
```

## Testing the alerts

After deploying, trigger a harmless alert and check your inbox:

```bash
aws ec2 create-security-group --group-name alert-test --description "alert test" --profile lab
aws ec2 authorize-security-group-ingress --group-name alert-test --protocol tcp --port 22 --cidr 0.0.0.0/0 --profile lab
aws ec2 delete-security-group --group-name alert-test --profile lab
```
