#!/bin/bash
# OSPRI developer starter for macOS and Linux.
#
#   curl -fsSL https://get.ospribrain.com | bash
#
# For an agent or server with no one to answer prompts (Devin, CI, a cloud VM):
#
#   GH_TOKEN=... AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... OSPRI_GIT_NAME=... OSPRI_GIT_EMAIL=... \
#     bash -c "$(curl -fsSL https://get.ospribrain.com)" -- --yes
#
# This file is public on purpose. It holds no secrets and no company details: it installs
# Homebrew and the GitHub CLI, signs you in to GitHub, fetches the private setup kit
# (Ospri-Bio/ospri-dev-setup) and hands over to it. Read it before you run it.

# Everything runs inside main, called on the last line, so a half-downloaded file does nothing.
main() {
  set -u
  local kit_repo="Ospri-Bio/ospri-dev-setup"
  local dest="${OSPRI_HOME:-$HOME/Developer/ospri}/ospri-dev-setup"
  local tty=""; { [ -r /dev/tty ] && [ -z "${OSPRI_YES:-}" ] && [[ " $* " != *" --yes "* ]] && [[ " $* " != *" -y "* ]] && (: </dev/tty) 2>/dev/null; } && tty=1
  local b=$'\033[1m' a=$'\033[38;5;43m' d=$'\033[2m' r=$'\033[31m' z=$'\033[0m'
  [ -t 1 ] || { b=""; a=""; d=""; r=""; z=""; }
  step() { printf '\n%s%s◆ %s%s\n' "$b" "$a" "$*" "$z"; }
  note() { printf '  %s%s%s\n' "$d" "$*" "$z"; }
  die()  { printf '  %s✗ %s%s\n' "$r" "$*" "$z" >&2; exit 1; }

  printf '\n%s%sOSPRI%s%s  developer setup%s\n' "$b" "$a" "$z" "$b" "$z"
  note "Gets this machine ready to work on OSPRI code. Safe to run again."

  case "$(uname -s)" in Darwin|Linux) ;; *) die "This is for macOS and Linux. On Windows run: irm https://get.ospribrain.com/win | iex";; esac

  # Before anything is installed: check what the machine can tell us, then ask about the rest.
  step "Before we start"
  local g=$'\033[32m' y=$'\033[33m'; [ -t 1 ] || { g=""; y=""; }
  good() { printf '  %s✓%s %s\n' "$g" "$z" "$*"; }
  miss() { printf '  %s!%s %s\n' "$y" "$z" "$*"; problems=$((problems+1)); }
  local problems=0 gb
  gb="$(df -Pk "$HOME" | awk 'NR==2 {print int($4/1024/1024)}')"
  if [ "$gb" -ge 25 ]; then good "Free disk space: ${gb} GB"; else miss "Only ${gb} GB free; setup needs about 25 GB. Free some space first."; fi
  if curl -fsS -o /dev/null --max-time 8 https://github.com; then good "Internet reaches GitHub"; else miss "Can't reach github.com. Check the connection or VPN."; fi
  if [ "$(id -u)" -eq 0 ] || id -Gn | tr ' ' '\n' | grep -qxE 'admin|sudo|wheel' || sudo -n true 2>/dev/null; then good "This account can install software"
  else miss "This account can't install software. Ask IT to make it an administrator."; fi
  if [ -n "$tty" ]; then
    local q ans
    for q in "A GitHub account in the Ospri-Bio organisation" \
             "Your OSPRI AWS sign-in (ospri.awsapps.com), if you work on Brain" \
             "Your computer password, for installing tools" \
             "About 45 minutes and a steady connection"; do
      read -r -p "  Do you have: $q? [y/n] " ans </dev/tty
      if [[ "$ans" =~ ^[Yy] ]]; then good "$q"; continue; fi
      case "$q" in
        "A GitHub"*) miss "Make a free account at github.com/signup, then ask an Ospri-Bio admin to invite you.";;
        "Your OSPRI AWS"*) miss "Ask an OSPRI admin to add you in AWS IAM Identity Center. You can skip Brain for now and add it later.";;
        "Your computer password"*) miss "Installing tools needs your computer password (an administrator account).";;
        *) miss "Best done when you have time: the downloads are large.";;
      esac
    done
    if [ $problems -gt 0 ]; then
      read -r -p "  Carry on anyway? [y/N] " ans </dev/tty
      [[ "$ans" =~ ^[Yy] ]] || die "Stopped. Run the same line again when you're ready."
    fi
  fi
  export OSPRI_PREFLIGHT_DONE=1

  brew_env() {
    for x in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew "$HOME/.linuxbrew/bin/brew"; do
      [ -x "$x" ] && { eval "$("$x" shellenv)"; return 0; }
    done
    return 1
  }

  step "Homebrew"
  if ! brew_env; then
    if [ "$(uname -s)" = Linux ]; then
      local sudo=""; [ "$(id -u)" -ne 0 ] && sudo="sudo"
      note "Installing Homebrew's system requirements. sudo may ask for your password."
      if command -v apt-get >/dev/null; then $sudo apt-get update -qq && $sudo apt-get install -y -qq build-essential procps curl file git >/dev/null
      elif command -v dnf >/dev/null; then $sudo dnf install -y -q procps-ng curl file git gcc gcc-c++ make
      elif command -v pacman >/dev/null; then $sudo pacman -Sy --noconfirm --needed base-devel procps-ng curl file git
      fi
    fi
    note "Installing Homebrew. It may ask for your computer password."
    if [ -n "$tty" ]; then /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty
    else NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; fi \
      || die "Homebrew did not install."
    brew_env || die "Homebrew installed but cannot be found."
  fi
  note "ready"

  step "GitHub CLI and terminal UI"
  local need=(); for t in git gh gum jq; do command -v "$t" >/dev/null || need+=("$t"); done
  [ ${#need[@]} -eq 0 ] || brew install -q "${need[@]}" >/dev/null 2>&1 || die "Could not install ${need[*]}."
  note "ready"

  step "GitHub sign-in"
  if ! gh auth status >/dev/null 2>&1; then
    [ -n "$tty" ] || die "Not signed in to GitHub. Set GH_TOKEN to a token that can read Ospri-Bio repos."
    if [ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ] || { [ "$(uname -s)" = Linux ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; }; then
      note "No browser here. GitHub will show a one-time code: open github.com/login/device on your phone or laptop and enter it."
    else
      note "Sign in in the browser that opens."
    fi
    gh auth login --hostname github.com --git-protocol https --web </dev/tty || die "GitHub sign-in did not finish."
  fi
  gh auth setup-git >/dev/null 2>&1
  note "signed in as $(gh api user --jq .login 2>/dev/null)"

  step "Setup kit"
  if [ -d "$dest/.git" ]; then
    git -C "$dest" pull --ff-only -q 2>/dev/null || note "kept your local copy as it is"
  else
    mkdir -p "$(dirname "$dest")"
    gh repo clone "$kit_repo" "$dest" -- -q || die "Could not fetch $kit_repo. Ask for access to the Ospri-Bio GitHub organisation."
  fi
  note "$dest"

  if [ -n "$tty" ]; then exec "$dest/ospri" setup "$@" </dev/tty; else exec "$dest/ospri" setup "$@"; fi
}

main "$@"
