# shellcheck shell=bash

Describe 'is_package_installed()'
  Include scripts/lib/packages.sh

  Context 'with Debian'
    It 'returns true when dpkg reports the package as installed'
      dpkg-query() { printf 'install ok installed'; }
      When call is_package_installed debian git
      The status should equal 0
    End

    It 'returns false when dpkg does not report the package as installed'
      dpkg-query() { printf 'deinstall ok config-files'; }
      When call is_package_installed debian git
      The status should equal 1
    End

    It 'returns false when dpkg-query fails'
      dpkg-query() { return 1; }
      When call is_package_installed debian git
      The status should equal 1
    End
  End

  Context 'with Fedora'
    It 'returns true when rpm finds the package'
      rpm() { return 0; }
      When call is_package_installed fedora git
      The status should equal 0
    End

    It 'returns false when rpm does not find the package'
      rpm() { return 1; }
      When call is_package_installed fedora git
      The status should equal 1
    End
  End

  Context 'with an unsupported family'
    It 'prints an error and returns 1'
      When call is_package_installed arch git
      The stderr should include "unsupported package family: arch"
      The status should equal 1
    End
  End
End
