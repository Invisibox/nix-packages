#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target_file="${repo_root}/packages/workbuddy/package.nix"

metadata="$(curl -fLsS --retry 3 --connect-timeout 20 --max-time 120 \
  'https://copilot.tencent.com/v2/update?platform=workbuddy-linux-x64-deb')"
release_info="$(jq -er '
  .version as $version |
  select($version | test("^[0-9]+([.][0-9]+)+$")) |
  ("https://download.codebuddy.cn/workbuddy/saas/linux-x64-deb/WorkBuddy-linux-x64-deb-" + $version + "-") as $prefix |
  select(.url | startswith($prefix)) |
  select(.url | ltrimstr($prefix) | test("^[0-9a-f]{8}[.]deb$")) |
  [$version, .url] | @tsv
' <<<"${metadata}")"
IFS=$'\t' read -r version asset_url <<<"${release_info}"

# Always measure the CDN file, including same-version replacements. The API's
# sha256hash has historically differed from the downloadable binary.
hash="$(nix store prefetch-file --refresh --json "${asset_url}" | jq -er .hash)"
[[ "${hash}" =~ ^sha256-[A-Za-z0-9+/]{43}=$ ]]

staged_file="$(mktemp "${target_file}.XXXXXX")"
trap 'rm -f -- "${staged_file}"' EXIT
sed -E \
  -e "s|^  version = \"[^\"]+\";$|  version = \"${version}\";|" \
  -e "s|^      url = \"[^\"]+\";$|      url = \"${asset_url}\";|" \
  -e "s|^      hash = \"sha256-[^\"]+\";$|      hash = \"${hash}\";|" \
  "${target_file}" > "${staged_file}"

if cmp -s -- "${target_file}" "${staged_file}"; then
  echo "WorkBuddy is already up to date (${version})"
else
  chmod --reference="${target_file}" "${staged_file}"
  mv -- "${staged_file}" "${target_file}"
  echo "Updated WorkBuddy to ${version}: ${asset_url}"
fi
