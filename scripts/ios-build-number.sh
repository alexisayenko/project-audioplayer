#!/bin/sh
# Xcode post-build phase (ios/project.yml): stamps the built Info.plist from git.
# CFBundleVersion = HEAD committer time, UTC, yyyyMMddHHmm (BUILD_NUMBER overrides);
# GitCommit = short hash, "+" when tracked files differ from HEAD.
# Without git the value from ios/project.yml stays.
set -eu

plist="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
repo="${SRCROOT}/.."
number="${BUILD_NUMBER:-}"
commit=""

if head=$(git -C "$repo" rev-parse --short=7 HEAD 2>/dev/null); then
  commit="$head"
  if [ -n "$(git -C "$repo" --no-optional-locks status --porcelain --untracked-files=no)" ]; then
    commit="$head+"
  fi
  if [ -z "$number" ]; then
    number=$(TZ=UTC0 git -C "$repo" log -1 --format=%cd --date=format-local:%Y%m%d%H%M)
  fi
else
  echo "warning: git unavailable, keeping the build number from ios/project.yml"
fi

if [ -n "$number" ]; then
  if ! printf '%s' "$number" | grep -Eq '^[0-9]+(\.[0-9]+){0,2}$' || [ "${#number}" -gt 18 ]; then
    echo "error: invalid build number '$number' (up to three dot-separated integers, 18 characters)"
    exit 1
  fi
  /usr/bin/plutil -replace CFBundleVersion -string "$number" "$plist"
fi
if [ -n "$commit" ]; then
  /usr/bin/plutil -replace GitCommit -string "$commit" "$plist"
fi
echo "build number ${number:-from project.yml}, commit ${commit:-unknown}"
