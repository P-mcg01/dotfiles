# shellcheck shell=bash

Describe 'get_distribution_family()'
  Include scripts/lib/common.sh

  setup() {
    unset CHEZMOI_OS_RELEASE_ID CHEZMOI_OS_RELEASE_ID_LIKE
    OS_RELEASE_FILE="$(mktemp)"
    printf 'ID=unknown\n' > "$OS_RELEASE_FILE"
  }

  cleanup() {
    rm -f "$OS_RELEASE_FILE"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'with a Debian distribution'
    It 'detects Debian from the distribution ID'
      CHEZMOI_OS_RELEASE_ID=debian
      When call get_distribution_family "$OS_RELEASE_FILE"
      The stdout should equal "debian"
      The status should equal 0
    End

    It 'detects a Debian derivative from ID_LIKE'
      CHEZMOI_OS_RELEASE_ID=ubuntu
      CHEZMOI_OS_RELEASE_ID_LIKE=debian
      When call get_distribution_family "$OS_RELEASE_FILE"
      The stdout should equal "debian"
      The status should equal 0
    End
  End

  Context 'with a Fedora distribution'
    It 'detects Fedora from the distribution ID'
      CHEZMOI_OS_RELEASE_ID=fedora
      When call get_distribution_family "$OS_RELEASE_FILE"
      The stdout should equal "fedora"
      The status should equal 0
    End

    It 'detects a Fedora derivative from ID_LIKE'
      CHEZMOI_OS_RELEASE_ID=rhel
      CHEZMOI_OS_RELEASE_ID_LIKE="fedora"
      When call get_distribution_family "$OS_RELEASE_FILE"
      The stdout should equal "fedora"
      The status should equal 0
    End
  End

  Context 'without chezmoi variables'
    It 'reads the distribution from the os-release file'
      printf 'ID=linuxmint\nID_LIKE=ubuntu\n' > "$OS_RELEASE_FILE"
      When call get_distribution_family "$OS_RELEASE_FILE"
      The stdout should equal "debian"
      The status should equal 0
    End
  End

  Context 'with an unsupported distribution'
    It 'prints an error and returns 1'
      CHEZMOI_OS_RELEASE_ID=arch
      When call get_distribution_family "$OS_RELEASE_FILE"
      The stderr should include "unsupported distribution: arch"
      The status should equal 1
    End
  End

  Context 'when the os-release file cannot be read'
    It 'propagates the detection error'
      When call get_distribution_family "/nonexistent/os-release"
      The stderr should include "os-release file is not readable"
      The status should equal 1
    End
  End
End
