# bioinfo-docker-one

A Docker-based RNA-seq analysis environment derived from the
[Broad Institute's GTEx RNA-seq image](https://hub.docker.com/r/broadinstitute/gtex_rnaseq).
The image can be run in **GitHub Codespaces**, on a **local Mac**, or in
**Microsoft Azure**, and is published automatically to the
**GitHub Container Registry (GHCR)**.

---

## Table of Contents

1. [Repository structure](#repository-structure)
2. [Publish the image to GHCR](#1-publish-the-image-to-ghcr)
3. [Pull the image from GHCR](#2-pull-the-image-from-ghcr)
4. [GitHub Codespaces](#3-github-codespaces)
5. [Local Mac](#4-local-mac)
6. [Azure Container Instances](#5-azure-container-instances)
7. [Workflow tips](#workflow-tips)

---

## Repository structure

```
.
├── Dockerfile                        # Extends broadinstitute/gtex_rnaseq:V10
├── docker-compose.yml                # Local Mac development
├── .devcontainer/
│   └── devcontainer.json             # GitHub Codespaces configuration
├── .github/
│   └── workflows/
│       └── docker-publish.yml        # CI/CD → GHCR auto-publish
├── azure/
│   ├── deploy-aci.sh                 # Azure CLI deployment script
│   └── deploy-aci.bicep              # Azure Bicep template (IaC)
├── scripts/                          # Place your analysis scripts here
├── data/                             # (gitignored) raw & processed data
└── results/                          # (gitignored) analysis outputs
```

---

## 1. Publish the image to GHCR

### Automatic (recommended) – GitHub Actions

Every push to `main`/`master` (and every version tag) triggers
`.github/workflows/docker-publish.yml`, which builds the image and pushes it to:

```
ghcr.io/<YOUR_GITHUB_USERNAME>/bioinfo-docker-one:latest
```

**One-time setup:**

1. No secrets need to be added – the workflow uses the built-in
   `GITHUB_TOKEN`.
2. Make the package **public** (optional but convenient):
   - GitHub → your profile → **Packages** → `bioinfo-docker-one` →
     **Package settings** → **Change visibility** → Public.

### Manual push from your Mac

```bash
# 1. Create a Personal Access Token (PAT) with write:packages scope
#    GitHub → Settings → Developer settings → Personal access tokens → Fine-grained
#    Permissions: Contents (read), Packages (read+write)

# 2. Authenticate
echo $GHCR_TOKEN | docker login ghcr.io -u YOUR_GITHUB_USERNAME --password-stdin

# 3. Build
docker build -t ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest .

# 4. Push
docker push ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest

# 5. Tag a versioned release
docker tag ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest \
           ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:v1.0.0
docker push ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:v1.0.0
```

---

## 2. Pull the image from GHCR

```bash
# Public package – no login required
docker pull ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest

# Private package – authenticate first
echo $GHCR_TOKEN | docker login ghcr.io -u YOUR_GITHUB_USERNAME --password-stdin
docker pull ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest
```

---

## 3. GitHub Codespaces

### How it works

The `.devcontainer/devcontainer.json` file tells Codespaces to build the
`Dockerfile` and mount your repository at `/workspace`.

### Launch a Codespace

1. Go to your repository on GitHub.
2. Click **Code** → **Codespaces** → **Create codespace on main**.
3. Codespaces builds the image (first time: ~5–10 minutes; subsequent starts
   use a cached image).
4. A VS Code instance opens in your browser with the GTEx tools on `$PATH`.

### Use a pre-built GHCR image (faster startup)

Edit `.devcontainer/devcontainer.json` – replace the `build` block:

```jsonc
// Remove this:
"build": {
  "dockerfile": "../Dockerfile",
  "context": ".."
},

// Add this:
"image": "ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest",
```

### Prebuilt images via Codespaces prebuild (optional)

For instant startup at scale:
GitHub → repo Settings → **Codespaces** → **Set up prebuild** →
select branch `main` → Save.

---

## 4. Local Mac

### Prerequisites

- [Docker Desktop for Mac](https://www.docker.com/products/docker-desktop/)
  (v4.x+, Apple Silicon or Intel)
- Increase Docker Desktop resources: **Settings → Resources**
  → CPU ≥ 4, Memory ≥ 16 GB.

### Option A – docker compose (recommended)

```bash
# Clone the repo
git clone https://github.com/YOUR_GITHUB_USERNAME/bioinfo-docker-one.git
cd bioinfo-docker-one

# Build locally and start
docker compose up -d

# Open an interactive shell
docker compose exec gtex_rnaseq bash

# Stop the container
docker compose down
```

Your `scripts/`, `data/`, and `results/` folders on the Mac are
bind-mounted into `/workspace/` inside the container, so files persist
across container restarts.

### Option B – pull from GHCR, run directly

```bash
# Pull
docker pull ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest

# Run interactively with local mounts
docker run -it --rm \
  -v "$(pwd)/data:/workspace/data" \
  -v "$(pwd)/results:/workspace/results" \
  -v "$(pwd)/scripts:/workspace/scripts" \
  --memory 16g --cpus 4 \
  ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest \
  bash
```

### Switch docker-compose.yml to use the GHCR image

In `docker-compose.yml`, comment out the `build:` block and uncomment
the `image:` line:

```yaml
# build:
#   context: .
#   dockerfile: Dockerfile

image: ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest
```

Then `docker compose pull && docker compose up -d`.

---

## 5. Azure Container Instances

Azure Container Instances (ACI) lets you run the container as an
on-demand job in your Azure tenancy without managing VMs.

### Prerequisites

```bash
# Install Azure CLI
brew install azure-cli        # Mac
# or: https://learn.microsoft.com/en-us/cli/azure/install-azure-cli

# Log in
az login

# Select your subscription
az account set --subscription "My Subscription Name"
```

You also need a **GitHub PAT** with `read:packages` scope to pull from GHCR:
GitHub → Settings → Developer settings → Personal access tokens → Classic →
New token → `read:packages`.

### Option A – Bash script (quickest)

```bash
export GITHUB_USER=YOUR_GITHUB_USERNAME
export GHCR_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxx   # your PAT

# Optional overrides
export RESOURCE_GROUP=gtex-rnaseq-rg
export LOCATION=eastus
export STORAGE_ACCOUNT=gtexrnaseqdata        # globally unique, 3-24 chars

bash azure/deploy-aci.sh
```

Connect after deployment:

```bash
az container exec \
  --resource-group gtex-rnaseq-rg \
  --name gtex-rnaseq \
  --exec-command /bin/bash
```

Stream logs:

```bash
az container logs \
  --resource-group gtex-rnaseq-rg \
  --name gtex-rnaseq \
  --follow
```

### Option B – Bicep template (Infrastructure as Code)

```bash
# Create the resource group first
az group create --name gtex-rnaseq-rg --location eastus

# Deploy
az deployment group create \
  --resource-group gtex-rnaseq-rg \
  --template-file azure/deploy-aci.bicep \
  --parameters \
      ghcrUsername=YOUR_GITHUB_USERNAME \
      ghcrToken=ghp_xxxxxxxxxxxxxxxxxxxx \
      storageAccountName=gtexrnaseqdata
```

### Persistent data via Azure Files

Both deployment options mount an Azure File Share at `/workspace/data`
inside the container. Data written there survives container restarts and
deletion.

Upload files to the share:

```bash
STORAGE_KEY=$(az storage account keys list \
  --resource-group gtex-rnaseq-rg \
  --account-name gtexrnaseqdata \
  --query "[0].value" -o tsv)

az storage file upload \
  --account-name gtexrnaseqdata \
  --account-key "$STORAGE_KEY" \
  --share-name workspace \
  --source ./data/sample.fastq.gz \
  --path data/sample.fastq.gz
```

Download results:

```bash
az storage file download \
  --account-name gtexrnaseqdata \
  --account-key "$STORAGE_KEY" \
  --share-name workspace \
  --path results/output.tsv \
  --dest ./results/output.tsv
```

### Tear down

```bash
az group delete --name gtex-rnaseq-rg --yes --no-wait
```

---

## Workflow tips

| Task | Command |
|---|---|
| Rebuild image after Dockerfile change | `docker compose build` (local) or push to `main` (CI) |
| List GHCR tags | `gh api /user/packages/container/bioinfo-docker-one/versions --jq '.[].metadata.container.tags[]'` |
| Delete a GHCR tag | GitHub → Profile → Packages → `bioinfo-docker-one` → manage versions |
| Check container size | `docker image ls ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one` |
| Inspect what tools are installed | `docker run --rm ghcr.io/YOUR_GITHUB_USERNAME/bioinfo-docker-one:latest bash -c "which STAR rsem-calculate-expression samtools python3"` |

---

## Upstream image

This project extends [`broadinstitute/gtex_rnaseq`](https://hub.docker.com/r/broadinstitute/gtex_rnaseq),
which includes:

- **STAR** – splice-aware genome aligner
- **RSEM** – RNA-seq quantification
- **samtools / htslib** – SAM/BAM manipulation
- **FastQC / MultiQC** – quality control
- **Python 3** with pandas, numpy, scipy
- **R** with Bioconductor packages used by the GTEx consortium

See the [GTEx pipeline documentation](https://github.com/broadinstitute/gtex-pipeline)
for full tool versions and pipeline details.
