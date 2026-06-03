#!/bin/sh
set -eu

docker compose run --rm --no-deps fluent-bit --dry-run -c /fluent-bit/etc/fluent-bit.yaml
