#!/usr/bin/env bash
set -Eeuo pipefail

# One-time, keyless GitHub Actions -> Google Cloud setup for Loza & Sokkar.
# This script creates a dedicated deploy service account and a narrowly
# scoped Workload Identity Federation trust for this repository's main branch.
# It does NOT create or download service-account keys.

PROJECT_ID="loza-and-sokar"
REPOSITORY="yossefahmedsamir00-ship-it/Lawz-wsukkar."
POOL_ID="github-loza-pool"
PROVIDER_ID="github-loza-provider"
SERVICE_ACCOUNT_NAME="github-firebase-deploy"
SERVICE_ACCOUNT_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"

command -v gcloud >/dev/null 2>&1 || {
  echo "ERROR: gcloud CLI is not installed in this shell." >&2
  exit 1
}

ACTIVE_ACCOUNT="$(gcloud auth list --filter=status:ACTIVE --format='value(account)' | head -n 1)"
if [[ -z "${ACTIVE_ACCOUNT}" ]]; then
  echo "ERROR: No active Google Cloud login. Sign in to Cloud Shell and run again." >&2
  exit 1
fi

echo "Using Google account: ${ACTIVE_ACCOUNT}"
echo "Target project: ${PROJECT_ID}"
gcloud config set project "${PROJECT_ID}"

# Required APIs for IAM federation and Firebase Hosting deployments.
gcloud services enable \
  iam.googleapis.com \
  iamcredentials.googleapis.com \
  sts.googleapis.com \
  serviceusage.googleapis.com \
  firebasehosting.googleapis.com \
  --project="${PROJECT_ID}"

# Dedicated deploy identity.
if ! gcloud iam service-accounts describe "${SERVICE_ACCOUNT_EMAIL}" \
  --project="${PROJECT_ID}" >/dev/null 2>&1; then
  gcloud iam service-accounts create "${SERVICE_ACCOUNT_NAME}" \
    --project="${PROJECT_ID}" \
    --display-name="GitHub Actions Firebase Hosting deploy"
fi

# Minimum roles required for Firebase CLI Hosting deployment.
gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
  --member="serviceAccount:${SERVICE_ACCOUNT_EMAIL}" \
  --role="roles/firebasehosting.admin" --quiet

gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
  --member="serviceAccount:${SERVICE_ACCOUNT_EMAIL}" \
  --role="roles/serviceusage.apiKeysViewer" --quiet

# Workload Identity Pool.
if ! gcloud iam workload-identity-pools describe "${POOL_ID}" \
  --location="global" --project="${PROJECT_ID}" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools create "${POOL_ID}" \
    --location="global" --project="${PROJECT_ID}" \
    --display-name="GitHub Actions - Loza & Sokkar"
fi

# Trust only this repository and its main branch.
if ! gcloud iam workload-identity-pools providers describe "${PROVIDER_ID}" \
  --workload-identity-pool="${POOL_ID}" \
  --location="global" --project="${PROJECT_ID}" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers create-oidc "${PROVIDER_ID}" \
    --workload-identity-pool="${POOL_ID}" \
    --location="global" --project="${PROJECT_ID}" \
    --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
    --attribute-condition="assertion.repository == '${REPOSITORY}' && assertion.ref == 'refs/heads/main'"
fi

PROJECT_NUMBER="$(gcloud projects describe "${PROJECT_ID}" --format='value(projectNumber)')"

gcloud iam service-accounts add-iam-policy-binding "${SERVICE_ACCOUNT_EMAIL}" \
  --project="${PROJECT_ID}" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL_ID}/attribute.repository/${REPOSITORY}" \
  --quiet

echo
echo "SETUP_COMPLETE"
echo "GCP_WORKLOAD_IDENTITY_PROVIDER=projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL_ID}/providers/${PROVIDER_ID}"
echo "FIREBASE_DEPLOY_SERVICE_ACCOUNT=${SERVICE_ACCOUNT_EMAIL}"
echo
echo "These two identifiers are not private keys. Do not create or share any service-account key."
