#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
mode=${1:---run}
case "$mode" in
    --run|--build|--test) ;;
    *) echo "Usage: $0 [--run|--build|--test]" >&2; exit 2 ;;
esac
if (( $# > 1 )); then echo "Expected at most one mode" >&2; exit 2; fi

build=(swift build --product display-prototype)
if command -v xcsift >/dev/null 2>&1; then
    "${build[@]}" 2>&1 | xcsift -f toon
else
    "${build[@]}"
fi

app="$PWD/.build/Mac Extend.app"
contents="$app/Contents"
name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' macOS/Info.plist)
bin_dir=$(swift build --show-bin-path)
mkdir -p "$contents/MacOS" "$contents/Resources"
cp -f "$bin_dir/display-prototype" "$contents/MacOS/$name.new"
mv -f "$contents/MacOS/$name.new" "$contents/MacOS/$name"
cp macOS/Info.plist "$contents/"
cp macOS/AppIcon.icns "$contents/Resources/"
codesign --force --sign - "$app"

case "$mode" in
    --build) echo "Built $app" ;;
    --test) "$contents/MacOS/$name" --check-app-ui ;;
    --run)
        # Match the development GUI's full invocation, excluding diagnostic workers.
        while IFS= read -r pid; do
            kill "$pid"
            for ((i=0; i<50; i++)); do
                kill -0 "$pid" 2>/dev/null || break
                sleep 0.1
            done
            if kill -0 "$pid" 2>/dev/null; then
                echo "Mac Extend is still running (PID $pid)" >&2
                exit 1
            fi
        done < <(ps -axo pid=,command= | awk -v exe="$contents/MacOS/$name" '{pid=$1; sub(/^[[:space:]]*[0-9]+[[:space:]]+/, ""); if ($0 == exe) print pid}')
        open "$app"
        ;;
esac
