# shellcheck shell=bash

Describe 'download_file()'
  Include scripts/lib/packages.sh

  setup() {
    SANDBOX="$(mktemp -d)"
    BIN_DIR="$SANDBOX/bin"
    DESTINATION="$SANDBOX/download"
    ORIGINAL_PATH="$PATH"
    mkdir -p "$BIN_DIR"
  }

  cleanup() {
    PATH="$ORIGINAL_PATH"
    rm -rf "$SANDBOX"
  }

  write_fake_curl() {
    printf '%s\n' \
      '#!/bin/sh' \
      'while [ "$#" -gt 0 ]; do' \
      '  case "$1" in' \
      '    --output) destination="$2"; shift 2 ;;' \
      '    *) shift ;;' \
      '  esac' \
      'done' \
      'printf downloaded > "$destination"' \
      > "$BIN_DIR/curl"
    chmod +x "$BIN_DIR/curl"
  }

  write_fake_wget() {
    printf '%s\n' \
      '#!/bin/sh' \
      'while [ "$#" -gt 0 ]; do' \
      '  case "$1" in' \
      '    --output-document=*) destination="${1#*=}"; shift ;;' \
      '    *) shift ;;' \
      '  esac' \
      'done' \
      'printf downloaded > "$destination"' \
      > "$BIN_DIR/wget"
    chmod +x "$BIN_DIR/wget"
  }

  write_fake_busybox() {
    printf '%s\n' \
      '#!/bin/sh' \
      'while [ "$#" -gt 0 ]; do' \
      '  case "$1" in' \
      '    --output-document=*) destination="${1#*=}"; shift ;;' \
      '    *) shift ;;' \
      '  esac' \
      'done' \
      'printf downloaded > "$destination"' \
      > "$BIN_DIR/busybox"
    chmod +x "$BIN_DIR/busybox"
  }

  BeforeEach 'setup'
  AfterEach 'cleanup'

  Context 'when curl is available'
    It 'downloads with curl'
      write_fake_curl
      PATH="$BIN_DIR"
      When call download_file "https://example.test/file" "$DESTINATION"
      The status should equal 0
      The contents of file "$DESTINATION" should equal "downloaded"
    End
  End

  Context 'when only wget is available'
    It 'downloads with wget'
      write_fake_wget
      PATH="$BIN_DIR"
      When call download_file "https://example.test/file" "$DESTINATION"
      The status should equal 0
      The contents of file "$DESTINATION" should equal "downloaded"
    End
  End

  Context 'when only busybox is available'
    It 'downloads with busybox wget'
      write_fake_busybox
      PATH="$BIN_DIR"
      When call download_file "https://example.test/file" "$DESTINATION"
      The status should equal 0
      The contents of file "$DESTINATION" should equal "downloaded"
    End
  End

  Context 'when no downloader is available'
    It 'prints an error and returns 1'
      PATH="$BIN_DIR"
      When call download_file "https://example.test/file" "$DESTINATION"
      The stderr should include "no downloader found"
      The status should equal 1
    End
  End

  Context 'when the downloader fails'
    It 'propagates the exit status'
      write_fake_curl
      printf '%s\n' '#!/bin/sh' 'exit 22' > "$BIN_DIR/curl"
      chmod +x "$BIN_DIR/curl"
      PATH="$BIN_DIR"
      When call download_file "https://example.test/file" "$DESTINATION"
      The status should equal 22
    End
  End
End
