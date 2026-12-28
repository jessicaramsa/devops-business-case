# devops-business-case

Infrastructure as Code project that deploy on AWS with Kubernetes (EKS) as the target orchestration layer.

The infrastructure is provisioned to be reusable, auditable, and modified according to the resources that will used the productive applications.

## Setup

### Requirements

- Docker & Docker compose
- [LocalStack](https://docs.localstack.cloud/aws/getting-started/installation/)
  - Verify all dependencies are installed with [lstk doctor](https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/doctor/)
- [Terraform >= 1.10](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/install-cli)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-getting-started.html)

> Provider versions pinned in `clara-iac/.terraform.lock.hcl`.

## Run

The project uses LocalStack to create the infrastructure in a local environment without a real AWS account.

> The command `make init` must run again after every `make up` to restart the state.
> The `Makefile` commands accept TARGET parameter to map according to which environment is used (localstack or aws).

```sh
# run docker
make up

# state bucket lives in LocalStack
make init

# validations on IaC files
make validate

# run plan to verify changes in the resources
make plan REGION=mx
make plan REGION=br

# policy validation
make policy-fix-fmt
make policy-lint
make policy REGION=mx
make policy REGION=br

# shut down docker
make down
```

> Evidence with the [recording](docs/imgs/verification.mp4) for the verification commands.

## Apply

> This step requires a real AWS account or LocalStack Ultimate plan.

### Credentials setup

**LocalStack Ultimate**

1. Setup
   1. Create LocalStack account and start Ultimate plan.
   2. Copy token from Auth Tokens page.
   3. Create `.env` file with credentials.
    ```sh
      cp .env.example .env
    ```
   4. Edit `.env` file.
    ```sh
      LOCALSTACK_IMAGE=localstack/localstack-pro:2026.12.2
      LOCALSTACK_AUTH_TOKEN=<token>
    ```
   5. Restart LocalStack.
    ```sh
      make down
      make up
    ```
2. Run the plan and apply for each region.
  ```sh
    export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
    make init
    make policy REGION=mx
    make apply REGION=mx
  ```
3. Infrastructure validations
  ```sh
    export KUBECONFIG="$PWD/.kubeconfig-localstack"
    lstk aws eks update-kubeconfig --name payments-service-mx --region us-east-1
    kubectl get nodes
    kubectl get serviceaccount payments-service -n payments-service -o yaml
    rm "$KUBECONFIG"
  ```
4. Clean up
  ```sh
    make destroy REGION=mx
    make destroy REGION=br
    make down
  ```

**Real AWS account**

1. Configure AWS profile.
  ```sh
    aws configure sso --profile clara
    export AWS_PROFILE=clara
    aws sts get-caller-identity
  ```
2. Create state bucket (once).
  ```sh
    export STATE_BUCKET=clara-iac
    aws s3api create-bucket --bucket "$STATE_BUCKET" --region us-east-1
    aws s3api put-bucket-versioning --bucket "$STATE_BUCKET" \
      --versioning-configuration Status=Enabled
    aws s3api put-public-access-block --bucket "$STATE_BUCKET" --public-access-block-configuration \
      BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
  ```
3. Create resources.
   1. All the commands run once per region.
    ```sh
      make init TARGET=aws
      make policy REGION=mx TARGET=aws
      make apply REGION=mx TARGET=aws
    ```
   2. Verify the plan and which resources will be created, then run them again for the rest of the regions.
    ```sh
      make policy REGION=br TARGET=aws
      make apply REGION=br TARGET=aws
    ```
   3. Check cluster and permissions.
    ```sh
      export KUBECONFIG="$PWD/.kubeconfig-aws"
      aws eks update-kubeconfig --name payments-service-mx --region us-east-1
      kubectl get nodes

      BUCKET=clara-payments-service-mx
      s3_as_app() {
        kubectl run s3-check -n payments-service --rm -i --restart=Never \
          --image=amazon/aws-cli \
          --overrides='{"spec":{"serviceAccountName":"payments-service"}}' -- "$@"
      }

      # Must work
      s3_as_app s3api put-object --bucket "$BUCKET" --key check.txt
      s3_as_app s3 ls "s3://$BUCKET"

      # Must fail with AccessDenied
      s3_as_app s3 rm "s3://$BUCKET/check.txt"
      s3_as_app s3 ls
    ```
   4. Destroy resources.
    ```sh
      # verify there're not important objects stored in the bucket before proceeding
      empty_bucket() {
        aws s3api list-object-versions --bucket "$1" \
          --query '[Versions,DeleteMarkers][][].[Key,VersionId]' --output text |
        while read -r key version; do
          aws s3api delete-object --bucket "$1" --key "$key" --version-id "$version"
        done
      }

      empty_bucket clara-payments-service-mx
      make destroy REGION=mx TARGET=aws
      empty_bucket clara-payments-service-br
      make destroy REGION=br TARGET=aws
    ```

> Remember to destroy all resources for both regions `mx` and `br` if they were applied.

### Create resources

Run the following steps once the credentails are setup to create the infrastructure.

```sh
# plan for a specific region
make plan REGION=mx
make plan REGION=br

# plan for all regions
make plan-all-regions

make apply REGION=mx
make apply REGION=br

make destroy REGION=mx
make destroy REGION=br
```

> Evidence with the [recording](docs/imgs/infrastructure.mp4) to create the resources.

## Design decisions

### IAM policy

#### Permissions

The permissions that were added:

- `s3:ListBucket`: the application should be able to retrieve information about the bucket.
- `s3:GetObject`: the application should be able to read objects inside the bucket.
- `s3:PutObject`: the application should be able to write objects inside the bucket.

The permissions that were left out:

- `s3:DeleteObject`: a compromise pod shouldn't remove objects. The versioning config keeps previous copies of the same objects, allowing to recover older versions of those objects, in case a pod is compromised and modify those objects.
- `s3:ListAllMyBuckets`: the requirement to know which bucket has access is allowed by `s3:ListBucket`, the same application shouldn't be allowed to read more buckets that it needs to.
- Bucket management: all the changes in the bucket management are made using IaC. If there's a change that needs to be made or fixed, it should be made using IaC avoiding problems with audit process where the live and code versions differ.
- `kms:*`: the bucket is using the default S3 encryption.

> The policy can be updated according to the requirements in the application module is changed or new resource types are included.

#### Policy validation

The policy is build using Terraform default modules and syntax. This allow us to avoid making mistakes by copy-pasting the JSON format policy, which can bypass errors in the JSON file if we run `terraform validate` command.

The project is currently using [OPA](https://www.openpolicyagent.org/docs/terraform) to verify the policy. The `Makefile` uses `docker-compose.yml` to serve te policy and run the rules in Conftest, also, it saves a plan to verify against the real resources.

```sh
# plans a region and rules the rules in clara-iac/policy/iam.rego
make policy REGION=mx
make policy REGION=br
```

> To grant new permissions, it's required to add them to the [policy](clara-iac/modules/application/iam.tf) and [`allowed_actions`](clara-iac/policy/iam.rego#L7-L8).

#### Policy tests

The policy has checks, which need docker to run:

```sh
make policy-lint

# run unit tests against the policy
make policy-test
```

### State

The state is stored in S3, with one file per region. With TARGET=aws, the state is locked during each operation, so two people using the same bucket can't modify it at the same time.

**Locking doesn't prevent conflicting changes**: someone could apply an older branch, or use a different state bucket. In a team, **only the pipeline should apply changes**, from main, and people should have read-only access.

The modifications should be applied one at a time to avoid collisions by modifying the same state file.

To avoid this problems we can implement different ways in how the state is store, which component is in charged to reconcile all the modifications maded to the infrastructure resources live and the desired changes.

The desired design for all the components behind the IaC changes should look like the following diagram. This diagram shows how you can stored all the configurations available for the teams in charge of the company products, giving them the freedom to modify on-demand different configurations, such as memory, capacity, instance types, new resources, etc.

A job can runned multiple times in a day to executed a reconciliation process and modify the resources and comparing the desired vs live state of the resources.

![State diagram](docs/imgs/diagram.png)

### Infrastructure

- **Managed node groups:** AWS handles joining, draining and upgrading nodes. Self-managed nodes give more control, but add maintenance this project doesn't need as a first iteration.
  - A second iteration could use self-managed node groups to scale on demand or managed multiple node groups according to product requirements and audit process recommendations.
- **IRSA:** the S3 permissions belong to the application's service account. If they were on the node role, every pod on that node could use the bucket.
  - Avoids possible problems with a compromise pod.

### Continuous Integration

The GitHub Action runs on every pull request and on `main` branch.

- Once for **mx** and **br**: `format`, `init`, `validate`, `plan`, and IAM policy checks.
- Runs commands directly against LocalStack.
- No secrets required.

It's necessary to mark as required the steps to passed **mx** and **br** to avoid changes that not passed all steps.

- Settings > Rulesets > New ruleset
- `main`
  - **Enforcement status:** Active
  - **Target branches:** Include default branch
  - **Block force pushes**
  - **Restrict deletions**
  - **Require status checks to pass:**
    - `terraform (mx)`
    - `terraform (br)`

## Evidence

The evidence of the full execution for the project requirements is stored in the [docs](docs/) folder.
