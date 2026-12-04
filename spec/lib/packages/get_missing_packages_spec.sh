# shellcheck shell=bash

Describe 'get_missing_packages()'
  Include scripts/lib/packages.sh

  Context 'when all packages are installed'
    It 'prints nothing'
      is_package_installed() { return 0; }
      When call get_missing_packages debian git curl
      The stdout should equal ""
      The status should equal 0
    End
  End

  Context 'when some packages are missing'
    It 'prints only the missing packages'
      is_package_installed() { [[ "$2" == "curl" ]]; }
      When call get_missing_packages debian git curl lsd
      The line 1 of stdout should equal "git"
      The line 2 of stdout should equal "lsd"
      The lines of stdout should equal 2
      The status should equal 0
    End
  End

  Context 'when no packages are provided'
    It 'prints nothing'
      When call get_missing_packages debian
      The stdout should equal ""
      The status should equal 0
    End
  End
End
