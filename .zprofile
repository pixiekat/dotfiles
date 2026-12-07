# ~/.zprofile -- read by LOGIN zsh shells (ssh, tty), before ~/.zshrc.
#
# Sources ~/.profile EARLY so PATH (~/.local/bin, composer, cargo, nvm's
# node...) is ready before ~/.zshrc's profile fragments test for tools
# with _has. Without this, an ssh login to a server would find e.g. no
# composer/acli yet, and quietly skip their aliases.
#
# ...but ENVIRONMENT ONLY. _PROFILE_ENV_ONLY tells ~/.profile to skip
# loading .aliases/.functions: ~/.zshrc sources ~/.profile again later,
# AFTER Oh My Zsh, so your aliases override omz's. Loading them here too
# just read every file twice.
#
# changelog:
#   - changed: env-only (see above) to stop the double alias/function load.
_PROFILE_ENV_ONLY=1
[[ -f "$HOME/.profile" ]] && source "$HOME/.profile"
unset _PROFILE_ENV_ONLY
