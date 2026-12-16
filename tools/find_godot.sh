#!/bin/bash
# Sourced by the macOS launcher and the test runner.
find_godot() {
    local candidate
    if [[ -n "${GODOT_BIN:-}" ]]; then
        if [[ -x "$GODOT_BIN" ]]; then
            return 0
        fi
        printf 'GODOT_BIN is not executable: %s\n' "$GODOT_BIN" >&2
        return 1
    fi

    for candidate in /Applications/Godot.app/Contents/MacOS/Godot \
        "$HOME/Applications/Godot.app/Contents/MacOS/Godot"; do
        if [[ -x "$candidate" ]]; then
            GODOT_BIN="$candidate"
            return 0
        fi
    done

    GODOT_BIN="$(command -v godot4 || command -v godot)" && return 0
    printf 'Install Godot 4.8 for Apple Silicon from https://godotengine.org/download/archive/4.8-stable/\n' >&2
    return 1
}
