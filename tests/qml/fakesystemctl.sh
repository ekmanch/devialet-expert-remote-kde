#!/bin/sh
# Stands in for "systemctl --user" in the QML tests: is-enabled, enable and
# disable, with the state in a file of its own. REFUSE=1 makes a change fail,
# STATE=<word> fixes the answer.
state=${TMPDIR:?}/launch-at-login
case $1 in
is-enabled)
    answer=${STATE:-$(cat "$state" 2>/dev/null || echo enabled)}
    echo "$answer"
    [ "$answer" = enabled ]
    ;;
enable | disable)
    if [ -n "$REFUSE" ]; then
        echo "Access denied" >&2
        exit 1
    fi
    echo "${1}d" >"$state"
    ;;
esac
