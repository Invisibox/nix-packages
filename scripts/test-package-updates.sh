#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
test_root=$(mktemp -d)
trap 'rm -rf -- "$test_root"' EXIT
export PACKAGE_UPDATE_TEST_NIX PACKAGE_UPDATE_TEST_ROOT="$test_root"
PACKAGE_UPDATE_TEST_NIX=$(command -v nix)
fixture="$test_root/repo with spaces"
mkdir -p "$fixture/scripts" "$fixture/packages/pilinara" "$fixture/packages/bottles" "$test_root/bin"
cp "$repo_root/scripts/update-pilinara.sh" "$repo_root/scripts/update-bottles.sh" "$fixture/scripts/"
cp "$repo_root/packages/pilinara/package.nix" "$fixture/packages/pilinara/"
cp "$repo_root/packages/bottles/package.nix" "$fixture/packages/bottles/"
cp "$fixture/packages/pilinara/package.nix" "$test_root/pilinara.original"
cp "$fixture/packages/bottles/package.nix" "$test_root/bottles.original"
mkdir -p "$fixture/packages/shotori"
cp "$repo_root/scripts/update-shotori.sh" "$fixture/scripts/"
cp "$repo_root/packages/shotori/package.nix" "$fixture/packages/shotori/"
cp "$fixture/packages/shotori/package.nix" "$test_root/shotori.original"
export PACKAGE_UPDATE_TEST_SHOTORI_VERSION
PACKAGE_UPDATE_TEST_SHOTORI_VERSION=$(sed -n 's/^  version = "\([^"]*\)";$/\1/p' "$test_root/shotori.original")
mkdir -p "$fixture/packages/mydouyin"
cp "$repo_root/scripts/update-mydouyin.sh" "$fixture/scripts/"
cp "$repo_root/packages/mydouyin/package.nix" "$fixture/packages/mydouyin/"
cp "$fixture/packages/mydouyin/package.nix" "$test_root/mydouyin.original"
export PACKAGE_UPDATE_TEST_MYDOUYIN_VERSION
PACKAGE_UPDATE_TEST_MYDOUYIN_VERSION=$(sed -n 's/^  version = "\([^"]*\)";$/\1/p' "$test_root/mydouyin.original")
mkdir -p "$fixture/packages/workbuddy"
cp "$repo_root/scripts/update-workbuddy.sh" "$fixture/scripts/"
cp "$repo_root/packages/workbuddy/package.nix" "$fixture/packages/workbuddy/"
cp "$fixture/packages/workbuddy/package.nix" "$test_root/workbuddy.original"
export PACKAGE_UPDATE_TEST_WORKBUDDY_VERSION
PACKAGE_UPDATE_TEST_WORKBUDDY_VERSION=$(sed -n 's/^  version = "\([^"]*\)";$/\1/p' "$test_root/workbuddy.original")
mkdir -p "$fixture/packages/rime-wanxiang"
cp "$repo_root/scripts/update-rime-wanxiang.sh" "$fixture/scripts/"
cp "$repo_root/packages/rime-wanxiang/package.nix" "$fixture/packages/rime-wanxiang/"
cp "$repo_root/scripts/update-sable-next.sh" "$fixture/scripts/"
cp "$repo_root/flake.nix" "$repo_root/flake.lock" "$fixture/"

# Mock upstream responses and downloads; keep the real parsers and hash conversion.
cat > "$test_root/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
url=${!#}
digest="sha256:$(printf '%064d' 0)"
case "$url" in
  'https://copilot.tencent.com/v2/update?platform=workbuddy-linux-x64-deb')
    mode=${PACKAGE_UPDATE_TEST_MODE-}
    [[ "$mode" != network_failure ]] || exit 22
    jq -n --arg mode "$mode" --arg version "$PACKAGE_UPDATE_TEST_WORKBUDDY_VERSION" '
      (if $mode == "invalid_version" then "latest"
       elif $mode == "new_version" then "99.0.0" else $version end) as $v |
      {
        version: $v, sha256hash: ("f" * 64),
        url: (if $mode == "missing_url" then null
          elif $mode == "invalid_url" then "https://example.com/wrong.deb"
          elif $mode == "wrong_arch" then "https://download.codebuddy.cn/workbuddy/saas/linux-arm64-deb/WorkBuddy-linux-arm64-deb-" + $v + "-12345678.deb"
          elif $mode == "unsafe_url" then "https://download.codebuddy.cn/workbuddy/saas/linux-x64-deb/WorkBuddy-linux-x64-deb-" + $v + "-/wrong&-12345678.deb"
          else "https://download.codebuddy.cn/workbuddy/saas/linux-x64-deb/WorkBuddy-linux-x64-deb-" + $v + "-12345678.deb" end)
      }
    '
    ;;
  https://git.sable.moe/api/v1/repos/SableClient/sable-next/releases/latest)
    mode=${PACKAGE_UPDATE_TEST_MODE-}
    jq -n --arg mode "$mode" '{
      tag_name: (if $mode == "invalid_tag" then "latest" else "v99.0.0" end),
      draft: ($mode == "draft"), prerelease: ($mode == "prerelease")
    }'
    ;;
  *Starfallan/PiliNara/releases/latest)
    [[ ${PACKAGE_UPDATE_TEST_MODE-} != network_failure ]] || exit 22
    jq -n --arg digest "$digest" --arg mode "${PACKAGE_UPDATE_TEST_MODE-}" '
      {
        tag_name: "2.7.0", draft: ($mode == "draft"), prerelease: false,
        assets: (if $mode == "missing_asset" then [] else [{
          name: "PiliNara_linux_2.2.0+9999_amd64.tar.gz",
          browser_download_url: "https://github.com/Starfallan/PiliNara/releases/download/2.7.0/PiliNara_linux_2.2.0%2B9999_amd64.tar.gz",
          digest: (if $mode == "missing_digest" then null else $digest end)
        }] end)
      }
    '
    ;;
  *shotori-screenshot/shotori/releases/latest)
    mode=${PACKAGE_UPDATE_TEST_MODE-}
    [[ "$mode" != network_failure ]] || exit 22
    if [[ "$mode" == new_digest ]]; then
      digest="sha256:$(printf '%064d' 1)"
    fi
    jq -n --arg digest "$digest" --arg mode "$mode" --arg version "$PACKAGE_UPDATE_TEST_SHOTORI_VERSION" '
      (if $mode == "invalid_tag" then "latest"
       elif $mode == "new_version" then "v99.0.0" else "v" + $version end) as $tag |
      {
        tag_name: $tag, draft: ($mode == "draft"), prerelease: ($mode == "prerelease"),
        assets: ([{
          name: ("shotori-" + $tag + "-aarch64.tar.gz"),
          browser_download_url: ("https://github.com/shotori-screenshot/shotori/releases/download/" + $tag + "/shotori-" + $tag + "-aarch64.tar.gz"),
          digest: ("sha256:" + ("f" * 64))
        }] + if $mode == "missing_asset" then [] else [{
          name: ("shotori-" + $tag + "-x86_64.tar.gz"),
          browser_download_url: ("https://github.com/shotori-screenshot/shotori/releases/download/" + $tag + "/shotori-" + $tag + "-x86_64.tar.gz"),
          digest: (if $mode == "missing_digest" or $mode == "prefetch_failure" then null else $digest end)
        }] end)
      }
    '
    ;;
  *margbug01/MyDouyin/releases/latest)
    mode=${PACKAGE_UPDATE_TEST_MODE-}
    [[ "$mode" != network_failure ]] || exit 22
    if [[ "$mode" == new_digest ]]; then
      digest="sha256:$(printf '%064d' 1)"
    fi
    jq -n --arg digest "$digest" --arg mode "$mode" --arg version "$PACKAGE_UPDATE_TEST_MYDOUYIN_VERSION" '
      (if $mode == "invalid_tag" then "mobile-latest"
       elif $mode == "new_version" then "v99.0.0" else "v" + $version end) as $tag |
      ($tag | ltrimstr("v")) as $v |
      {
        tag_name: $tag, draft: ($mode == "draft"), prerelease: ($mode == "prerelease"),
        assets: ([{
          name: ("mydouyin-companion-" + $v + "-linux-amd64.tar.gz"),
          browser_download_url: "https://example.com/companion.tar.gz",
          digest: ("sha256:" + ("f" * 64))
        }] + if $mode == "missing_asset" then [] else [{
          name: ("mydouyin_" + $v + "_amd64.deb"),
          browser_download_url: (if $mode == "invalid_url" then "https://example.com/wrong.deb"
            else "https://github.com/margbug01/MyDouyin/releases/download/" + $tag + "/mydouyin_" + $v + "_amd64.deb" end),
          digest: (if $mode == "missing_digest" or $mode == "prefetch_failure" then null else $digest end)
        }] end)
      }
    '
    ;;
  *bottlesdevs/winebridge/releases/latest)
    jq -n --arg digest "$digest" '{tag_name: "1.3.0", draft: false, assets: [{
      name: "WineBridge-new.tar.xz", digest: $digest,
      browser_download_url: "https://github.com/bottlesdevs/winebridge/releases/download/1.3.0/WineBridge-new.tar.xz"
    }]}'
    ;;
  */components/main/index.yml)
    for entry in 'runtime:runtimes' 'dxvk:dxvk' 'vkd3d-proton:vkd3d' 'dxvk-nvapi:nvapi' 'latencyflex:latencyflex' 'caffe:runners' 'soda:runners'; do
      printf '%s-99.0:\n  Category: %s\n  Channel: stable\n  Sub-category: wine\n' "${entry%:*}" "${entry#*:}"
    done
    ;;
  */components/main/*.yml)
    [[ ${PACKAGE_UPDATE_TEST_MODE-} != bottles_failure || "$url" != */dxvk/* ]] || exit 22
    component=${url##*/}
    component=${component%.yml}
    file_name="$component.tar.xz"
    [[ "$component" != caffe-* && "$component" != soda-* ]] || file_name="$component-x86_64.tar.xz"
    printf 'file_name: %s\nurl: https://github.com/test/components/releases/download/v99/%s\n' "$file_name" "$file_name"
    ;;
  *amzxyz/rime-wanxiang/releases/latest)
    jq -n --arg digest "$digest" '{tag_name: "v99.0", draft: false, prerelease: false, assets: [{
      browser_download_url: "https://github.com/amzxyz/rime-wanxiang/releases/download/v99.0/rime-wanxiang-flypy-fuzhu.zip",
      digest: $digest
    }]}'
    ;;
  *amzxyz/rime-wanxiang-data/releases/tags/LTS)
    [[ ${PACKAGE_UPDATE_TEST_MODE-} != missing_gram ]] || { printf '{"assets": []}\n'; exit 0; }
    if [[ ${PACKAGE_UPDATE_TEST_MODE-} == new_gram ]]; then
      digest="sha256:$(printf '%064d' 1)"
    fi
    jq -n --arg digest "$digest" '{tag_name: "LTS", draft: false, prerelease: false, assets: [{
      browser_download_url: "https://github.com/amzxyz/rime-wanxiang-data/releases/download/LTS/wanxiang-lts-zh-hans.gram",
      digest: $digest
    }]}'
    ;;
  */releases/tags/*)
    jq -n --arg digest "$digest" '{assets: [
      "runtime", "dxvk", "vkd3d-proton", "dxvk-nvapi", "latencyflex", "caffe", "soda"
    ] | map({name: (. + "-99.0" + (if . == "caffe" or . == "soda" then "-x86_64" else "" end) + ".tar.xz"), digest: $digest})}'
    ;;
  *) echo "Unexpected URL: $url" >&2; exit 1 ;;
esac
MOCK
cat > "$test_root/bin/nix" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$1 $2" == 'store prefetch-file' ]]; then
  printf 'prefetch\n' >> "$PACKAGE_UPDATE_TEST_ROOT/downloads"
  [[ ${PACKAGE_UPDATE_TEST_MODE-} != prefetch_failure ]] || exit 22
  if [[ ${!#} == */workbuddy/* && ${PACKAGE_UPDATE_TEST_MODE-} == new_digest ]]; then
    printf '{"hash":"sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE="}\n'
  elif [[ ${PACKAGE_UPDATE_TEST_MODE-} == invalid_hash ]]; then
    printf '{"hash":"invalid"}\n'
  else
    printf '{"hash":"sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="}\n'
  fi
elif [[ "$*" == 'flake update sable-next --flake path:'* ]]; then
  staged=${5#path:}
  grep -q 'refs/tags/v99\.0\.0&shallow=1' "$staged/flake.nix"
  jq '.nodes."sable-next".locked.ref = "refs/tags/v99.0.0"' "$staged/flake.lock" > "$staged/lock.new"
  mv "$staged/lock.new" "$staged/flake.lock"
  [[ ${PACKAGE_UPDATE_TEST_MODE-} != lock_failure ]]
else
  exec "$PACKAGE_UPDATE_TEST_NIX" "$@"
fi
MOCK
chmod +x "$test_root/bin/"*
export PATH="$test_root/bin:$PATH"
pilinara="$fixture/packages/pilinara/package.nix"
bottles="$fixture/packages/bottles/package.nix"

bash "$fixture/scripts/update-pilinara.sh" > "$test_root/update.log"
grep -q 'version = "2.7.0";' "$pilinara"
grep -q 'download/2.7.0/PiliNara_linux_2.2.0%2B9999_amd64.tar.gz' "$pilinara"
grep -q 'sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=' "$pilinara"
[[ ! -e "$test_root/downloads" ]]
bash "$fixture/scripts/update-pilinara.sh" > "$test_root/update.log"
grep -q 'already up to date' "$test_root/update.log"
for mode in network_failure missing_asset draft; do
  cp "$test_root/pilinara.original" "$pilinara"
  if PACKAGE_UPDATE_TEST_MODE="$mode" bash "$fixture/scripts/update-pilinara.sh" > "$test_root/update.log" 2>&1; then
    echo "FAIL: Pilinara $mode was accepted" >&2
    exit 1
  fi
  cmp "$test_root/pilinara.original" "$pilinara"
done
PACKAGE_UPDATE_TEST_MODE=missing_digest bash "$fixture/scripts/update-pilinara.sh" > "$test_root/update.log"
grep -q prefetch "$test_root/downloads"

shotori="$fixture/packages/shotori/package.nix"
rm -f "$test_root/downloads"
bash "$fixture/scripts/update-shotori.sh" > "$test_root/update.log"
grep -q 'hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";' "$shotori"
diff -u <(grep -v '^      hash' "$test_root/shotori.original") <(grep -v '^      hash' "$shotori")
[[ ! -e "$test_root/downloads" ]]
cp "$shotori" "$test_root/shotori.updated"
bash "$fixture/scripts/update-shotori.sh" > "$test_root/update.log"
grep -q 'already up to date' "$test_root/update.log"
cmp "$test_root/shotori.updated" "$shotori"
PACKAGE_UPDATE_TEST_MODE=new_digest bash "$fixture/scripts/update-shotori.sh" > "$test_root/update.log"
grep -q 'hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=";' "$shotori"
diff -u <(grep -v '^      hash' "$test_root/shotori.updated") <(grep -v '^      hash' "$shotori")
for mode in network_failure missing_asset draft prerelease invalid_tag prefetch_failure; do
  cp "$test_root/shotori.original" "$shotori"
  if PACKAGE_UPDATE_TEST_MODE="$mode" bash "$fixture/scripts/update-shotori.sh" > "$test_root/update.log" 2>&1; then
    echo "FAIL: Shotori $mode was accepted" >&2
    exit 1
  fi
  cmp "$test_root/shotori.original" "$shotori"
done
rm -f "$test_root/downloads"
PACKAGE_UPDATE_TEST_MODE=missing_digest bash "$fixture/scripts/update-shotori.sh" > "$test_root/update.log"
grep -q prefetch "$test_root/downloads"
cmp "$test_root/shotori.updated" "$shotori"
PACKAGE_UPDATE_TEST_MODE=new_version bash "$fixture/scripts/update-shotori.sh" > "$test_root/update.log"
grep -q 'version = "99.0.0";' "$shotori"

mydouyin="$fixture/packages/mydouyin/package.nix"
rm -f "$test_root/downloads"
bash "$fixture/scripts/update-mydouyin.sh" > "$test_root/update.log"
grep -q 'hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";' "$mydouyin"
diff -u <(grep -v '^      hash' "$test_root/mydouyin.original") <(grep -v '^      hash' "$mydouyin")
[[ ! -e "$test_root/downloads" ]]
cp "$mydouyin" "$test_root/mydouyin.updated"
bash "$fixture/scripts/update-mydouyin.sh" > "$test_root/update.log"
grep -q 'already up to date' "$test_root/update.log"
cmp "$test_root/mydouyin.updated" "$mydouyin"
PACKAGE_UPDATE_TEST_MODE=new_digest bash "$fixture/scripts/update-mydouyin.sh" > "$test_root/update.log"
grep -q 'hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=";' "$mydouyin"
diff -u <(grep -v '^      hash' "$test_root/mydouyin.updated") <(grep -v '^      hash' "$mydouyin")
for mode in network_failure missing_asset draft prerelease invalid_tag invalid_url prefetch_failure; do
  cp "$test_root/mydouyin.original" "$mydouyin"
  if PACKAGE_UPDATE_TEST_MODE="$mode" bash "$fixture/scripts/update-mydouyin.sh" > "$test_root/update.log" 2>&1; then
    echo "FAIL: MyDouyin $mode was accepted" >&2
    exit 1
  fi
  cmp "$test_root/mydouyin.original" "$mydouyin"
done
rm -f "$test_root/downloads"
PACKAGE_UPDATE_TEST_MODE=missing_digest bash "$fixture/scripts/update-mydouyin.sh" > "$test_root/update.log"
grep -q prefetch "$test_root/downloads"
cmp "$test_root/mydouyin.updated" "$mydouyin"
PACKAGE_UPDATE_TEST_MODE=new_version bash "$fixture/scripts/update-mydouyin.sh" > "$test_root/update.log"
grep -q 'version = "99.0.0";' "$mydouyin"

workbuddy="$fixture/packages/workbuddy/package.nix"
rm -f "$test_root/downloads"
bash "$fixture/scripts/update-workbuddy.sh" > "$test_root/update.log"
grep -q 'hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";' "$workbuddy"
grep -q '12345678.deb";' "$workbuddy"
grep -q prefetch "$test_root/downloads"
cp "$workbuddy" "$test_root/workbuddy.updated"
bash "$fixture/scripts/update-workbuddy.sh" > "$test_root/update.log"
grep -q 'already up to date' "$test_root/update.log"
cmp "$test_root/workbuddy.updated" "$workbuddy"
PACKAGE_UPDATE_TEST_MODE=new_digest bash "$fixture/scripts/update-workbuddy.sh" > "$test_root/update.log"
grep -q 'hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=";' "$workbuddy"
diff -u <(grep -v '^      hash' "$test_root/workbuddy.updated") <(grep -v '^      hash' "$workbuddy")
for mode in network_failure missing_url invalid_url wrong_arch unsafe_url invalid_version prefetch_failure invalid_hash; do
  cp "$test_root/workbuddy.original" "$workbuddy"
  if PACKAGE_UPDATE_TEST_MODE="$mode" bash "$fixture/scripts/update-workbuddy.sh" > "$test_root/update.log" 2>&1; then
    echo "FAIL: WorkBuddy $mode was accepted" >&2
    exit 1
  fi
  cmp "$test_root/workbuddy.original" "$workbuddy"
done
PACKAGE_UPDATE_TEST_MODE=new_version bash "$fixture/scripts/update-workbuddy.sh" > "$test_root/update.log"
grep -q 'version = "99.0.0";' "$workbuddy"
grep -q 'WorkBuddy-linux-x64-deb-99.0.0-12345678.deb' "$workbuddy"

bash "$fixture/scripts/update-bottles.sh" > "$test_root/update.log"
grep -q 'winebridgeVersion = "1.3.0";' "$bottles"
for component in runtime dxvk vkd3d-proton dxvk-nvapi latencyflex caffe soda; do
  grep -q "name = \"$component-99.0\";" "$bottles"
done
grep -q 'sourceDir = "caffe-99.0-x86_64";' "$bottles"
grep -q 'runnerName = "caffe-nix";' "$bottles"
bash "$fixture/scripts/update-bottles.sh" > "$test_root/update.log"
[[ $(grep -c 'already up to date' "$test_root/update.log") == 8 ]]
cp "$test_root/bottles.original" "$bottles"
if PACKAGE_UPDATE_TEST_MODE=bottles_failure bash "$fixture/scripts/update-bottles.sh" > "$test_root/update.log" 2>&1; then
  echo 'FAIL: Bottles accepted a failed component update' >&2
  exit 1
fi
cmp "$test_root/bottles.original" "$bottles"

wanxiang="$fixture/packages/rime-wanxiang/package.nix"
cp "$wanxiang" "$test_root/wanxiang.original"
if PACKAGE_UPDATE_TEST_MODE=missing_gram bash "$fixture/scripts/update-rime-wanxiang.sh" > "$test_root/update.log" 2>&1; then
  echo 'FAIL: Wanxiang accepted a missing LTS model' >&2
  exit 1
fi
cmp "$test_root/wanxiang.original" "$wanxiang"
bash "$fixture/scripts/update-rime-wanxiang.sh" > "$test_root/update.log"
grep -q 'version = "99.0";' "$wanxiang"
grep -q 'schemaHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";' "$wanxiang"
grep -q 'gramHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";' "$wanxiang"
cp "$wanxiang" "$test_root/wanxiang.updated"
PACKAGE_UPDATE_TEST_MODE=new_gram bash "$fixture/scripts/update-rime-wanxiang.sh" > "$test_root/update.log"
grep -q 'gramHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=";' "$wanxiang"
diff -u <(grep -v '^  gramHash' "$test_root/wanxiang.updated") <(grep -v '^  gramHash' "$wanxiang")

for mode in draft prerelease invalid_tag lock_failure; do
  if PACKAGE_UPDATE_TEST_MODE="$mode" bash "$fixture/scripts/update-sable-next.sh" > "$test_root/update.log" 2>&1; then
    echo "FAIL: Sable Next accepted $mode" >&2
    exit 1
  fi
  cmp "$repo_root/flake.nix" "$fixture/flake.nix"
  cmp "$repo_root/flake.lock" "$fixture/flake.lock"
done
bash "$fixture/scripts/update-sable-next.sh" > "$test_root/update.log"
grep -q 'refs/tags/v99\.0\.0&shallow=1' "$fixture/flake.nix"
jq -e '.nodes."sable-next".locked.ref == "refs/tags/v99.0.0"' "$fixture/flake.lock" > /dev/null
PACKAGE_UPDATE_TEST_MODE=lock_failure bash "$fixture/scripts/update-sable-next.sh" > "$test_root/update.log"
grep -q 'already up to date' "$test_root/update.log"

echo 'Package updater checks passed (GitHub and Forgejo releases, hashes, no-op updates, atomic failures).'
