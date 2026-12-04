# shellcheck shell=bash

Describe 'install_packages()'
  Include scripts/lib/packages.sh

  setup() {
    SANDBOX="$(mktemp -d)"
    CALL_LOG="$SANDBOX/calls.log"
    : > "$CALL_LOG"
  }

  cleanup() {
    rm -rf "$SANDBOX"
  }

  require_command() {
    printf 'require_command %s\n' "$*" >> "$CALL_LOG"
    [[ "${MOCK_REQUIRE_FAIL:-0}" != "1" ]]
  }

  apt_lists_are_fresh() {
    [[ "${MOCK_APT_FRESH:-0}" == "1" ]]
  }

  run_as_root() {
    printf 'run_as_root %s\n' "$*" >> "$CALL_LOG"

    case "$*" in
      *"apt-get update"*)
        [[ "${MOCK_UPDATE_FAIL:-0}" != "1" ]]
        ;;
      *"apt-get install"*)
        [[ "${MOCK_INSTALL_FAIL:-0}" != "1" ]]
        ;;
      *"dnf install"*)
        [[ "${MOCK_DNF_FAIL:-0}" != "1" ]]
        ;;
      *)
        return 0
        ;;
    esac
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'with no packages'
    It 'does nothing'
      When call install_packages debian
      The status should equal 0
      The contents of file "$CALL_LOG" should equal ""
    End
  End

  Context 'with Debian'
    It 'installs packages without updating fresh lists'
      export MOCK_APT_FRESH=1
      When call install_packages debian git curl
      The status should equal 0
      The contents of file "$CALL_LOG" should not include "apt-get update"
      The contents of file "$CALL_LOG" should include \
        "require_command apt-get dpkg-query"
      The contents of file "$CALL_LOG" should include \
        "DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends git curl"
    End

    It 'updates stale package lists before installing'
      export MOCK_APT_FRESH=0
      When call install_packages debian git
      The status should equal 0
      The contents of file "$CALL_LOG" should include "apt-get update"
      The contents of file "$CALL_LOG" should include "apt-get install"
    End

    It 'fails when package lists cannot be updated'
      export MOCK_UPDATE_FAIL=1
      When call install_packages debian git
      The stderr should include "apt-get update failed with exit status 1"
      The status should equal 1
      The contents of file "$CALL_LOG" should not include "apt-get install"
    End

    It 'fails when installation fails'
      export MOCK_APT_FRESH=1
      export MOCK_INSTALL_FAIL=1
      When call install_packages debian git
      The stderr should include "apt-get install failed with exit status 1"
      The status should equal 1
    End

    It 'fails when required commands are missing'
      export MOCK_REQUIRE_FAIL=1
      When call install_packages debian git
      The status should equal 1
      The contents of file "$CALL_LOG" should not include "run_as_root"
    End
  End

  Context 'with Fedora'
    It 'installs packages with dnf'
      When call install_packages fedora git make
      The status should equal 0
      The contents of file "$CALL_LOG" should include "require_command dnf rpm"
      The contents of file "$CALL_LOG" should include \
        "run_as_root dnf install -y git make"
    End

    It 'fails when dnf fails'
      export MOCK_DNF_FAIL=1
      When call install_packages fedora git
      The stderr should include "dnf install failed with exit status 1"
      The status should equal 1
    End
  End

  Context 'with an unsupported family'
    It 'prints an error and returns 1'
      When call install_packages arch git
      The stderr should include "unsupported package family: arch"
      The status should equal 1
    End
  End
End
