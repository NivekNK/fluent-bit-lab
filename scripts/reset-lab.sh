#!/bin/sh
set -eu

docker compose down -v --remove-orphans

find tmp -type f ! -name .gitkeep -delete 2>/dev/null || true

echo "Lab stopped. Docker volumes and tmp files were cleaned."
