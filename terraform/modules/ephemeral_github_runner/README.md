# Deploy ephemeral GitHub runners

Repeat per environment, starting with `test`. Before deploying, merge the HTTPS checkout migration in `delta-marklogic-deploy` and configure its `RUNNER_APP_PRIVATE_KEY` secret. The new runners do not allow outbound SSH, and applying `infrastructure` removes the shared runner subnet's SSH firewall exception.

1. On the existing GitHub App (`5783568`), approve **Repository Administration: Read and write** and **Actions: Read-only** for `communitiesuk/delta-marklogic-deploy`.
2. In the **AWS Management Console**, switch to **Europe (Ireland) (`eu-west-1`)** and the account for your environment: `486283582667` for test and staging, or `468442790030` for production. Open **Systems Manager → Parameter Store → Create parameter**. Create each parameter separately with **Tier: Standard**, **Type: SecureString**, and **KMS key: `alias/aws/ssm`**. Replace `<env>` with `test`, `staging`, or `production`:
   - `/delta-<env>-ephemeral/app-key-base64`: start with the original `.pem` downloaded from GitHub App `5783568`. On macOS, validate the file and copy its single-line base64 encoding without displaying it:

     ```bash
     openssl rsa -in "/path/to/github-app.pem" -check -noout &&
       openssl base64 -A -in "/path/to/github-app.pem" | pbcopy
     ```

     Replace the path with your downloaded file. If OpenSSL reports `RSA key ok`, paste the clipboard directly into the parameter's **Value** field. Encode the **entire file once**, including the `BEGIN` and `END` lines. Do not paste the raw PEM, add quotes, or encode the existing parameter value. The GitHub Actions secret `RUNNER_APP_PRIVATE_KEY` is different: it takes the **raw PEM**, not base64.
   - `/delta-<env>-ephemeral/webhook-secret`: a new random secret for this environment's webhook. On macOS, run `openssl rand -hex 32 | tr -d '\n' | pbcopy` to copy a fresh secret to your clipboard without printing it. Run it separately for each environment and use the value as-is.
   - Enter the secrets in the console, not in this README or Terraform. Keep the webhook secret available for step 4.
3. Run **Deploy Delta Common Infrastructure** with the chosen **environment** and **stack: `ephemeral-runner`**. The workflow downloads and verifies the Lambda packages. After apply, get the webhook URL and sync Lambda name from the job summary. Confirm the Lambda has synced the runner binary before dispatching jobs.
4. In `delta-marklogic-deploy` → **Settings → Webhooks**, add a repository webhook for the fleet. Use the URL from step 3, `application/json`, SSL verification, and the same secret from step 2. Under **Which events would you like to trigger this webhook?**, choose **Let me select individual events** and select **Workflow jobs** only (not **Workflow runs**). Uncheck **Pushes** if selected. Leave the app's own webhook unchanged.
5. In `delta-marklogic-deploy`, switch self-hosted jobs to `runs-on: <env>-ephemeral` without `self-hosted`. Keep GitHub environment protections and OIDC roles unchanged; jobs already using staging for `staging1` should use `staging-ephemeral`. Check deploy, test, backup, restore, and import jobs. Use the [GitHub-hosted AMI workflow](../../../.github/workflows/build-marklogic-ami.yml) instead of switching the duplicate Packer job.
6. Confirm a job succeeds, its EC2 instance terminates, and its CloudWatch logs remain available. Then rerun the deployment with **stack: `infrastructure`** to remove that environment's permanent runner and patch window. This also removes the old runner log groups; preserve them first if needed. Remove any remaining offline legacy registration in GitHub.

## Deploy the test Playwright fleet

1. Add `communitiesuk/delta` to the existing runner GitHub App installation (`5783568`). Keep `communitiesuk/delta-marklogic-deploy` selected. The app needs **Repository Administration: Read and write** and **Actions: Read-only**.
2. In the test AWS account, create `/delta-test-playwright/webhook-secret` as a SecureString with a new secret. The fleet uses the existing `/delta-test-ephemeral/app-key-base64` parameter.
3. Run **Deploy Delta Common Infrastructure** for `test`, first with **stack: `infrastructure`** to create the runner subnet and apply the UK/IE restriction, then with **stack: `ephemeral-runner`**. Both steps must finish before the new Playwright workflow can run.
4. Add a **Workflow jobs** webhook to `communitiesuk/delta`. Use the Playwright webhook URL from the deployment summary and the secret from step 2. Keep SSL verification on and select `application/json`.
5. Run the **Playwright Tests** workflow in `delta` after its runner change lands. If you need to switch back to GitHub-hosted runners, remove the test website and auth geo restrictions first.

## Check the saved App key

If a job waits for a runner and the scale-up Lambda logs `ERR_OSSL_UNSUPPORTED` or `DECODER routines::unsupported` while signing the GitHub App JWT, check the value saved in Parameter Store. From an AWS CLI session authenticated to the environment's account, run the following with Node.js installed. Replace `staging` in the parameter name for test or production. This prints the parameter version on success, never the key.

```bash
aws ssm get-parameter \
  --region eu-west-1 \
  --name /delta-staging-ephemeral/app-key-base64 \
  --with-decryption \
  --output json |
node -e '
  const { Parameter: p } = JSON.parse(require("node:fs").readFileSync(0, "utf8"));
  const pem = Buffer.from(p.Value, "base64").toString().replace(/\\n/g, "\n");
  require("node:crypto").createSign("RSA-SHA256").update("probe").sign(pem);
  console.log(`RSA signing OK (SSM version ${p.Version})`);
'
```

If signing fails, replace the parameter value using step 2 and repeat the check. If the original PEM fails validation, generate a new private key in the GitHub App settings. Do not revoke the existing key until you confirm nothing else uses it. Once the saved value passes, retry the smoke test. Correcting the parameter does not require a Terraform apply or webhook change.

## Runner fails to start with exit code 28

Check EC2 **Actions → Monitor and troubleshoot → Get system log** for the first error before `runner-start-failed`. If `curl` timed out reaching `s3.us-east-2.amazonaws.com` to download the X-Ray daemon, apply the updated `ephemeral-runner` stack for that environment and start a fresh smoke run. The runner bootstrap skips that download, while Lambda tracing and runner CloudWatch logs stay enabled. No `infrastructure` apply or firewall change is needed.

## Updating the runner module

Dependabot updates the Terraform pin. The PR check automatically verifies all four Lambda packages against upstream's signed build provenance for that release commit. No checksum refresh is needed. Deployment uses the packages verified by its plan job.

When updating the module, verify the custom user-data template still skips only the EC2 X-Ray setup. A plan fails if the template can no longer find the upstream X-Ray block.

On `main`, **Refresh ephemeral runner images** starts at 02:00 UTC on the first of each month. It deploys the `ephemeral-runner` stack to test, staging, then production, subject to each environment's approval rules. Use the manual deploy for urgent updates.

## Runner access log bucket: Wiz exceptions

The following exception requests apply only to `runner_access_logs`, the private S3 server access log destination:

- **Customer-managed KMS key:** Keep SSE-S3 encryption. [AWS requires S3-managed keys on this log destination](https://docs.aws.amazon.com/AmazonS3/latest/userguide/enable-server-access-logging.html#grant-log-delivery-permissions-general).
- **Replication:** Keep one copy unless audit or recovery policy requires a replica. The bucket is versioned, and noncurrent versions expire after 14 days.
