#!/usr/bin/env bash
# shellcheck shell=bash

set -euo pipefail

working_tree="${CHEZMOI_WORKING_TREE:-}"

if [[ -z "$working_tree" ]]; then
  script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  working_tree="$(cd -- "$script_directory/../.." && pwd)"
fi

exec "$working_tree/scripts/setup/install-packages.sh" "$@"
