# Step 2. AWS without stored keys

GitHub creates the AWS infrastructure with Terraform. No AWS key is stored in GitHub. Dev and prod use the same code but have separate state, permissions and approvals.

```mermaid
flowchart LR
  PR[Pull request] -->|short-lived token| R1[Plan role, read only]
  M[Manual run on main] --> A{Approval}
  A -->|dev| R2[Apply role for dev]
  A -->|prod| R3[Apply role for prod]
  R1 & R2 & R3 --> S[(State in S3 with lock)]
  R2 --> D[EKS dev, 1 node]
  R3 --> P[EKS prod, 2 nodes]
```

## The tools

| Tool | What it does | Why it matters |
|---|---|---|
| GitHub OIDC | Gives each job a short-lived identity that AWS trusts | There is no permanent key to steal |
| Terraform state in S3 | Remembers what Terraform created | Everyone works from the same record |
| S3 native lock | Lets only one run change the state at a time | Two runs cannot damage the state, and no DynamoDB table is needed |
| Least-privilege IAM | Gives each role only the actions it needs | A mistake in dev cannot reach prod |
| Amazon EKS | Runs Kubernetes and manages its control plane | It is widely used by companies on AWS |
| Checkov | Scans the Terraform code | Unsafe settings are blocked before they exist |

## What the dev role can and cannot do

These results come from the IAM policy simulator of AWS.

| Action | Result |
|---|---|
| Write the dev state | Allowed |
| Write the prod state | Refused |
| Delete the dev cluster | Allowed |
| Delete the prod cluster | Refused |
| Attach the EKS node policy | Allowed |
| Attach AdministratorAccess | Refused |
| Change its own permissions | Refused |
| Create a network in another region | Refused |

## Set it up

Use Command Prompt from the project folder.

**1. Connect to the right AWS account**

```bat
aws configure set region eu-west-3 --profile devops
aws login --remote --profile devops
set AWS_PROFILE=devops
aws sts get-caller-identity
```

Open the link in a private browser window and sign in as an IAM user. This gives temporary access, so no key is saved on your computer. Check the account number before you continue. The answer must not end in `:root`.

**2. Check for an older GitHub connection**

```bat
aws iam list-open-id-connect-providers
```

An account can have only one provider for GitHub. If the list shows `token.actions.githubusercontent.com`, import it after `terraform init` in the next step.

```bat
terraform -chdir=infra/bootstrap import aws_iam_openid_connect_provider.github <the ARN from the list>
```

**3. Create the state bucket and the roles**

```bat
terraform -chdir=infra/bootstrap init
terraform -chdir=infra/bootstrap plan
terraform -chdir=infra/bootstrap apply
```

The plan should show 13 resources to add. If you imported the provider, it shows 12 to add and 1 to change. Keep the file `infra/bootstrap/terraform.tfstate`, because Git ignores it.

**4. Add the repository secrets in GitHub**

Open Settings, then Secrets and variables, then Actions.

| Secret | Value |
|---|---|
| `TF_STATE_BUCKET` | The `state_bucket` output |
| `AWS_PLAN_ROLE_ARN` | The `plan_role_arn` output |
| `ADMIN_CIDR` | Your address from https://checkip.amazonaws.com followed by `/32` |
| `ADMIN_PRINCIPAL_ARN` | The `Arn` shown by `aws sts get-caller-identity` |

**5. Create the environments `dev` and `prod`**

Open Settings, then Environments. In each one, add yourself as a required reviewer, leave **Prevent self-review** unticked, allow only the `main` branch, and add the secret `AWS_APPLY_ROLE_ARN` with the matching output.

**6. Turn on the plans**

In the same page as the secrets, add the repository variable `AWS_READY` with the value `true`.

## Create and delete the dev cluster

Billing starts when you apply.

1. Open Actions, then Terraform, then Run workflow.
2. Choose `dev` and `apply`.
3. Read the plan, then approve the environment.
4. Connect with `aws eks update-kubeconfig --region eu-west-3 --name devops-dev`.
5. Run the same workflow with `destroy` when you finish.

If your home address changes, update `ADMIN_CIDR` and apply again.

## Cost of the dev cluster

| Item | Price in Paris per hour, before VAT |
|---|---|
| EKS control plane | $0.10 |
| One `t3.large` node | $0.0944 |
| One public IPv4 address | $0.005 |

This is about $0.20 per hour, plus a small amount for the disk and the logs.

## Choices to explain in an interview

- **S3 locking replaces DynamoDB.** Terraform now deprecates DynamoDB locking, and S3 does the same job with nothing extra to manage.
- **There is no NAT gateway.** Nodes have public addresses but accept no traffic from the internet. A company would normally use private subnets.
- **The Kubernetes API accepts one address.** A rule in the code refuses to open it to the whole internet.
- **The cluster can never enter extended support.** That would raise the control plane price from $0.10 to $0.60 per hour.
- **AWS reviewed the permissions.** Its policy checker found that one deny rule was too broad to be reliable, so the rule now lists exact actions.
- **Checkov exceptions are written in the code.** Each one gives its reason, such as a cost that makes no sense for a demo.

## What to show in the README

- The diagram above
- The table of refused actions
- A screenshot of the approval before an apply
