# shellcheck shell=bash

Describe 'run_before_00-install-packages.sh'

  WRAPPER="home/.chezmoiscripts/run_before_00-install-packages.sh"

  setup() {
    SANDBOX="$(mktemp -d)"
    CALL_LOG="$SANDBOX/calls.log"
    mkdir -p "$SANDBOX/tree/scripts/setup"
    printf '%s\n' \
      '#!/bin/sh' \
      'printf "%s\n" "$*" > "$CALL_LOG"' \
      > "$SANDBOX/tree/scripts/setup/install-packages.sh"
    chmod +x "$SANDBOX/tree/scripts/setup/install-packages.sh"
  }

  cleanup() {
    rm -rf "$SANDBOX"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'with CHEZMOI_WORKING_TREE'
    It 'executes the setup script from the working tree'
      export CHEZMOI_WORKING_TREE="$SANDBOX/tree"
      export CALL_LOG
      When run script "$WRAPPER" --file custom.yaml
      The status should be success
      The contents of file "$CALL_LOG" should equal "--file custom.yaml"
    End
  End

  Context 'without CHEZMOI_WORKING_TREE'
    It 'derives the working tree from the script location'
      unset CHEZMOI_WORKING_TREE
      export CALL_LOG
      mkdir -p "$SANDBOX/tree/home/.chezmoiscripts"
      cp "$WRAPPER" "$SANDBOX/tree/home/.chezmoiscripts/"
      When run script "$SANDBOX/tree/home/.chezmoiscripts/run_before_00-install-packages.sh"
      The status should be success
      The contents of file "$CALL_LOG" should equal ""
    End
  End
End
