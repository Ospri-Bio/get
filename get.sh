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

# ---- OSPRI logo (same file as logo.sh in the kit) ----
# OSPRI look for the terminal: the logo, a dot progress row, a dot spinner and the finish mark.
# The logo is traced from the real artwork (ospribio.com/brand/ospri-logo-primary.png). The ring's
# dots are round characters placed where the logo's dots are, and the letters are dots sampled
# from the real letterforms.
# Nothing is blended or blurred, and only the ink is painted, so see-through themes stay clean.

# Light or dark: ask the terminal (OSC 11), then COLORFGBG, then macOS appearance; dark if unsure.
ospri_theme() {
  local old reply=""
  if [ -t 1 ] && (: </dev/tty) 2>/dev/null && old="$(stty -g </dev/tty 2>/dev/null)"; then
    stty raw -echo min 0 time 2 </dev/tty 2>/dev/null
    # shellcheck disable=SC1003
    printf '\033]11;?\033\\' >/dev/tty
    IFS= read -r -d $'\\' reply </dev/tty 2>/dev/null || IFS= read -r -d $'\a' reply </dev/tty 2>/dev/null
    stty "$old" </dev/tty 2>/dev/null
  fi
  if [[ "$reply" =~ rgb:([0-9a-fA-F]{2})[0-9a-fA-F]*/([0-9a-fA-F]{2})[0-9a-fA-F]*/([0-9a-fA-F]{2}) ]]; then
    [ $(( (16#${BASH_REMATCH[1]}*299 + 16#${BASH_REMATCH[2]}*587 + 16#${BASH_REMATCH[3]}*114) / 1000 )) -gt 140 ] && echo light || echo dark
  elif [ -n "${COLORFGBG:-}" ]; then
    case "${COLORFGBG##*;}" in 7|15) echo light;; *) echo dark;; esac
  elif [ "$(uname -s)" = Darwin ] && ! defaults read -g AppleInterfaceStyle >/dev/null 2>&1; then echo light
  else echo dark; fi
}
ospri_truecolor() {
  case "${COLORTERM:-}" in truecolor|24bit) return 0;; esac
  case "${TERM_PROGRAM:-}" in Apple_Terminal|iTerm.app|WezTerm|vscode|ghostty) return 0;; esac
  return 1
}
# Brand colours, set once: O_INK (letters, dots), O_PUR (purple dots), O_GRY (grey dots), O_LAV (accent), O_DIM, O_0.
ospri_colours() {
  [ -n "${O_SET:-}" ] && return; O_SET=1
  if [ ! -t 1 ] || [ -n "${NO_COLOR:-}" ]; then O_INK=""; O_PUR=""; O_GRY=""; O_LAV=""; O_DIM=""; O_0=""; O_THEME=dark; return; fi
  O_THEME="$(ospri_theme)"; O_0=$'\033[0m'; O_DIM=$'\033[2m'
  local ink pur gry lav
  if ospri_truecolor; then
    if [ "$O_THEME" = light ]; then ink="35;31;32" pur="92;75;121" gry="110;110;116" lav="92;75;121"
    else ink="240;238;246" pur="160;136;214" gry="150;148;162" lav="156;145;181"; fi
    O_INK=$'\033[38;2;'"${ink}m"; O_PUR=$'\033[38;2;'"${pur}m"; O_GRY=$'\033[38;2;'"${gry}m"; O_LAV=$'\033[38;2;'"${lav}m"
    O_RGB="$ink $pur $gry"; O_MODE=2
  else
    if [ "$O_THEME" = light ]; then O_RGB="235 60 243"; else O_RGB="255 140 246"; fi
    set -- $O_RGB
    O_INK=$'\033[38;5;'"$1m"; O_PUR=$'\033[38;5;'"$2m"; O_GRY=$'\033[38;5;'"$3m"; O_LAV=$'\033[38;5;103m'; O_MODE=5
  fi
}

# Draws logo data with awk (byte-safe on the old bash that ships with macOS).
# _ospri_draw ART [max-columns]
_ospri_draw() {
  printf '%s\n' "$1" | awk -F '\t' -v mode="${O_MODE:-2}" -v rgb="${O_RGB:-}" -v plain="$([ -n "${O_0:-}" ] && echo 0 || echo 1)" -v maxc="${2:-0}" '
    BEGIN { split(rgb, C, " ") }
    function fg(c) { if (plain || c<1) return ""; return "\033[38;" (mode==2 ? "2;" : "5;") C[c] "m" }
    {
      g=$1; k=$2; n=length(g); if (maxc && n>maxc) n=maxc; line="  "; cur=""
      for (i=1; i<=n; i++) {
        ch=substr(g,i,1)
        if (ch==".") { line=line " "; continue }
        f=fg(substr(k,i,1)+0); if (f!=cur) { cur=f; line=line cur }
        line=line (ch=="L" ? "⬤" : ch=="M" ? "●" : "•")
      }
      for (i=n+1; i<=maxc; i++) line=line " "
      print line (plain ? "" : "\033[0m")
    }'
}
ospri_cols() {
  local c; c="$(stty size </dev/tty 2>/dev/null | awk '{print $2}')"
  [ -n "$c" ] && [ "$c" -gt 0 ] 2>/dev/null || c="$(tput cols 2>/dev/null || echo "${COLUMNS:-80}")"
  echo "$c"
}

# The logo. Windows narrower than the logo get one clean line instead.
ospri_logo() {
  ospri_colours
  if [ "$(ospri_cols)" -ge 76 ]; then _ospri_draw "$OSPRI_LOGO"; printf '  %sdeveloper tools%s\n' "$O_LAV" "$O_0"
  else printf '\n  %s⬤%s●%s•%s  %sOSPRI%s  developer tools\n\n' "$O_INK" "$O_PUR" "$O_GRY" "$O_0" "$O_INK" "$O_0"; fi
}

# Progress as dots: dot_progress 3 9  ->  ● ● ● ○ ○ ○ ○ ○ ○
dot_progress() {
  ospri_colours
  local i s=""; for ((i=1; i<=$2; i++)); do
    if [ "$i" -le "$1" ]; then s="$s${O_LAV}●"; else s="$s${O_DIM}○${O_0}"; fi
    [ "$i" -lt "$2" ] && s="$s "
  done
  printf '%s%s' "$s" "$O_0"
}

# dot_spin "title" command args...   Runs the command quietly behind a turning ring of dots.
# Output goes to $DOT_LOG (a file); returns the command's exit code.
dot_spin() {
  ospri_colours
  local title="$1"; shift
  if [ ! -t 1 ]; then printf '  %s\n' "$title"; "$@" >"$DOT_LOG" 2>&1; return; fi
  "$@" >"$DOT_LOG" 2>&1 </dev/null & local pid=$!
  local frames=("⬤●•··" "·⬤●•·" "··⬤●•" "•··⬤●" "●•··⬤") i=0 t0=$SECONDS f a b c d e
  printf '\033[?25l'
  while kill -0 "$pid" 2>/dev/null; do
    f="${frames[i%5]}"; a="${f:0:1}" b="${f:1:1}" c="${f:2:1}" d="${f:3:1}" e="${f:4:1}"
    printf '\r  %s%s%s%s%s%s%s%s  %s %s(%ss)%s\033[K' "$O_LAV" "$a" "$b" "$c" "$d" "$e" "$O_0" "" "$title" "$O_DIM" "$((SECONDS-t0))" "$O_0"
    i=$((i+1)); sleep 0.12
  done
  wait "$pid"; local rc=$?
  printf '\r\033[K\033[?25h'
  return $rc
}

# The finish: the ring, with lines of text beside it.  ospri_finish "line" "line" ...
ospri_finish() {
  ospri_colours
  local ring=() l lines=("$@") i n
  while IFS= read -r l; do ring+=("$l"); done < <(OSPRI_RING_ONLY=1 ospri_ring)
  n=${#ring[@]}; local off=$(( (n - ${#lines[@]}) / 2 )); [ $off -lt 0 ] && off=0
  printf '\n'
  for ((i=0; i<n || i-off<${#lines[@]}; i++)); do
    local t=""; [ $((i-off)) -ge 0 ] && [ $((i-off)) -lt ${#lines[@]} ] && t="${lines[i-off]}"
    printf '%s   %s\n' "${ring[i]:-                       }" "$t"
  done
}
# Just the ring of the smaller logo.
ospri_ring() { ospri_colours; _ospri_draw "$OSPRI_LOGO" 23; }

# Logo data, made from the artwork by a script: per row, glyph codes <tab> colour codes.
# Glyphs: L M S big/medium/small dot, '.' empty. Colours: 1 ink, 2 purple, 3 grey.
OSPRI_LOGO='............S	0000000000003
....S.....M	00003000001
...M....L..M..L...M.........M.M.........M.M.....M.M.M.....M.M.M.M	00020000100100100020000000001010000000001010000010101000001010101
......M..S....S.M...S...M.M.....M.....M.........M.....M...M.......M...M	00000010010000101000300010100000100000100000000010000010001000000010001
.S..L.S...........L.....M.........M...M.........M.....M...M.......M...M	03001010000000000010000010000000001000100000000010000010001000000010001
..M..M..........S.......M.........M.....M.M.M...M.M.M.M...M.M.M.M.....M	00200100000000001000000010000000001000001010100010101010001010101000001
.......S........M...M...M.........M.........M...M.........M.....M.....M	00000001000000001000200010000000001000000000100010000000001000001000001
....L...M.S..MS.L...S.....M.M.M.M.....M.M.M.M...M.........M.......M...M	00001000101001101000300000101010100000101010100010000000001000000010001
....S.....L	00003000001
......M.......M	000000200000002
.............S	00000000000003'

# Everything runs inside main, called on the last line, so a half-downloaded file does nothing.
main() {
  set -u
  local kit_repo="Ospri-Bio/ospri-dev-setup"
  local dest="${OSPRI_HOME:-$HOME/Developer/ospri}/ospri-dev-setup"
  local tty=""; { [ -r /dev/tty ] && [ -z "${OSPRI_YES:-}" ] && [[ " $* " != *" --yes "* ]] && [[ " $* " != *" -y "* ]] && (: </dev/tty) 2>/dev/null; } && tty=1
  local b=$'\033[1m' a=$'\033[38;5;103m' d=$'\033[2m' r=$'\033[31m' z=$'\033[0m'
  case "${COLORTERM:-}" in truecolor|24bit) a=$'\033[38;2;156;145;181m';; esac
  [ -t 1 ] || { b=""; a=""; d=""; r=""; z=""; }
  step() { printf '\n%s%s◆ %s%s\n' "$b" "$a" "$*" "$z"; }
  note() { printf '  %s%s%s\n' "$d" "$*" "$z"; }
  die()  { printf '  %s✗ %s%s\n' "$r" "$*" "$z" >&2; exit 1; }

  if [ -t 1 ]; then ospri_logo; else printf '\nOSPRI  developer tools\n'; fi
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
    local browser=1
    if [ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ] || { [ "$(uname -s)" = Linux ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; }; then browser=""; fi
    local ui=""; [ -t 1 ] && command -v gum >/dev/null && ui=1
    local o1="Ospri-Bio only (recommended)   this computer can reach Ospri-Bio repos and nothing else"
    local o2="Whole GitHub account (quicker) one browser click; access to every repo you can see"
    local how tok try
    if [ -n "$ui" ]; then how="$(gum choose --header "How much GitHub access should this computer get?" --cursor.foreground "#9c91b5" "$o1" "$o2" </dev/tty)"
    else printf '  1) %s\n  2) %s\n' "$o1" "$o2"; read -r -p "  GitHub access? [1] " how </dev/tty; [ "$how" = 2 ] && how="$o2"; fi
    case "$how" in
      Whole*)
        if [ -n "$browser" ]; then note "Sign in in the browser that opens."
        else note "No browser here. GitHub will show a one-time code: open github.com/login/device on your phone or laptop and enter it."; fi
        gh auth login --hostname github.com --git-protocol https --web </dev/tty || die "GitHub sign-in did not finish.";;
      *)
        # A fine-grained token owned by the Ospri-Bio organisation: nothing else on your account.
        local url; url="https://github.com/settings/personal-access-tokens/new?name=OSPRI%20dev%20setup%20$(hostname -s 2>/dev/null | tr -cd 'A-Za-z0-9-')&description=Ospri-Bio%20repos%20on%20one%20computer&target_name=Ospri-Bio&expires_in=90&contents=write&pull_requests=write&workflows=write"
        for try in 1 2 3; do
          note "GitHub's token page opens with everything filled in. On it:"
          note "  1. Resource owner must say Ospri-Bio. If it shows your own name, pick Ospri-Bio again."
          note "  2. Repository access: All repositories."
          note "  3. Click Generate token, copy it, and paste it here. It stays hidden."
          if [ -n "$browser" ] && { open "$url" 2>/dev/null || xdg-open "$url" >/dev/null 2>&1; }; then :
          else note "Open this on any device:"; printf '    %s\n' "$url"; fi
          if [ -n "$ui" ]; then tok="$(gum input --password --prompt "  Token › " --prompt.foreground "#9c91b5" --placeholder "github_pat_..." </dev/tty)"
          else read -r -s -p "  Token: " tok </dev/tty; echo; fi
          [ -n "$tok" ] || die "No token pasted. Run the same line again when you have it."
          if printf '%s' "$tok" | gh auth login --hostname github.com --git-protocol https --with-token 2>/dev/null \
             && gh api "repos/$kit_repo" --silent 2>/dev/null; then tok=""; break; fi
          tok=""; gh auth logout --hostname github.com >/dev/null 2>&1
          [ "$try" = 3 ] && die "GitHub sign-in did not finish."
          printf '  %s!%s That token can'"'"'t see Ospri-Bio repos. Usually the owner was left as your own account. Try %s of 3 next.\n' "$y" "$z" "$((try+1))"
        done;;
    esac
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
