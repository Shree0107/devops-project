# Step 1. A pipeline that blocks unsafe code

Every pull request runs five jobs at the same time. If one job fails, nothing is published. After a merge to `main`, the pipeline publishes the exact image it scanned, adds a list of its contents and signs it.

```mermaid
flowchart LR
  PR[Push or pull request] --> T[Tests and coverage]
  PR --> B[Bandit]
  PR --> G[Gitleaks]
  PR --> C[Checkov]
  PR --> I[Image build and Trivy]
  T & B & G & C & I -->|main only| P[Push to GHCR]
  P --> S[Syft SBOM]
  S --> K[Cosign signature]
```

## The tools

| Tool | What it does | Why it matters | When it blocks |
|---|---|---|---|
| pytest | Runs the unit tests | Broken code never reaches users | A test fails or coverage is under 95% |
| Bandit | Reads the Python code for risky patterns | Finds mistakes before the code runs | A medium or high severity finding |
| Gitleaks | Searches every commit for passwords and keys | A secret stays in Git history even after you delete it | Any secret |
| Checkov | Checks the Dockerfile and the workflows | Finds unsafe settings before they are used | Any failed check |
| Trivy | Compares image packages with known vulnerabilities | Most code in an image comes from other people | A critical vulnerability that has a fix |
| Syft | Lists every package in the image, called an SBOM | Shows quickly if a new vulnerability affects you | It does not block |
| Cosign | Signs the image with the identity of the workflow | Proves that this pipeline built the image | The signature cannot be verified |

## Run the same checks on your computer

Start Docker Desktop, then use Git Bash from the project folder.

```bash
export MSYS_NO_PATHCONV=1   # Git Bash on Windows only

python -m venv .venv
source .venv/Scripts/activate   # use .venv/bin/activate on Linux and macOS
pip install -r requirements-dev.txt

pytest tests --cov=app --cov-report=term-missing --cov-fail-under=95
bandit -r app -ll

docker run --rm -v "$PWD:/repo:ro" ghcr.io/gitleaks/gitleaks:v8.30.1 git /repo --redact
docker run --rm -v "$PWD:/repo:ro" -w /repo bridgecrew/checkov:latest \
  -d . --framework dockerfile github_actions --compact

docker build -t app:ci .
mkdir -p ../scan && docker save app:ci -o ../scan/image.tar
docker run --rm -v "$PWD/../scan:/scan" ghcr.io/aquasecurity/trivy:0.77.0 \
  image --input /scan/image.tar --severity CRITICAL --ignore-unfixed --exit-code 1
```

## Start the app with monitoring

```bash
docker compose up --build -d
```

| Page | Address |
|---|---|
| API | http://localhost:8080 |
| Prometheus | http://localhost:9090 |
| Alertmanager | http://localhost:9093 |
| Grafana | http://localhost:3000 with the login admin / admin |

Grafana can take a minute or more on its first start. Stop everything with `docker compose down`.

## Verify a published image

Use the image reference with its digest from the summary of the pipeline run.

```bash
cosign verify \
  --certificate-identity https://github.com/Shree0107/devops-project/.github/workflows/ci.yml@refs/heads/main \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  ghcr.io/shree0107/devops-project@sha256:<digest>
```

## Choices to explain in an interview

- **Actions and images are pinned by hash.** A tag can be moved to malicious code, but a hash cannot. Dependabot proposes the updates.
- **The scanned image is the published image.** Building it a second time could produce different content.
- **Signing uses no stored key.** GitHub gives the job a short-lived identity, so there is no private key to steal.
- **Only critical vulnerabilities with a fix block the build.** The others are reported in the GitHub Security tab.
- **Test tools stay out of the production image.** The final image also has no pip, and it runs as a non-root user.
- **The pipeline checks its own scanner.** Checkov silently skipped our workflow at first because its schema rejected one line. The job now fails if a file type is not scanned.

## What to show in the README

- The build badge, linked to the latest run
- The table of what blocks the build
- The `cosign verify` command
- A screenshot of a blocked pull request
