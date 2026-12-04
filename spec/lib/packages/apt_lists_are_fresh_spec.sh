# shellcheck shell=bash

Describe 'apt_lists_are_fresh()'
  Include scripts/lib/packages.sh

  setup() {
    LISTS_DIR="$(mktemp -d)"
  }

  cleanup() {
    rm -rf "$LISTS_DIR"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'with a recent package index'
    It 'returns true'
      touch -d '1 hour ago' "$LISTS_DIR/debian_Packages"
      When call apt_lists_are_fresh "$LISTS_DIR"
      The status should equal 0
    End
  End

  Context 'with only an old package index'
    It 'returns false'
      touch -d '2 days ago' "$LISTS_DIR/debian_Packages"
      When call apt_lists_are_fresh "$LISTS_DIR"
      The status should equal 1
    End
  End

  Context 'with no package index'
    It 'returns false'
      touch -d '1 hour ago' "$LISTS_DIR/other_file"
      When call apt_lists_are_fresh "$LISTS_DIR"
      The status should equal 1
    End
  End

  Context 'when the lists directory does not exist'
    It 'returns false'
      When call apt_lists_are_fresh "/nonexistent/apt/lists"
      The status should equal 1
    End
  End
End
