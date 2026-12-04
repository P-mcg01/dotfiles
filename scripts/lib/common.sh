# shellcheck shell=bash

# @brief Prints an error message to stderr.
#
# @param $@ Error message to print. At least one argument is required.
# @return 1 Always.
fail() {
  if (($# == 0)); then
    printf 'fail() requires a message\n' >&2
    return 1
  fi

  printf '%s\n' "$*" >&2
  return 1
}

# @brief Prints an error message and exits with a failure status.
#
# @param $@ Error message to print.
die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

# @brief Checks that all required commands are available.
#
# @param $@ required_command Commands to check.
# At least one command is required.
#
# @return 0 If all commands are available.
# @return 1 1 If no commands are specified or
# any required command is not found.
require_command() {
  local required_command

  if (($# == 0)); then
    fail "at least one command is required"
    return 1
  fi

  for required_command in "$@"; do
    if ! command -v "$required_command" > /dev/null 2>&1; then
      fail "required command not found: $required_command"
      return 1
    fi
  done
}

# @brief Detects the Linux distribution from /etc/os-release.
#
# @param $1 os_release_file Path to os-release file (default: /etc/os-release)
# @return 0 On success.
# @return 1 If the distribution cannot be detected.
get_os_release() {
  local os_release_file="${1:-/etc/os-release}"

  if [[ ! -r "$os_release_file" ]]; then
    fail "os-release file is not readable: $os_release_file"
    return 1
  fi

  # shellcheck disable=SC1090
  source "$os_release_file"

  if [[ -z "${ID:-}" ]]; then
    fail "cannot detect the Linux distribution."
    return 1
  fi

  printf '%s\n' "$ID"
}

# @brief Reads a field from an os-release file.
#
# @param $1 field Field name to read.
# @param $2 os_release_file Path to os-release file (default: /etc/os-release)
# @return 0 On success.
# @return 1 If the file is not readable, the field is invalid, or it is empty.
get_os_release_field() {
  local field="${1:-}"
  local os_release_file="${2:-/etc/os-release}"
  local value

  if [[ -z "$field" ]]; then
    fail "os-release field is required."
    return 1
  fi

  if [[ ! "$field" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    fail "invalid os-release field: $field"
    return 1
  fi

  if [[ ! -r "$os_release_file" ]]; then
    fail "os-release file is not readable: $os_release_file"
    return 1
  fi

  value="$(
    # shellcheck disable=SC1090
    source "$os_release_file" > /dev/null 2>&1
    printf '%s' "${!field:-}"
  )"

  if [[ -z "$value" ]]; then
    fail "os-release field is empty: $field"
    return 1
  fi

  printf '%s\n' "$value"
}

# @brief Maps the detected distribution to a supported package family.
#
# @param $1 os_release_file Path to os-release file (default: /etc/os-release)
# @return 0 On success.
# @return 1 If the distribution is not supported.
get_distribution_family() {
  local os_release_file="${1:-${OS_RELEASE_FILE:-/etc/os-release}}"
  local distribution="${CHEZMOI_OS_RELEASE_ID:-}"
  local distribution_like="${CHEZMOI_OS_RELEASE_ID_LIKE:-}"
  local candidate

  if [[ -z "$distribution" ]]; then
    distribution="$(get_os_release "$os_release_file")" || return 1
  fi

  if [[ -z "$distribution_like" ]]; then
    distribution_like="$(
      get_os_release_field ID_LIKE "$os_release_file" 2> /dev/null || true
    )"
  fi

  for candidate in $distribution $distribution_like; do
    case "$candidate" in
      debian | ubuntu | linuxmint | pop | raspbian | kali | elementary | zorin | \
        neon | mx | devuan | deepin | pureos)
        printf 'debian\n'
        return 0
        ;;
      fedora | rhel | centos | rocky | almalinux | ol | nobara)
        printf 'fedora\n'
        return 0
        ;;
    esac
  done

  fail "unsupported distribution: $distribution${distribution_like:+ (ID_LIKE=$distribution_like)}"
  return 1
}

# @brief Returns the operating system name, prioritizing chezmoi variables.
#
# @return 0 On success.
# @return 1 If the operating system is not supported.
get_operating_system() {
  local operating_system="${CHEZMOI_OS:-${CHEZMOI_KERNEL_OSTYPE:-}}"

  if [[ -z "$operating_system" ]]; then
    operating_system="$(uname -s)"
  fi

  case "${operating_system,,}" in
    linux)
      printf 'linux\n'
      ;;
    *)
      fail "unsupported operating system: $operating_system"
      return 1
      ;;
  esac
}

# @brief Maps the system architecture to a supported architecture name.
#
# @param $1 arch Architecture string (default: output of uname -m)
# @return 0 On success.
# @return 1 If the architecture is unsupported.
get_architecture() {
  local architecture="${1:-$(uname -m)}"

  case "$architecture" in
    x86_64)
      printf '%s\n' "amd64"
      ;;
    aarch64 | arm64)
      printf '%s\n' "arm64"
      ;;
    armv7l | armv7)
      printf '%s\n' "armv7"
      ;;
    armv6l | armv6)
      printf '%s\n' "armv6"
      ;;
    *)
      fail "unsupported architecture: $architecture"
      return 1
      ;;
  esac
}

# @brief Returns whether the current user is root.
#
# @return 0 If the current user is root.
# @return 1 Otherwise.
is_root() {
  ((EUID == 0))
}

# @brief Runs a command with root privileges.
#
# @param $@ Command and arguments to execute.
#
# @return 0 If the command succeeds.
# @return non-zero If the command fails, sudo is unavailable,
#         or the script is already running as root.
run_as_root() {
  (($# > 0)) || {
    fail "run_as_root requires a command."
    return 1
  }

  is_root && {
    fail "run_as_root must not be called as root."
    return 1
  }

  require_command sudo || return 1
  sudo "$@"
}
