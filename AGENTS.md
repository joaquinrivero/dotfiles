# Dotfiles agent instructions

## What this is

macOS dotfiles managed with GNU Stow. Named packages mirror paths under `~`. `macos/` and `terminal/` are not Stow packages.

## Packages

Enabled: zsh, git, gh, misc, zed, pi, herdr, ghostty.
Optional macOS apps: aerospace, cursor, spicetify.

## First-time setup

When helping a user set up these dotfiles for the first time:

1. **Prerequisites** — Ensure Homebrew is installed. If not, guide them to install it.
2. **Run `./setup.sh`** — This installs stow, backs up conflicting files, and symlinks all packages.
3. **Git identity** — Run `./git/setup-identity.sh` to generate personal, Adobe enterprise (`adobe.inc`), and Adobe corp (`corp.inc`) `.inc` files and the commit template. `.gitconfig` routes by path: `~/src/adobe/enterprise/` → enterprise, `~/src/adobe/corp/` → corp, everything else → personal. The `.inc` files are gitignored; only `.example` templates are tracked.
4. **Local git identity** — If they only need a personal identity (no enterprise), set `[user] name` and `email` in `~/.gitconfig`.
5. **Private env** — Create `~/.env.private` for tokens and secrets (sourced by `.zshrc`, gitignored).
5b. **Agent skills**: `setup.sh` writes `~/.pi/agent/settings.json` from `pi/setup/`. Pi loads the skills from GitHub. Repo keys win on every run; packages merge, so local installs and checkouts of the same repo survive. It adds Adobe packages and the wiki/Jira credentials stub only on Adobe-managed Macs (`profiles status -type enrollment` shows `MDM enrollment: Yes`). A personal Mac with the Adobe Git identity stays personal. Fill the stub with `agentics-vault setup`, then `agentics-vault pull`. Put a new package in `base.json` if every machine should load it, or in `adobe.json` if it needs Adobe access. Check with `pi list`. Copilot and SLICC's Adobe provider have separate Pi logins and supply their own model lists.
5c. **publish-ip** (mini): `setup.sh` installs a LaunchAgent that posts the LAN IP to a secret gist, as `<name>.txt` (one file per host). Put the gist id in `~/.config/publish-ip.gist` and run `gh auth login` as `joaquinrivero`. The name is the machine's `LocalHostName` (`rivero-adobe-<machine>`, which is also its SSH alias); `~/.config/publish-ip.name` overrides it. Other machines read it with `host-ip <name>` (same gist id file); SSH uses `ProxyCommand nc $(host-ip %n) %p`.
5d. **GitHub accounts**: plain `gh` holds `joaquinrivero` (github.com) and `jrivero` (git.corp.adobe.com). The Adobe enterprise account lives in its own config: `gh-adobe auth login --hostname github.com --git-protocol ssh --skip-ssh-key` as `jrivero_adobe`, then use `gh-adobe` for `Adobe-*` and `OneAdobe/*`. Never add `jrivero_adobe` to plain `gh`: two accounts on one host need `gh auth switch`, which is global. Do not `gh auth logout` it from either config, since both share one keychain item.
6. **Shell plugins** — zsh-autosuggestions and zsh-syntax-highlighting are expected under `~/.oh-my-zsh/custom/plugins/`. Guide installation if missing.
7. **CLI tools** — `setup.sh` installs eza, bat, fzf, zoxide, and diffnav with Homebrew. On Linux it lists the missing ones for a manual install.

## Key conventions

- Identity files (`*.inc`, `adobe-commit-template.txt`) are generated, not tracked — use the `.example` files or `setup-identity.sh`.
- Secrets go in `~/.env.private`, never in tracked files.
- `~/.zshrc` and `~/.gitconfig` are untracked local files that load the tracked `~/.config/zsh/zshrc` and `~/.config/git/config`. Tools that write to them never dirty the repo.
- Stow global ignore (`.stow-global-ignore`) excludes README, LICENSE, setup scripts, and .DS_Store from symlinking.

## Stow commands

```bash
stow --no-folding -t ~ <package>      # symlink config files, not directories
stow -t ~ -D <package>                # remove symlinks
stow --no-folding -t ~ -R <package>   # re-stow after changes
```
