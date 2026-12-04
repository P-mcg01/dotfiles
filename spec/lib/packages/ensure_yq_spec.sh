# shellcheck shell=bash

Describe 'ensure_yq()'
  Include scripts/lib/packages.sh

  setup() {
    SANDBOX="$(mktemp -d)"
    INSTALL_DIR="$SANDBOX/bin"
    mkdir -p "$INSTALL_DIR"
  }

  cleanup() {
    rm -rf "$SANDBOX"
  }

  write_executable() {
    local path="$1"
    local exit_code="${2:-0}"

    {
      printf '%s\n' '#!/bin/sh'
      printf 'exit %s\n' "$exit_code"
    } > "$path"
    chmod +x "$path"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'when yq is already installed'
    It 'returns the existing binary path'
      write_executable "$INSTALL_DIR/yq"
      When call ensure_yq "$INSTALL_DIR"
      The stdout should equal "$INSTALL_DIR/yq"
      The status should equal 0
    End
  End

  Context 'when yq is not installed'
    It 'downloads and installs the binary'
      printf '%s\n' '#!/bin/sh' 'exit 0' > "$SANDBOX/downloaded-yq"
      get_yq_architecture() { printf 'amd64\n'; }
      download_file() { cp "$SANDBOX/downloaded-yq" "$2"; }
      When call ensure_yq "$INSTALL_DIR"
      The stdout should equal "$INSTALL_DIR/yq"
      The path "$INSTALL_DIR/yq" should be executable
      The status should equal 0
    End

    It 'fails when the architecture is unsupported'
      get_yq_architecture() { return 1; }
      When call ensure_yq "$INSTALL_DIR"
      The status should equal 1
    End

    It 'fails when the temporary directory cannot be created'
      mktemp() { return 1; }
      get_yq_architecture() { printf 'amd64\n'; }
      When call ensure_yq "$INSTALL_DIR"
      The stderr should include "could not create a temporary directory"
      The status should equal 1
    End

    It 'fails when the download fails'
      get_yq_architecture() { printf 'amd64\n'; }
      download_file() { return 1; }
      When call ensure_yq "$INSTALL_DIR"
      The stderr should include "could not download yq from"
      The status should equal 1
    End

    It 'fails when the downloaded binary cannot run'
      get_yq_architecture() { printf 'amd64\n'; }
      download_file() {
        write_executable "$2" 1
      }
      When call ensure_yq "$INSTALL_DIR"
      The stderr should include "the downloaded yq binary cannot be executed"
      The status should equal 1
    End

    It 'fails when the installation directory cannot be created'
      printf 'not a directory\n' > "$SANDBOX/blocker"
      get_yq_architecture() { printf 'amd64\n'; }
      download_file() {
        write_executable "$2" 0
      }
      When call ensure_yq "$SANDBOX/blocker/bin"
      The stderr should include "could not create the yq installation directory"
      The status should equal 1
    End
  End
End
