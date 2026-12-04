# shellcheck shell=bash

Describe 'get_os_release_field()'
  Include scripts/lib/common.sh

  setup() {
    OS_RELEASE_FILE="$(mktemp)"
  }

  cleanup() {
    rm -f "$OS_RELEASE_FILE"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'with a valid field'
    It 'returns the field value'
      printf 'ID=fedora\nID_LIKE="rhel centos"\n' > "$OS_RELEASE_FILE"
      When call get_os_release_field ID_LIKE "$OS_RELEASE_FILE"
      The stdout should equal "rhel centos"
      The status should equal 0
    End
  End

  Context 'when the field does not exist'
    It 'prints an error and returns 1'
      printf 'ID=fedora\n' > "$OS_RELEASE_FILE"
      When call get_os_release_field ID_LIKE "$OS_RELEASE_FILE"
      The stderr should include "os-release field is empty: ID_LIKE"
      The status should equal 1
    End
  End

  Context 'when no field is provided'
    It 'prints an error and returns 1'
      When call get_os_release_field
      The stderr should include "os-release field is required"
      The status should equal 1
    End
  End

  Context 'when the field name is invalid'
    It 'prints an error and returns 1'
      When call get_os_release_field 'INVALID-FIELD' "$OS_RELEASE_FILE"
      The stderr should include "invalid os-release field: INVALID-FIELD"
      The status should equal 1
    End
  End

  Context 'when the file is not readable'
    It 'prints an error and returns 1'
      When call get_os_release_field ID "/nonexistent/os-release"
      The stderr should include "os-release file is not readable"
      The status should equal 1
    End
  End
End
