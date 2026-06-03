#!/bin/sh
set -eu

LEVEL="${1:-info}"
SERVICE="${2:-manual}"
MESSAGE="${3:-manual event from add-log.sh}"
USER_NAME="${4:-lab-user}"
TRACE_ID="manual-$(date +%s)"
TS="$(date '+%Y-%m-%dT%H:%M:%S%z')"

docker compose exec -T log-generator sh -lc '
    set -eu
    ts="$1"
    level="$2"
    service="$3"
    user_name="$4"
    trace_id="$5"
    message="$6"
    dir="${LAB_LOG_DIR:-/var/log/lab}"

    mkdir -p "$dir"
    printf "%s level=%s service=%s user=%s trace_id=%s message=\"%s\"\n" \
        "$ts" "$level" "$service" "$user_name" "$trace_id" "$message" >> "$dir/manual.log"
' sh "$TS" "$LEVEL" "$SERVICE" "$USER_NAME" "$TRACE_ID" "$MESSAGE"

printf 'Manual log added: level=%s service=%s trace_id=%s message=%s\n' \
    "$LEVEL" "$SERVICE" "$TRACE_ID" "$MESSAGE"
