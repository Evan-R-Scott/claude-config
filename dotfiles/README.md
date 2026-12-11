# Shell and terminal setup

Read this to install or change the zsh and WezTerm config in `dotfiles/`. It is separate from the Claude Code install (`install.sh`).

## Install

Needs `git`. Linux and WSL are supported, macOS is untested; native Windows is not (run it from WSL).

```
cd ~/claude-config && ./install-dotfiles.sh
```

- `--dry-run` prints what would change. `--no-deps` skips cloning oh-my-zsh and its plugins.
- `~/.zshrc` is a symlink into this repo, so `git pull` updates it. Edit `dotfiles/zshrc`, not `~/.zshrc`.
- WezTerm config: a symlink to `~/.config/wezterm/wezterm.lua`. On WSL, WezTerm runs on Windows and reads `%USERPROFILE%\.wezterm.lua`, so the script copies the file there. Re-run the script after a pull to refresh it.
- Existing files are backed up to `~/.dotfiles-backups/` and the path is printed.
- Not installed for you: zsh, bat and the WezTerm app itself (the script prints the package command), and your login shell (it prints the `chsh` command).

## Keeping credentials out

- Put tokens and passwords in `~/.zshrc.secrets` (untracked, mode 600; one `export NAME=value` per line). `dotfiles/zshrc` sources it for interactive shells only, and its `claude()` function starts Claude Code without those variables when you type `claude` in an interactive zsh, so its shell commands and MCP servers never see them. It does not cover `command claude` (use it when a session needs a secret), `nohup claude`, `env claude`, tmux or script launches, or a model that runs `zsh -ic env`; only the sandbox closes the last one.
- Put other per-machine settings (hosts, user names, paths) in `~/.zshrc.local`. The installer creates it (mode 600), and both `dotfiles/zshrc` and `dotfiles/zshenv` source it, so non-interactive shells see it too. Keep it to `export` lines. Every command Claude runs sees this file's variables, so keep tokens out of it where you can: use `/login` for Claude itself and a tool's own stored login (for example `acli`'s) instead of exporting a token. Everything else secret goes in `~/.zshrc.secrets`.
- `./install-dotfiles.sh --scan` checks `dotfiles/` for key and token patterns, private keys and URLs with embedded passwords, and warns about hardcoded home paths. The installer refuses to run if it finds anything.
- `./install-dotfiles.sh --hook` installs a pre-commit hook that runs the scan. Run it once per clone.
- The scan is pattern-based, so skim a diff before pushing. If a secret was ever committed, rotate it; deleting the file does not remove it from history.

## Portability notes

- The `wez` function in the zshrc only exists on WSL.
- WezTerm uses the default WSL distro (`wsl --set-default <name>`) when on Windows, and the native shell elsewhere.
