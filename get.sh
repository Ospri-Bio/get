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
# OSPRI logo for the terminal. Drawn from the real logo (ospribio.com/brand/ospri-logo-primary.png),
# two pixels per character cell, edges smoothed into the terminal's own background colour.

# Ask the terminal for its background colour (OSC 11). Prints "r g b" (0-255) or nothing.
term_bg() {
  [ -t 1 ] && (: </dev/tty) 2>/dev/null || return 1
  local old reply=""
  old="$(stty -g </dev/tty 2>/dev/null)" || return 1
  stty raw -echo min 0 time 3 </dev/tty 2>/dev/null
  # shellcheck disable=SC1003
  printf '\033]11;?\033\\' >/dev/tty
  IFS= read -r -d $'\\' reply </dev/tty 2>/dev/null || IFS= read -r -d $'\a' reply </dev/tty 2>/dev/null
  stty "$old" </dev/tty 2>/dev/null
  # reply looks like ESC ] 11 ; rgb:RRRR/GGGG/BBBB ESC
  [[ "$reply" =~ rgb:([0-9a-fA-F]+)/([0-9a-fA-F]+)/([0-9a-fA-F]+) ]] || return 1
  printf '%d %d %d\n' "$(( 16#${BASH_REMATCH[1]:0:2} ))" "$(( 16#${BASH_REMATCH[2]:0:2} ))" "$(( 16#${BASH_REMATCH[3]:0:2} ))"
}

# Light or dark: the terminal's answer first, then COLORFGBG, then macOS appearance; dark if unsure.
OSPRI_BG=""
detect_theme() {
  OSPRI_BG="$(term_bg 2>/dev/null)"
  if [ -n "$OSPRI_BG" ]; then
    # shellcheck disable=SC2086
    set -- $OSPRI_BG
    [ $(( ($1*299 + $2*587 + $3*114) / 1000 )) -gt 140 ] && echo light || echo dark
  elif [ -n "${COLORFGBG:-}" ]; then
    case "${COLORFGBG##*;}" in 7|15) echo light;; *) echo dark;; esac
  elif [ "$(uname -s)" = Darwin ] && ! defaults read -g AppleInterfaceStyle >/dev/null 2>&1; then
    echo light
  else
    echo dark
  fi
}

ospri_logo() {
  local cols theme bg truecolor=0 art
  cols="$(tput cols 2>/dev/null || echo "${COLUMNS:-80}")"
  theme="$(detect_theme)"
  bg="$OSPRI_BG"; [ -n "$bg" ] || { [ "$theme" = light ] && bg="251 250 247" || bg="30 30 34"; }
  case "${COLORTERM:-}" in truecolor|24bit) truecolor=1;; esac
  [ "${TERM_PROGRAM:-}" = iTerm.app ] || [ "${TERM_PROGRAM:-}" = WezTerm ] || [ "${TERM_PROGRAM:-}" = vscode ] && truecolor=1
  if [ "$cols" -ge 102 ]; then art="$OSPRI_ART_100"; elif [ "$cols" -ge 80 ]; then art="$OSPRI_ART_76"; else
    printf '\n  \033[1mOSPRI\033[0m  developer tools\n\n'; return; fi
  printf '\n'
  printf '%s\n' "$art" | awk -v theme="$theme" -v bg="$bg" -v tc="$truecolor" '
    function hex(h,  i,v,c){ v=0; for(i=1;i<=length(h);i++){ c=index("0123456789abcdef", tolower(substr(h,i,1)))-1; v=v*16+c } return v }
    function cube(v){ return v<48?0:(v<115?1:int((v-35)/40)) }
    function code(r,g,b,  ri,gi,bi){                     # 256-colour fallback
      if (tc) return "2;" r ";" g ";" b
      ri=cube(r); gi=cube(g); bi=cube(b); return "5;" (16+36*ri+6*gi+bi) }
    function px(ch,  o,k,l,a,r,g,b){                     # one encoded pixel -> "r;g;b" or ""
      if (ch=="." || ch=="") return ""
      o=index(alpha, ch)-1; k=int(o/10)+1; l=o%10; a=l/9*1.25; if (a>1) a=1
      r=int(BR+(IR[k]-BR)*a); g=int(BG+(IG[k]-BG)*a); b=int(BB+(IB[k]-BB)*a)
      return r ";" g ";" b }
    function c(s,  p){ split(s,p,";"); return code(p[1],p[2],p[3]) }
    BEGIN {
      alpha="abcdefghijklmnopqrstuvwxyz{|}~"
      split(bg, B, " "); BR=B[1]; BG=B[2]; BB=B[3]
      if (theme=="light") { split("35 92 119",IR," "); split("31 75 119",IG," "); split("32 121 122",IB," ") }
      else                { split("237 154 142",IR," "); split("234 134 140",IG," "); split("244 200 153",IB," ") }
    }
    { rows[NR]=$0 }
    END {
      for (y=1; y<=NR; y+=2) {
        top=rows[y]; bot=(y+1<=NR)?rows[y+1]:""; n=length(top); if (length(bot)>n) n=length(bot)
        line="  "
        for (x=1; x<=n; x++) {
          t=px(substr(top,x,1)); b=px(substr(bot,x,1))
          if (t=="" && b=="") line=line " "
          else if (t!="" && b!="") line=line "\033[38;" c(t) "m\033[48;" c(b) "m▀\033[0m"
          else if (t!="") line=line "\033[38;" c(t) "m▀\033[0m"
          else line=line "\033[38;" c(b) "m▄\033[0m"
        }
        print line
      }
    }'
}

# Pixel rows: '.' is empty; otherwise a letter = colour (black, purple, grey) x coverage 1-9.
OSPRI_ART_100='.................x|
..............fidvx
......w.......ijg
.....v~w...db.cfb...db
......v...hjjc....bhjic
.....qq..cjjjg.fgbdjjjf.orm............bdddb...........bddcb......ddddddcb......bdddddddcb......dd
....nttm..ijjebjjebjjjc.stq..........eijjjjjhc.......bgjjjjjhd...bjjjjjjjjie....djjjjjjjjjhc....ij
.....qq...bfddcfhb.cfd..ormvz.......gjieccdfjje.....bijgddegjje..bjieeeeegjjg...djheeeeeehjjc...ij
........bfe..fd....gebgd...v{......hje......bgje....fje.....bgb..bjh......bhjd..djf.......dji...ij
.....cdbejjb.......cbgji..........fjd.........gjc...ii...........bjh.......cjg..djf........gjc..ij
....cjjicig..........dif.cc......bjg..........big...ijb..........bjh........ii..djf........ejd..ij
..v.fjjjcb..............ejjf.....djc...........fjb..fjg..........bjh........ji..djf........fjc..ij
..~wcjjibie...........ccijji.....fi............cjc..bijifdb......bjh.......djf..djf.......cji...ij
..v..ceb.b............gfgjjg.....gi............cjd...bfjjjjhe....bjh......dijc..djfbbbbbcejjd...ij
...rsl.efb.............bbee......gi............cjd......dfhjjib..bjiffffgijjd...djjjjjjjjjhc....ij
..mttnbjje............cji..lm....ejb...........ejb.........bgjh..bjjjjjjjifb....djheeeeijd......ij
...op..ghbdb..........djjb.ttn...cjf...........hi............hjc.bjhbbbb........djf....cjib.....ij
......dfb.ge...........dc..ttn....gjc.........eje............fjc.bjh............djf.....ejh.....ij
.....ejji...........icbeb..ll.....biic.......ejg....hd.......hjb.bjh............djf......gjf....ij
.....gjjjbcif.b.....ecijib..x......cijfb...cgjhb...cijgc...bfjg..bjh............djf......bijd...ij
.....cjjh.fjj.id.cjh.ejjjd..}w......bgjjiijjjf......bgjjiiijjg...bjh............djf.......cjib..ij
......bc..bfd.cc.djjbcjjib............beggfdb.........beghgfd....bgf............cgd........dge..fg
.............ejjf.ed..ceb
......zx.qtm.hjjj...mn
......yw.tto.fjjh..lttn
.........mo...eeb...stm
..................xx.l
..................zy'
OSPRI_ART_76='...........c.zx
..........cjf
....yx..bbbgc..b
....v..cjib...fjh
...ntn.ejjdfjbhjj.ptl.......beghgd.......cfggeb...ggggggeb...eggggggd....gc
...msm.bffdehbcgd.orlx.....diifefiic....fjgefiid..ihfffgiic..giffffgjhb..ie
......bgb.g...dfdf...z....cje.....fic..cjd....ec..ie....bhh..gh.....big..ie
...bgeejd......bgjb.......ie.......gh..ej.........ie.....djb.gh......fi..ie
...fjjcc........bccig....di........bjc.cjd........ie.....cjc.gh......fi..ie
.yydjich.........dgjjc...gf.........he..gjgec.....ie.....fi..gh.....bif..ie
..lmcbb..........edjh....ge.........ge...dhjjie...ifbbbcfje..gieeeefihb..ie
..rt.gjb.........eg......fg.........he......cgjf..ijjjjjid...gihhhiid....ie
..no.egbd........hj.otm..dib.......cjb........fj..ifcccb.....gh...cje....ie
....dgdbd......c..b.nrm...hf.......hg..bb.....dj..ie.........gh....fjc...ie
....iji.ed.....gchg.......bigb...chhb..fid....hh..ie.........gh.....hi...ie
....gjg.jhdf.dhbfjjc.{w....bhjhghjgb...bgjiggiib..ie.........gh.....big..ie
.....b..cccebfjccih..........bdedb.......bdeed....dc.........cd......ceb.dc
....vw.om.ijh.b
....wyltq.ijg..rs
.......nl.bdb..pq
.............v|
..............v'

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

  if [ -t 1 ]; then ospri_logo; printf '  %s%sdeveloper tools%s\n' "$b" "$a" "$z"
  else printf '\nOSPRI  developer tools\n'; fi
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
