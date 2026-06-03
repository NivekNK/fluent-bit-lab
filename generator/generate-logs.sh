#!/bin/sh
set -eu

LOG_DIR="${LAB_LOG_DIR:-/var/log/lab}"
INTERVAL="${LOG_INTERVAL_SECONDS:-2}"
AUTO_GENERATE_LOGS="${AUTO_GENERATE_LOGS:-false}"

mkdir -p "$LOG_DIR"
touch "$LOG_DIR/app.log" "$LOG_DIR/events.ndjson" "$LOG_DIR/manual.log" "$LOG_DIR/access.log"

case "$AUTO_GENERATE_LOGS" in
    1|true|TRUE|yes|YES|on|ON)
        echo "Automatic log generation enabled in $LOG_DIR every ${INTERVAL}s"
        ;;
    *)
        echo "Automatic log generation disabled. Waiting for manual logs in $LOG_DIR"
        while true; do
            sleep 3600
        done
        ;;
esac

i=0
while true; do
    i=$((i + 1))
    ts="$(date '+%Y-%m-%dT%H:%M:%S%z')"
    access_ts="$(date '+%d/%b/%Y:%H:%M:%S %z')"
    client_octet=$((i % 9 + 1))

    case "$((i % 6))" in
        0)
            level="critical"
            service="payments"
            user="hgarzo"
            route="/checkout"
            status="503"
            latency="1420"
            method="POST"
            message="payment database unavailable"
            ;;
        1)
            level="info"
            service="auth"
            user="nivek"
            route="/login"
            status="200"
            latency="45"
            method="POST"
            message="user login completed"
            ;;
        2)
            level="warn"
            service="catalog"
            user="system"
            route="/games"
            status="200"
            latency="680"
            method="GET"
            message="slow upstream response"
            ;;
        3)
            level="error"
            service="payments"
            user="api-client"
            route="/refunds"
            status="500"
            latency="910"
            method="POST"
            message="refund request failed"
            ;;
        4)
            level="info"
            service="health"
            user="monitor"
            route="/health"
            status="200"
            latency="12"
            method="GET"
            message="healthcheck ok"
            ;;
        *)
            level="debug"
            service="notifications"
            user="worker"
            route="/events"
            status="202"
            latency="120"
            method="POST"
            message="queued notification event"
            ;;
    esac

    trace_id="trace-$i"

    printf '%s level=%s service=%s user=%s trace_id=%s message="%s"\n' \
        "$ts" "$level" "$service" "$user" "$trace_id" "$message" >> "$LOG_DIR/app.log"

    printf '{"ts":"%s","level":"%s","service":"%s","user":"%s","route":"%s","status":%s,"latency_ms":%s,"trace_id":"%s","message":"%s"}\n' \
        "$ts" "$level" "$service" "$user" "$route" "$status" "$latency" "$trace_id" "$message" >> "$LOG_DIR/events.ndjson"

    printf '10.10.0.%s - - [%s] "%s %s HTTP/1.1" %s %s "-" "fluent-bit-lab"\n' \
        "$client_octet" "$access_ts" "$method" "$route" "$status" "$latency" >> "$LOG_DIR/access.log"

    sleep "$INTERVAL"
done
