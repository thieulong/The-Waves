# M00.1 installation isolation

The Godot 4.8 app that M00 installed under Applications belonged to this project at install time and is owned by the current macOS account. The verified copy at `.local/engine/Godot.app` is now the default for the launcher and tests. The original app at `/Applications/Godot.app` occupies 129,784 KiB (~127 MiB). It remains in place pending explicit authorisation to remove it.

Setup verified publisher Team ID 6K46PWY5DM, the arm64 executable, version 4.8.stable.official.6b1d9928d and Gatekeeper notarisation. A fresh temporary checkout downloaded and checked the release SHA-256, removed the staged archive and passed a second idempotent setup. Headless validation and the existing graphical control tests passed with local Godot and Metal.

The adjacent self-contained marker moved editor data into the checkout. Godot's macOS runtime backend did not honour XDG for `user://` in validation. The exact Application Support folder contains shader caches, diagnostic artifacts and legacy logs. It is listed by the disk and uninstall tools with explicit opt-in to remove. New launcher and test logs use project-local paths. Shared editor caches, system tooling, and Apple-managed historical records are outside deletion scope. No global dependency was added.

Cleanup preview, generated file removal, refusal of a symlink target, dependency removal, and complete removal with uncommitted-change and local-commit warnings were tested on disposable fixtures, including a checkout name with spaces. The test preserved source in dependency-only mode and preserved an unrelated sibling through full removal. Cleanup of the live Application Support folder was left unexecuted.

The isolation audit measured approximately 130 MiB inside the checkout and 260 MiB total including the retained external app, runtime data and the M00 screenshot. Run `./tools/disk_usage.sh` for current amounts. See the [dependency register](../DEPENDENCIES.md) for paths and maintenance instructions.
