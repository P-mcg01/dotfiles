#!/usr/bin/env bash
# shellcheck shell=bash

set -euo pipefail

SCRIPT_DIRECTORY="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIRECTORY
readonly DEFAULT_PACKAGES_FILE="$SCRIPT_DIRECTORY/../../home/.chezmoidata/packages.yaml"

# shellcheck disable=SC1091
source "$SCRIPT_DIRECTORY/../lib/packages.sh"

usage() {
  printf 'Usage: %s [--file <path>]\n' "${0##*/}"
  printf '\n'
  printf 'Installs packages declared in a chezmoi packages YAML file.\n'
  printf 'The file can also be set with the PACKAGES_FILE environment variable.\n'
}

packages_file="${PACKAGES_FILE:-}"

while (($# > 0)); do
  case "$1" in
    -f | --file)
      (($# >= 2)) || die "option $1 requires a path"
      packages_file="$2"
      shift 2
      ;;
    --file=*)
      packages_file="${1#*=}"
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

if [[ -z "$packages_file" ]]; then
  if [[ -n "${CHEZMOI_SOURCE_DIR:-}" ]]; then
    packages_file="$CHEZMOI_SOURCE_DIR/.chezmoidata/packages.yaml"
  else
    packages_file="$DEFAULT_PACKAGES_FILE"
  fi
fi

get_operating_system > /dev/null

family="$(get_distribution_family)"
yq_binary="$(ensure_yq)"
packages="$(read_packages "$yq_binary" "$packages_file" "$family")"

if [[ -z "$packages" ]]; then
  printf 'No packages to install for %s.\n' "$family"
  exit 0
fi

mapfile -t package_list <<< "$packages"
missing_packages="$(get_missing_packages "$family" "${package_list[@]}")"

if [[ -z "$missing_packages" ]]; then
  printf 'All packages are already installed for %s.\n' "$family"
  exit 0
fi

mapfile -t missing_package_list <<< "$missing_packages"
install_packages "$family" "${missing_package_list[@]}"

printf 'Installed packages for %s: %s\n' \
  "$family" "${missing_package_list[*]}"
