#!/bin/sh
set -eu

LINES="${1:-20}"

docker compose exec -T log-generator sh -lc '
    set -eu
    lines="$1"

    for file in /var/log/lab-output/processed.jsonl /var/log/lab-output/alerts.jsonl; do
        printf "\n== %s ==\n" "$file"
        if [ -f "$file" ]; then
            tail -n "$lines" "$file"
        else
            echo "No output yet. Wait a few seconds or add a manual log."
        fi
    done
' sh "$LINES"
