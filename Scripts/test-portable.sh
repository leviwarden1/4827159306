#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc Olympus/Models.swift Olympus/Plan.swift Olympus/Personalization.swift Olympus/Evidence.swift Olympus/Experience.swift Olympus/ReleaseLogic.swift Olympus/PersonalRecipes.swift Tests/main.swift -o "$tmp/olympus-tests"
"$tmp/olympus-tests"
swiftc -frontend -parse Olympus/*.swift CompanionWatch/*.swift LiveWorkout/*.swift
