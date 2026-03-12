#!/usr/bin/env bash
# =============================================================================
# Deploy the GTEx RNA-seq container to Azure Container Instances (ACI)
#
# Prerequisites:
#   - Azure CLI installed and logged in:  az login
#   - A GitHub Personal Access Token (PAT) with read:packages scope stored
#     in the environment variable GHCR_TOKEN
#   - Your GitHub username in GITHUB_USER
#
# Usage:
#   export GITHUB_USER=iandonaldson
#   export GHCR_TOKEN=<your-ghcr-pat>
#   bash azure/deploy-aci.sh
# =============================================================================

set -euo pipefail

# ── Configuration – edit these as needed ──────────────────────────────────────
RESOURCE_GROUP="${RESOURCE_GROUP:-gtex-rnaseq-rg}"
LOCATION="${LOCATION:-eastus}"
CONTAINER_NAME="${CONTAINER_NAME:-gtex-rnaseq}"
IMAGE="${IMAGE:-ghcr.io/${GITHUB_USER}/bioinfo-docker-one:latest}"
CPU="${CPU:-4}"
MEMORY_GB="${MEMORY_GB:-16}"
STORAGE_ACCOUNT="${STORAGE_ACCOUNT:-gtexrnaseqdata}"
FILE_SHARE="${FILE_SHARE:-workspace}"
# ──────────────────────────────────────────────────────────────────────────────

echo "==> Checking required environment variables..."
: "${GITHUB_USER:?Please set GITHUB_USER}"
: "${GHCR_TOKEN:?Please set GHCR_TOKEN (GitHub PAT with read:packages)}"

echo "==> Creating resource group: ${RESOURCE_GROUP} in ${LOCATION}"
az group create \
  --name "${RESOURCE_GROUP}" \
  --location "${LOCATION}" \
  --output table

# ── Azure File Share for persistent data ─────────────────────────────────────
echo "==> Creating storage account: ${STORAGE_ACCOUNT}"
az storage account create \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --location "${LOCATION}" \
  --sku Standard_LRS \
  --output table

STORAGE_KEY=$(az storage account keys list \
  --resource-group "${RESOURCE_GROUP}" \
  --account-name "${STORAGE_ACCOUNT}" \
  --query "[0].value" \
  --output tsv)

echo "==> Creating file share: ${FILE_SHARE}"
az storage share create \
  --name "${FILE_SHARE}" \
  --account-name "${STORAGE_ACCOUNT}" \
  --account-key "${STORAGE_KEY}" \
  --output table

# ── Deploy Container Instance ─────────────────────────────────────────────────
echo "==> Deploying container: ${CONTAINER_NAME}"
az container create \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${CONTAINER_NAME}" \
  --image "${IMAGE}" \
  --registry-server "ghcr.io" \
  --registry-username "${GITHUB_USER}" \
  --registry-password "${GHCR_TOKEN}" \
  --cpu "${CPU}" \
  --memory "${MEMORY_GB}" \
  --os-type Linux \
  --restart-policy Never \
  --command-line "/bin/bash" \
  --azure-file-volume-account-name "${STORAGE_ACCOUNT}" \
  --azure-file-volume-account-key "${STORAGE_KEY}" \
  --azure-file-volume-share-name "${FILE_SHARE}" \
  --azure-file-volume-mount-path "/workspace/data" \
  --environment-variables \
      LANG=C.UTF-8 \
      LC_ALL=C.UTF-8 \
      _JAVA_OPTIONS=-Xmx12g \
  --output table

echo ""
echo "==> Container deployed. Connect with:"
echo "    az container exec --resource-group ${RESOURCE_GROUP} --name ${CONTAINER_NAME} --exec-command /bin/bash"
echo ""
echo "==> View logs with:"
echo "    az container logs --resource-group ${RESOURCE_GROUP} --name ${CONTAINER_NAME}"
