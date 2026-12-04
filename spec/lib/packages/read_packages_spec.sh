# shellcheck shell=bash

Describe 'read_packages()'
  Include scripts/lib/packages.sh

  setup() {
    SANDBOX="$(mktemp -d)"
    PACKAGES_FILE="$SANDBOX/packages.yaml"
    FAKE_YQ="$SANDBOX/yq"
    printf 'packages: {}\n' > "$PACKAGES_FILE"

    {
      printf '%s\n' '#!/usr/bin/env bash' \
        'query="$2"' \
        'if [[ "$query" == "." ]]; then' \
        '  [[ "${FAKE_INVALID_YAML:-0}" != "1" ]]' \
        '  exit' \
        'fi' \
        'if [[ "$query" == ".packages.common[]?" ]]; then' \
        '  [[ "${FAKE_COMMON_FAIL:-0}" != "1" ]] || exit 1' \
        '  [[ -z "${FAKE_COMMON:-}" ]] || printf "%s\n" "$FAKE_COMMON"' \
        '  exit 0' \
        'fi' \
        'if [[ "$query" == ".packages.\"debian\"[]?" ]]; then' \
        '  [[ "${FAKE_DEBIAN_FAIL:-0}" != "1" ]] || exit 1' \
        '  [[ -z "${FAKE_DEBIAN:-}" ]] || printf "%s\n" "$FAKE_DEBIAN"' \
        '  exit 0' \
        'fi' \
        'exit 1'
    } > "$FAKE_YQ"
    chmod +x "$FAKE_YQ"
  }

  cleanup() {
    rm -rf "$SANDBOX"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'with common and distribution packages'
    It 'combines the lists and removes duplicates'
      export FAKE_COMMON=$'git\nlsd\ngit'
      export FAKE_DEBIAN=$'lsd\ncurl\n'
      When call read_packages "$FAKE_YQ" "$PACKAGES_FILE" debian
      The line 1 of stdout should equal "git"
      The line 2 of stdout should equal "lsd"
      The line 3 of stdout should equal "curl"
      The lines of stdout should equal 3
      The status should equal 0
    End
  End

  Context 'with empty lists'
    It 'prints nothing'
      When call read_packages "$FAKE_YQ" "$PACKAGES_FILE" debian
      The stdout should equal ""
      The status should equal 0
    End
  End

  Context 'when the file is not readable'
    It 'prints an error and returns 1'
      When call read_packages "$FAKE_YQ" "/nonexistent/packages.yaml" debian
      The stderr should include "packages file is not readable"
      The status should equal 1
    End
  End

  Context 'when the YAML is invalid'
    It 'prints an error and returns 1'
      export FAKE_INVALID_YAML=1
      When call read_packages "$FAKE_YQ" "$PACKAGES_FILE" debian
      The stderr should include "invalid YAML in packages file"
      The status should equal 1
    End
  End

  Context 'when common packages cannot be read'
    It 'prints an error and returns 1'
      export FAKE_COMMON_FAIL=1
      When call read_packages "$FAKE_YQ" "$PACKAGES_FILE" debian
      The stderr should include "could not read common packages"
      The status should equal 1
    End
  End

  Context 'when distribution packages cannot be read'
    It 'prints an error and returns 1'
      export FAKE_DEBIAN_FAIL=1
      When call read_packages "$FAKE_YQ" "$PACKAGES_FILE" debian
      The stderr should include "could not read debian packages"
      The status should equal 1
    End
  End
End
