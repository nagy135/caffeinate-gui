#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/build/Caffeinate.app/Contents/MacOS/Caffeinate"
test -x "$app" || { echo "Run ./scripts/build.sh first" >&2; exit 1; }

# Give the test GUI and clients their own socket, apart from the installed app.
CFFIXED_USER_HOME="$(mktemp -d /tmp/caffeinate-test.XXXXXX)"
export CFFIXED_USER_HOME
cli="$CFFIXED_USER_HOME/caffeinate-gui"
ln -s "$app" "$cli"
cleanup() {
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; fi
    rm -rf "$CFFIXED_USER_HOME"
}
trap cleanup EXIT
start_gui() {
    "$app" &
    pid=$!
    for _ in {1..50}; do
        if [[ $("$cli" status) == unlimited ]]; then return; fi
        sleep 0.1
    done
    echo "GUI did not start" >&2
    exit 1
}

"$cli" | grep -q '^Usage:'
[[ $("$cli" status) == stopped ]]
if "$cli" set 1h 2>/dev/null; then exit 1; fi
start_gui
[[ $("$cli" set 3h) == *"(10800 seconds remaining)" ]]
[[ $("$cli" extend 30m) == *"(12600 seconds remaining)" ]]
for bad in 0s -1h 1d 999999999999999999999h; do
    if "$cli" set "$bad" 2>/dev/null; then exit 1; fi
done
[[ $("$cli" status) == timed* ]]
"$cli" set 1s
[[ $("$cli" unlimited) == unlimited ]]
sleep 1.2
[[ $("$cli" status) == unlimited ]]
if "$cli" extend 1h 2>/dev/null; then exit 1; fi
"$cli" set 1s
"$cli" extend 2s
sleep 1.2
[[ $("$cli" status) == timed* ]]
sleep 2
[[ $("$cli" status) == stopped ]]
wait "$pid"
pid=
start_gui
[[ $("$cli" quit) == quitting ]]
wait "$pid"
pid=
[[ $("$cli" status) == stopped ]]
echo "CLI tests passed"
