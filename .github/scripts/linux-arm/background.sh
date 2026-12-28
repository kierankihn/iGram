#!/bin/bash
set -euo pipefail

ACTION="${1:?pass start or wait}"
NAME="${2:?pass a task name}"
shift 2
TASKS="${RUNNER_TEMP:?}/background"
LOG="$TASKS/$NAME.log"
STATUS="$TASKS/$NAME.status"

case "$ACTION" in
    start)
        mkdir -p "$TASKS"
        rm -f "$STATUS"
        setsid nohup bash -c '
            started="$SECONDS"
            result=0
            "${@:2}" || result=$?
            echo "$result $((SECONDS - started))" > "$1.new"
            mv "$1.new" "$1"
        ' background "$STATUS" "$@" > "$LOG" 2>&1 < /dev/null &
        echo "$!" > "$TASKS/$NAME.pid"
        ;;
    wait)
        read -r pid < "$TASKS/$NAME.pid"
        waited="$SECONDS"
        while [ ! -e "$STATUS" ] && kill -0 "$pid" 2>/dev/null; do
            sleep 0.5
        done
        if [ ! -e "$STATUS" ]; then
            tail -80 "$LOG"
            echo "::error::$NAME was stopped before it finished"
            exit 1
        fi
        read -r result duration < "$STATUS"
        echo "$NAME took ${duration}s, waited $((SECONDS - waited))s for it"
        if [ "$result" -ne 0 ]; then
            tail -80 "$LOG"
            echo "::error::$NAME failed with exit code $result"
            exit "$result"
        fi
        ;;
    *)
        echo "error: unknown action $ACTION" >&2
        exit 2
        ;;
esac
