#!/usr/bin/env bash
# Uploads infra/dist/<env> to an S3-compatible bucket (AWS S3, Cloudflare R2, ...) with the right cache headers.
#   BUCKET=selah-extras-staging ./infra/scripts/publish.sh staging
# Optional: AWS_ENDPOINT_URL (R2/other), CF_DISTRIBUTION_ID (CloudFront invalidation of extras/*).
# Untested against a real bucket until one exists; use DRY_RUN=1 to preview.
set -euo pipefail
env="${1:?usage: publish.sh staging|production}"
: "${BUCKET:?set BUCKET}"
dir="$(cd "$(dirname "$0")/.." && pwd)/dist/$env"
[ -f "$dir/manifest.json" ] || { echo "run build-extras.mjs --env $env first" >&2; exit 1; }
dry=(); [ "${DRY_RUN:-}" = 1 ] && dry=(--dryrun)

# Images first: day JSON must never point at an image that is not uploaded yet.
aws s3 sync "$dir/images" "s3://$BUCKET/images" "${dry[@]}" \
  --cache-control "public, max-age=31536000, immutable"
aws s3 sync "$dir/extras" "s3://$BUCKET/extras" "${dry[@]}" \
  --cache-control "public, max-age=3600" --content-type "application/json; charset=utf-8"
aws s3 cp "$dir/manifest.json" "s3://$BUCKET/manifest.json" "${dry[@]}" \
  --cache-control "public, max-age=300" --content-type "application/json; charset=utf-8"

if [ -n "${CF_DISTRIBUTION_ID:-}" ] && [ -z "${dry:-}" ]; then
  aws cloudfront create-invalidation --distribution-id "$CF_DISTRIBUTION_ID" --paths "/extras/*" "/manifest.json"
fi
