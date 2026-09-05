#!/usr/bin/env bash

set -euo pipefail

script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
project_root="$(CDPATH= cd -- "${script_dir}/.." && pwd)"
image_name="kiddo-place-api"
commit="$(git -C "${project_root}" rev-parse HEAD)"

printf 'Building %s with tags latest and sha-%s\n' "${image_name}" "${commit}"

docker buildx build \
  --load \
  --tag "${image_name}:latest" \
  --tag "${image_name}:sha-${commit}" \
  "${project_root}"
