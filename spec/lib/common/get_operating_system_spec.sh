# shellcheck shell=bash

Describe 'get_operating_system()'
  Include scripts/lib/common.sh

  setup() {
    unset CHEZMOI_OS CHEZMOI_KERNEL_OSTYPE
  }

  BeforeEach 'setup'

  Context 'with a chezmoi operating system'
    It 'uses CHEZMOI_OS'
      CHEZMOI_OS=linux
      When call get_operating_system
      The stdout should equal "linux"
      The status should equal 0
    End
  End

  Context 'with a chezmoi kernel type'
    It 'uses CHEZMOI_KERNEL_OSTYPE'
      CHEZMOI_KERNEL_OSTYPE=Linux
      When call get_operating_system
      The stdout should equal "linux"
      The status should equal 0
    End
  End

  Context 'without chezmoi variables'
    It 'falls back to uname'
      uname() { printf 'Linux\n'; }
      When call get_operating_system
      The stdout should equal "linux"
      The status should equal 0
    End
  End

  Context 'with an unsupported system'
    It 'prints an error and returns 1'
      CHEZMOI_OS=darwin
      When call get_operating_system
      The stderr should include "unsupported operating system: darwin"
      The status should equal 1
    End
  End
End
