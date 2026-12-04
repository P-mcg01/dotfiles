# shellcheck shell=bash

Describe 'install-packages.sh'

  SCRIPT="scripts/setup/install-packages.sh"

  setup() {
    SANDBOX="$(command mktemp -d)"
    CALL_LOG="$SANDBOX/calls.log"
    : > "$CALL_LOG"

    unset CHEZMOI_SOURCE_DIR PACKAGES_FILE
    unset MOCK_OS_FAIL MOCK_DISTRO_FAIL MOCK_YQ_FAIL MOCK_READ_FAIL
    unset MOCK_MISSING_FAIL MOCK_INSTALL_FAIL
    unset MOCK_PACKAGES MOCK_MISSING
  }

  cleanup() {
    rm -rf "$SANDBOX"
  }

  source() {
    case "$1" in
      */lib/*.sh) return 0 ;;
      *) builtin source "$@" ;;
    esac
  }

  die() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
  }

  get_operating_system() {
    if [[ -n "${MOCK_OS_FAIL:-}" ]]; then
      printf 'unsupported operating system: darwin\n' >&2
      return 1
    fi
    printf 'linux\n'
  }

  get_distribution_family() {
    if [[ -n "${MOCK_DISTRO_FAIL:-}" ]]; then
      printf 'unsupported distribution: arch\n' >&2
      return 1
    fi
    printf 'debian\n'
  }

  ensure_yq() {
    if [[ -n "${MOCK_YQ_FAIL:-}" ]]; then
      printf 'could not download yq\n' >&2
      return 1
    fi
    printf '/fake/bin/yq\n'
  }

  read_packages() {
    printf 'read_packages %s %s\n' "$2" "$3" >> "$CALL_LOG"
    if [[ -n "${MOCK_READ_FAIL:-}" ]]; then
      return 1
    fi
    printf '%s\n' "${MOCK_PACKAGES:-}"
  }

  get_missing_packages() {
    printf 'get_missing_packages %s\n' "$*" >> "$CALL_LOG"
    if [[ -n "${MOCK_MISSING_FAIL:-}" ]]; then
      return 1
    fi
    printf '%s\n' "${MOCK_MISSING:-}"
  }

  install_packages() {
    printf 'install_packages %s\n' "$*" >> "$CALL_LOG"
    if [[ -n "${MOCK_INSTALL_FAIL:-}" ]]; then
      return 1
    fi
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Describe 'arguments'
    It 'prints usage with --help'
      When run source "$SCRIPT" --help
      The status should be success
      The output should include "Usage:"
    End

    It 'rejects unknown arguments'
      When run source "$SCRIPT" --unknown
      The status should be failure
      The stderr should include "unknown argument: --unknown"
    End

    It 'requires a path after --file'
      When run source "$SCRIPT" --file
      The status should be failure
      The stderr should include "option --file requires a path"
    End

    It 'accepts --file with a separate path'
      export MOCK_PACKAGES=git
      export MOCK_MISSING=git
      When run source "$SCRIPT" --file "$SANDBOX/custom.yaml"
      The status should be success
      The output should equal "Installed packages for debian: git"
      The contents of file "$CALL_LOG" should include \
        "read_packages $SANDBOX/custom.yaml debian"
    End

    It 'accepts --file with an inline path'
      export MOCK_PACKAGES=git
      export MOCK_MISSING=git
      When run source "$SCRIPT" --file="$SANDBOX/inline.yaml"
      The status should be success
      The output should equal "Installed packages for debian: git"
      The contents of file "$CALL_LOG" should include \
        "read_packages $SANDBOX/inline.yaml debian"
    End

    It 'uses PACKAGES_FILE when no argument is given'
      export PACKAGES_FILE="$SANDBOX/environment.yaml"
      export MOCK_PACKAGES=git
      export MOCK_MISSING=git
      When run source "$SCRIPT"
      The status should be success
      The output should equal "Installed packages for debian: git"
      The contents of file "$CALL_LOG" should include \
        "read_packages $SANDBOX/environment.yaml debian"
    End

    It 'uses CHEZMOI_SOURCE_DIR by default'
      export CHEZMOI_SOURCE_DIR="$SANDBOX/source"
      export MOCK_PACKAGES=git
      export MOCK_MISSING=git
      When run source "$SCRIPT"
      The status should be success
      The output should equal "Installed packages for debian: git"
      The contents of file "$CALL_LOG" should include \
        "read_packages $SANDBOX/source/.chezmoidata/packages.yaml debian"
    End

    It 'falls back to the repository packages file'
      export MOCK_PACKAGES=git
      export MOCK_MISSING=git
      When run source "$SCRIPT"
      The status should be success
      The output should equal "Installed packages for debian: git"
      The contents of file "$CALL_LOG" should include \
        "read_packages"
      The contents of file "$CALL_LOG" should include \
        "home/.chezmoidata/packages.yaml debian"
    End
  End

  Describe 'package handling'
    It 'reports when there are no packages'
      When run source "$SCRIPT"
      The status should be success
      The output should equal "No packages to install for debian."
      The contents of file "$CALL_LOG" should not include "install_packages"
    End

    It 'reports when all packages are installed'
      export MOCK_PACKAGES=$'git\ncurl'
      When run source "$SCRIPT"
      The status should be success
      The output should equal "All packages are already installed for debian."
      The contents of file "$CALL_LOG" should not include "install_packages"
    End

    It 'installs only missing packages'
      export MOCK_PACKAGES=$'git\ncurl'
      export MOCK_MISSING=$'git\ncurl'
      When run source "$SCRIPT"
      The status should be success
      The output should equal "Installed packages for debian: git curl"
      The contents of file "$CALL_LOG" should include \
        "get_missing_packages debian git curl"
      The contents of file "$CALL_LOG" should include \
        "install_packages debian git curl"
    End
  End

  Describe 'failures'
    It 'fails when the operating system is unsupported'
      export MOCK_OS_FAIL=1
      When run source "$SCRIPT"
      The status should be failure
      The stderr should include "unsupported operating system"
      The contents of file "$CALL_LOG" should not include "read_packages"
    End

    It 'fails when the distribution is unsupported'
      export MOCK_DISTRO_FAIL=1
      When run source "$SCRIPT"
      The status should be failure
      The stderr should include "unsupported distribution"
      The contents of file "$CALL_LOG" should not include "read_packages"
    End

    It 'fails when yq cannot be installed'
      export MOCK_YQ_FAIL=1
      When run source "$SCRIPT"
      The status should be failure
      The stderr should include "could not download yq"
      The contents of file "$CALL_LOG" should not include "read_packages"
    End

    It 'fails when packages cannot be read'
      export MOCK_READ_FAIL=1
      When run source "$SCRIPT"
      The status should be failure
      The contents of file "$CALL_LOG" should not include "install_packages"
    End

    It 'fails when missing packages cannot be determined'
      export MOCK_PACKAGES=git
      export MOCK_MISSING_FAIL=1
      When run source "$SCRIPT"
      The status should be failure
      The contents of file "$CALL_LOG" should not include "install_packages"
    End

    It 'fails when package installation fails'
      export MOCK_PACKAGES=git
      export MOCK_MISSING=git
      export MOCK_INSTALL_FAIL=1
      When run source "$SCRIPT"
      The status should be failure
      The contents of file "$CALL_LOG" should include "install_packages"
    End
  End
End
