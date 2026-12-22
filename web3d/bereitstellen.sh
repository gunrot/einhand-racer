#!/bin/sh
# Stellt die Web-App zusammen: bereitstellen.sh <Zielordner> <Version>
set -e
ziel=$1; version=${2:-$(date +%s)}; quelle=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$ziel"; cd "$quelle"
cp -r index.html manifest.webmanifest CREDITS.txt js tex audio fonts icons vendor "$ziel"/
cd "$ziel"
liste=$(find . -type f ! -name sw.js | sed "s#^\./##" | sort | sed "s#.*#'&'#" | paste -sd, -)
sed "s#VERSION = 'dev', FILES = \[\]#VERSION = '$version', FILES = ['./',$liste]#" "$quelle/sw.js" > sw.js
grep -q "VERSION = '$version'" sw.js
