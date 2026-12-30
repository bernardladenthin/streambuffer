#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
#
# SPDX-License-Identifier: Apache-2.0
#
# Builds tla2tools.jar from a pinned commit of tlaplus. Upstream has no fixed file after v1.7.4:
# every commit on its master replaces the jar of the v1.8.0 and the rolling release, so a SHA-256
# of it breaks at the next one. Each build of master has a tag of its date (2026.12.27.014309),
# which names a commit but carries no jar. The commit hash is the check of the sources here.
# Takes about 15 s. Needs git, curl and a JDK 11 or later on PATH (or JAVA_HOME).
#
# Usage: src/test/tla/build-tools.sh <tla2tools.jar to write> [<version> <commit>]
#   version and commit default to the pin of .github/workflows/formal-verification.yml
#   (TLA_TOOLS_VERSION, TLA_TOOLS_SHA). To raise it: a tag of
#   git ls-remote --tags https://github.com/tlaplus/tlaplus '20*^{}' and the commit it names.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
pin() {
  sed -n "s/^ *$1: \"\(.*\)\".*/\1/p" "$here/../../../.github/workflows/formal-verification.yml" | head -1
}
if [ "$#" -ne 1 ] && [ "$#" -ne 3 ]; then
  echo "usage: build-tools.sh <tla2tools.jar to write> [<version> <commit>]" >&2
  exit 2
fi
version="${2:-$(pin TLA_TOOLS_VERSION)}"
commit="${3:-$(pin TLA_TOOLS_SHA)}"
if ! [[ "$version" =~ ^([0-9]{4})\.([0-9]{2})\.([0-9]{2})\.([0-9]{2})([0-9]{2})([0-9]{2})$ ]] \
   || ! [[ "$commit" =~ ^[0-9a-f]{40}$ ]]; then
  echo "no version YYYY.MM.DD.HHMMSS and 40-digit commit: \"$version\" \"$commit\"" >&2
  exit 2
fi
day="${version:0:4}-${version:5:2}-${version:8:2}"
time="${version:11:2}:${version:13:2}:${version:15:2}"
mkdir -p "$(dirname "$1")"
jar="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
java="${JAVA_HOME:+$JAVA_HOME/bin/}java"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fetch() { # Maven Central artifact of org.apache.ant, SHA-256
  curl -sS --proto '=https' --fail --location --retry 5 --retry-all-errors --retry-delay 10 -o "$work/$1.jar" \
    "https://repo1.maven.org/maven2/org/apache/ant/$1/1.10.18/$1-1.10.18.jar"
  echo "$2  $work/$1.jar" | sha256sum --check --strict --quiet
}
fetch ant a12d775f581ad87592b1b1c7ff6fa5bcf6bb784974b94c848b0695ae15765f46
fetch ant-launcher b96e61ec45a9cbb2cf8d009c47ca544b451f419df105195a919205af7af47aa2

git init -q "$work/src"
git -C "$work/src" fetch -q --depth 1 https://github.com/tlaplus/tlaplus.git "$commit"
git -C "$work/src" checkout -q --detach FETCH_HEAD
tools="$work/src/tlatools/org.lamport.tlatools"
# dist packs the (here empty) test classes too. Not the target "info": its jgit cannot read a
# shallow clone, so the revision is given; the time is the version's, not the build's, so TLC
# prints the pinned version.
mkdir -p "$tools/test-class"
if ! (cd "$tools" && "$java" -cp "$work/ant.jar:$work/ant-launcher.jar" org.apache.tools.ant.Main -q \
    -f customBuild.xml "-DISO8601=${day}T$time.0Z" "-DTODAY=$day" \
    "-Dgit.revision=$commit" "-Dgit.shortRevision=${commit:0:7}" compile dist) > "$work/build.log" 2>&1; then
  tail -40 "$work/build.log" >&2
  exit 1
fi
"$java" -cp "$tools/dist/tla2tools.jar" tlc2.TLC -h > "$work/help.log" 2>&1 || true
if ! grep -qF "Version $version" "$work/help.log"; then
  echo "the built TLC does not say it is version $version:" >&2
  head -5 "$work/help.log" >&2
  exit 1
fi
mv "$tools/dist/tla2tools.jar" "$jar"
echo "tla2tools $version (tlaplus ${commit:0:7}): $jar"
