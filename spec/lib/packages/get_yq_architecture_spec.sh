# shellcheck shell=bash

Describe 'get_yq_architecture()'
  Include scripts/lib/packages.sh

  setup() {
    unset CHEZMOI_ARCH
  }

  BeforeEach 'setup'

  Context 'with chezmoi architectures'
    Parameters
      amd64 amd64
      x86_64 amd64
      arm64 arm64
      aarch64 arm64
      386 386
      i686 386
      arm arm
      armv7l arm
      armv6l arm
    End

    It 'maps $1 to $2'
      CHEZMOI_ARCH="$1"
      When call get_yq_architecture
      The stdout should equal "$2"
      The status should equal 0
    End
  End

  Context 'without CHEZMOI_ARCH'
    It 'falls back to get_architecture'
      get_architecture() { printf 'arm64\n'; }
      When call get_yq_architecture
      The stdout should equal "arm64"
      The status should equal 0
    End

    It 'propagates architecture detection failures'
      get_architecture() { return 1; }
      When call get_yq_architecture
      The status should equal 1
    End
  End

  Context 'with an unsupported architecture'
    It 'prints an error and returns 1'
      CHEZMOI_ARCH=riscv64
      When call get_yq_architecture
      The stderr should include "unsupported architecture: riscv64"
      The status should equal 1
    End
  End
End
