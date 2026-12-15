# Pixiekat's Dotfiles

Just my general dotfiles for personal use; feel free to clone and modify as you wish. :)

Everything here works in both **zsh** (my daily shell, with Oh My Zsh) and **bash**, and `~/.profile` stays plain POSIX `sh` so it's safe at graphical login.

## Installing

```sh
git clone <this repo> ~/webdev/projects/codeberg/pixiekat/dotfiles
cd ~/webdev/projects/codeberg/pixiekat/dotfiles
bin/install-dotfiles.sh --dry-run   # see what it would do first
bin/install-dotfiles.sh
```

The installer symlinks each file in its list into `$HOME`, backing up anything it replaces into `~/.dotfiles_backup/<timestamp>/`. Run it again any time; already-linked files are skipped. Once it's set up, `pixiekat-dotfiles-link` does the same from anywhere.

### dotfiles-private

Personal bits (git name/email, ssh hosts, Claude context) live in a separate, private repo cloned **next to** this one:

```
pixiekat/
├── dotfiles/           <- this repo (public)
└── dotfiles-private/   <- found automatically as <this repo>-private
```

If it's there, the installer links its files too (a file in the private repo wins over one with the same name here). If not, everything still works without it. To keep it somewhere else, set `DOTFILES_PRIVATE_DIR`.

## Shell profiles

`~/.zshrc` picks a "profile" from Konsole's `TERM_PROFILE`, or from the hostname on headless boxes:

| Profile | File | For |
|---|---|---|
| (always) | `.config/zsh/profiles/default.zsh` | shared baseline |
| `work` | `.config/zsh/profiles/work.zsh` | work machines and servers |
| `katy` | `.config/zsh/profiles/personal.zsh` | home machines |

Startup messages are hidden; run `DOTFILES_DEBUG=1 zsh` to see which profile and theme were picked.

## Handy commands

- `git feat add the thing` → `feat: add the thing` (also `fix`, `docs`, `chore`...; see `git cc --help`)
- `pixiekat-dc --help`: up/down/update/tail-logs for the docker stacks on this machine
- `bin/lint`: syntax-check every shell file (dash, bash, zsh, and shellcheck if installed)

## Firefox

`firefox/policies.json` is included to set some sensible search and privacy defaults, which are deliberately not included in the linking script. You can run `bin/pixiekat-dotfiles-restore-firefox-policies.sh` to symlink it using sudo. I use firefox-nightly, so the path is hardlinked; edit it as you wish.

`.config/mozilla/firefox/user.js` has custom user prefs, which can be symlinked into whatever profile you have. Deliberately not included in the linking script either, you just need to symlink once.
