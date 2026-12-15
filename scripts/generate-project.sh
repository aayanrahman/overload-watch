#!/usr/bin/env bash
set -euo pipefail

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "error: xcodegen is not installed. Install it via Homebrew:" >&2
  echo "  brew install xcodegen" >&2
  exit 1
fi

xcodegen generate --spec project.yml
echo "Generated Overload.xcodeproj successfully. Open it with: open Overload.xcodeproj"
