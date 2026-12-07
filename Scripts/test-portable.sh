#!/usr/bin/env bash
# Portable regression suite: business rules, record integrity and the real Store, without Apple SDKs.
# Runs on macOS or Linux with a Swift 6 toolchain. This is not an iOS build; see HANDOFF.md.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc -swift-version 5 \
  Olympus/Models.swift Olympus/Plan.swift Olympus/Personalization.swift Olympus/Evidence.swift \
  Olympus/Experience.swift Olympus/ReleaseLogic.swift Olympus/PersonalRecipes.swift \
  Olympus/Integrity.swift Olympus/Persistence.swift Olympus/Store.swift Olympus/CoachActions.swift Olympus/RoutineImport.swift Olympus/Everyday.swift \
  Tests/*.swift -o "$tmp/olympus-tests"
"$tmp/olympus-tests"
swiftc -frontend -parse Olympus/*.swift CompanionWatch/*.swift LiveWorkout/*.swift
echo "Apple-target sources parse (syntax only)."
