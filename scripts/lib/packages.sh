# shellcheck shell=bash

# shellcheck disable=SC1091
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

# @brief Maps the architecture to the name used by yq release assets.
#
# @return 0 On success.
# @return 1 If the architecture is not supported.
get_yq_architecture() {
  local architecture="${CHEZMOI_ARCH:-}"

  if [[ -z "$architecture" ]]; then
    architecture="$(get_architecture)" || return 1
  fi

  case "$architecture" in
    amd64 | x86_64)
      printf 'amd64\n'
      ;;
    arm64 | aarch64 | arm64v8)
      printf 'arm64\n'
      ;;
    386 | i386 | i686)
      printf '386\n'
      ;;
    arm | armv6 | armv6l | armv7 | armv7l | arm32v6 | arm32v7)
      printf 'arm\n'
      ;;
    *)
      fail "unsupported architecture: $architecture"
      return 1
      ;;
  esac
}

# @brief Downloads a file using the first available downloader.
#
# @param $1 url URL to download.
# @param $2 destination Path where the downloaded file will be stored.
# @return 0 On success.
# @return non-zero If no downloader is available or the download fails.
download_file() {
  local url="$1"
  local destination="$2"

  if command -v curl > /dev/null 2>&1; then
    curl \
      --fail \
      --silent \
      --show-error \
      --location \
      --retry 3 \
      --connect-timeout 10 \
      --max-time 120 \
      --proto '=https' \
      --tlsv1.2 \
      --output "$destination" \
      "$url"
    return
  fi

  if command -v wget > /dev/null 2>&1; then
    wget \
      --quiet \
      --https-only \
      --timeout=30 \
      --tries=3 \
      --output-document="$destination" \
      "$url"
    return
  fi

  if command -v busybox > /dev/null 2>&1; then
    busybox wget --quiet --output-document="$destination" "$url"
    return
  fi

  fail "no downloader found (tried curl, wget, python3, busybox)"
}

# @brief Ensures yq is available, downloading it into the user directory.
#
# @param $1 install_dir Installation directory (default: $HOME/.local/bin)
# @return 0 On success and prints the yq path.
# @return non-zero If yq cannot be installed.
ensure_yq() {
  local install_dir="${1:-${YQ_INSTALL_DIR:-$HOME/.local/bin}}"
  local yq_path="$install_dir/yq"
  local architecture
  local url
  local temporary_directory

  if [[ -x "$yq_path" ]] && "$yq_path" --version > /dev/null 2>&1; then
    printf '%s\n' "$yq_path"
    return 0
  fi

  architecture="$(get_yq_architecture)" || return 1
  url="https://github.com/mikefarah/yq/releases/latest/download/yq_linux_${architecture}"

  temporary_directory="$(mktemp -d)" || {
    fail "could not create a temporary directory"
    return 1
  }

  if ! download_file "$url" "$temporary_directory/yq"; then
    rm -rf "$temporary_directory"
    fail "could not download yq from $url"
    return 1
  fi

  chmod +x "$temporary_directory/yq" || {
    rm -rf "$temporary_directory"
    fail "could not make the downloaded yq binary executable"
    return 1
  }

  if ! "$temporary_directory/yq" --version > /dev/null 2>&1; then
    rm -rf "$temporary_directory"
    fail "the downloaded yq binary cannot be executed"
    return 1
  fi

  mkdir -p "$install_dir" || {
    rm -rf "$temporary_directory"
    fail "could not create the yq installation directory: $install_dir"
    return 1
  }

  mv "$temporary_directory/yq" "$yq_path" || {
    rm -rf "$temporary_directory"
    fail "could not install yq to $yq_path"
    return 1
  }

  rm -rf "$temporary_directory"
  printf '%s\n' "$yq_path"
}

# @brief Reads common and distribution-specific packages from a YAML file.
#
# @param $1 yq_binary Path to the yq binary.
# @param $2 packages_file Path to the packages YAML file.
# @param $3 family Package family (debian or fedora).
# @return 0 On success and prints the deduplicated package list.
# @return non-zero If the file is not readable or is not valid YAML.
read_packages() {
  local yq_binary="$1"
  local packages_file="$2"
  local family="$3"
  local common_packages
  local distribution_packages

  if [[ ! -f "$packages_file" || ! -r "$packages_file" ]]; then
    fail "packages file is not readable: $packages_file"
    return 1
  fi

  if ! "$yq_binary" eval '.' "$packages_file" > /dev/null 2>&1; then
    fail "invalid YAML in packages file: $packages_file"
    return 1
  fi

  common_packages="$("$yq_binary" eval '.packages.common[]?' "$packages_file")" || {
    fail "could not read common packages from: $packages_file"
    return 1
  }

  distribution_packages="$(
    "$yq_binary" eval ".packages.\"${family}\"[]?" "$packages_file"
  )" || {
    fail "could not read ${family} packages from: $packages_file"
    return 1
  }

  printf '%s\n%s\n' "$common_packages" "$distribution_packages" \
    | awk 'NF && !seen[$0]++'
}

# @brief Checks whether a package is installed.
#
# @param $1 family Package family (debian or fedora).
# @param $2 package Package name.
# @return 0 If the package is installed.
# @return 1 Otherwise.
is_package_installed() {
  local family="$1"
  local package="$2"

  case "$family" in
    debian)
      [[ "$(dpkg-query -W -f='${Status}' "$package" 2> /dev/null || true)" == "install ok installed" ]]
      ;;
    fedora)
      rpm -q --quiet "$package" > /dev/null 2>&1
      ;;
    *)
      fail "unsupported package family: $family"
      return 1
      ;;
  esac
}

# @brief Returns the packages that are not installed yet.
#
# @param $1 family Package family (debian or fedora).
# @param $@ packages Package names to check.
# @return 0 On success and prints the missing package names.
get_missing_packages() {
  local family="$1"
  shift

  local package
  for package in "$@"; do
    if ! is_package_installed "$family" "$package"; then
      printf '%s\n' "$package"
    fi
  done
}

# @brief Checks whether the apt package lists are recent enough.
#
# @param $1 lists_directory Path to apt lists (default: /var/lib/apt/lists).
# @return 0 If a recent package index exists.
# @return 1 Otherwise.
apt_lists_are_fresh() {
  local lists_directory="${1:-${APT_LISTS_DIR:-/var/lib/apt/lists}}"

  [[ -d "$lists_directory" ]] || return 1

  [[ -n "$(
    find "$lists_directory" \
      -maxdepth 1 \
      -type f \
      -name '*_Packages*' \
      -newermt '1 day ago' \
      -print \
      -quit 2> /dev/null
  )" ]]
}

# @brief Installs packages using the appropriate package manager.
#
# @param $1 family Package family (debian or fedora).
# @param $@ packages Package names to install.
# @return 0 On success.
# @return non-zero If the package manager fails.
install_packages() {
  local family="$1"
  shift
  local status

  (($# > 0)) || return 0

  case "$family" in
    debian)
      require_command apt-get dpkg-query || return 1

      if ! apt_lists_are_fresh; then
        run_as_root env DEBIAN_FRONTEND=noninteractive apt-get update || {
          status=$?
          fail "apt-get update failed with exit status $status"
          return 1
        }
      fi

      run_as_root env DEBIAN_FRONTEND=noninteractive \
        apt-get install -y --no-install-recommends "$@" || {
          status=$?
          fail "apt-get install failed with exit status $status"
          return 1
        }
      ;;
    fedora)
      require_command dnf rpm || return 1

      run_as_root dnf install -y "$@" || {
        status=$?
        fail "dnf install failed with exit status $status"
        return 1
      }
      ;;
    *)
      fail "unsupported package family: $family"
      return 1
      ;;
  esac
}
