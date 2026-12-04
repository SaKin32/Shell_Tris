#!/bin/bash
# Colour Tetris (Bash)
# Features: menu screen, large title, colour-block board and high scores.
export LC_ALL=C.UTF-8 2>/dev/null || export LANG=en_US.UTF-8

# Game settings: board height and width, score and game status.
# SF is the file where scores are saved.
H=20
W=10
score=0
over=0
started=0
msg=""
SF="$HOME/.tetris_scores"

# Read the terminal size and stop if it is too small
LINES=$(tput lines)
COLS=$(tput cols)
if ((LINES < 28 || COLS < 80)); then
  echo "Please enlarge the terminal (at least 80 columns x 28 lines). Current: ${COLS}x${LINES}"
  exit 1
fi

# Board size: TETRIS_SCALE=1 (small) or 2 (large). Chosen automatically if unset.
SCALE=${TETRIS_SCALE:-auto}

# layout: calculates the position and size of the menu and board
layout() {
  SKY=$((LINES * 70 / 100))
  TOP=$(((LINES - 22) / 2))
  ((TOP < 1)) && TOP=1 # center the menu vertically

  if [[ $SCALE == auto ]]; then
    if ((LINES >= 42 && COLS >= 100)); then
      S=2
    else
      S=1
    fi
  else
    S=$SCALE
  fi
  CW=$((2 * S))
  BWc=$((W * CW + 2))
  BHc=$((H * S + 2))
  BC=$(((COLS - BWc) / 2 + 1))
  ((BC < 1)) && BC=1 # center the board horizontally
  GT=$(((LINES - BHc) / 2))
  ((GT < 0)) && GT=0 # center the board vertically
  printf -v HL '%*s' $((W * CW)) ''
  HL=${HL// /─}
}

layout

# TRUE=1 uses full RGB colour, TRUE=0 uses 256 colours
TRUE=1
[[ -n $TETRIS_256 ]] && TRUE=0 # if colours look wrong, run: TETRIS_256=1 bash tetris.sh

# rgb_bg: converts R G B values to a background colour code (BGC)
rgb_bg() {
  if ((TRUE)); then
    BGC="\033[48;2;$1;$2;$3m"
  else
    BGC="\033[48;5;$((16 + 36 * ($1 * 5 / 255) + 6 * ($2 * 5 / 255) + ($3 * 5 / 255)))m"
  fi
}

# ---------- Color theme ----------
# Piece colours (256-colour numbers). Position in the list = piece number:
# 0 = empty, 197 = red (I), 40 = green (O), 220 = yellow (T), 33 = blue (S),
# 135 = purple (Z), 208 = orange (J), 255 = white (L)
# 233 = almost black, used for empty cells and block borders
# CELL: how one small board cell looks
CLR=(0 197 40 220 33 135 208 255)
CELL[0]=$'[0m[48;5;233m  '

for i in 1 2 3 4 5 6 7; do
  CELL[i]=$'[4m[38;5;233m[48;5;'${CLR[i]}$'m▏▕[0m'
done

# Large cells: 4 columns x 2 lines (CELLA = top line, CELLB = bottom line)
CELLA[0]=$'\033[0m\033[48;5;233m    '
CELLB[0]=${CELLA[0]}

for i in 1 2 3 4 5 6 7; do
  CELLA[i]=$'\033[38;5;233m\033[48;5;'${CLR[i]}$'m▏  ▕\033[0m'
  CELLB[i]=$'\033[4m\033[38;5;233m\033[48;5;'${CLR[i]}$'m▏  ▕\033[0m'
done

# Text styles used on the screen:
# Z     = reset colour
# D     = white text on dark grey (menu buttons)
# WH    = yellow text on dark grey (high score)
# TC    = dark grey (TETRIS title letters)
# PANEL = white text on dark grey (side panel)
# F     = cyan on dark grey (board border)
# SELC  = black text on yellow (selected button)
Z=$'\033[0m'
D=$'\033[1;97m\033[48;5;236m'
WH=$'\033[1;93m\033[48;5;236m'
TC=$'\033[48;5;236m'
PANEL=$'\033[48;5;236m\033[97m'
F=$'\033[48;5;236m\033[96m'
SELC=$'\033[1;30m\033[48;5;221m'

# The 7 Tetris pieces in the order I O T S Z J L.
# Each piece has 4 blocks, written as "row column" pairs.
P=("0 0 0 1 0 2 0 3" "0 0 0 1 1 0 1 1" "0 1 1 0 1 1 1 2" "0 1 0 2 1 0 1 1" "0 0 0 1 1 1 1 2" "0 0 1 0 1 1 1 2" "0 2 1 0 1 1 1 2")

# G: shapes of the large letters used in the TETRIS title
declare -A G
G[T]="█████|  █  |  █  |  █  |  █  "
G[E]="█████|█    |████ |█    |█████"
G[R]="████ |█   █|████ |█  █ |█   █"
G[I]="█████|  █  |  █  |  █  |█████"
G[S]=" ████|█    | ███ |    █|████ "

# ---------- Background (sky and hills) for menu and game ----------
# bgbuild: creates the background (blue sky and green hills)
bgbuild() {
  local r c t top d g out=""

  for ((r = 0; r < LINES; r++)); do
    for ((c = 0; c < COLS; c++)); do
      t=$(((c / 5) % 10))
      ((t > 5)) && t=$((10 - t))
      top=$((SKY - t))
      if ((r >= top)); then
        d=$((r - top))
        g=$((200 - d * 7))
        ((g < 50)) && g=50
        rgb_bg 0 $g 0
        out+="${BGC} "
      else
        rgb_bg $((100 + r * 90 / LINES)) $((160 + r * 70 / LINES)) 235
        out+="${BGC} "
      fi
    done

    out+="\033[0m"
    ((r < LINES - 1)) && out+=$'\n'
  done

  BG=$out
}

# background: shows the background
background() {
  printf '\033[H%b' "$BG"
}

# resized becomes 1 when the window size changes
resized=0

# fit_screen: rebuilds the layout and background after a resize
fit_screen() {
  local l c
  l=$(tput lines)
  c=$(tput cols)
  if [[ $l != "$LINES" || $c != "$COLS" ]]; then
    LINES=$l
    COLS=$c
    layout
    bgbuild
  fi
}

# center: prints text in the middle of a row (row, style, text)
center() {
  local t=" $3 "
  printf '\033[%d;%dH%s%s%s' "$1" $(((COLS - ${#t}) / 2 + 1)) "$2" "$t" "$Z"
}

# title: draws the large TETRIS title
title() {
  local row ch line parts i tmp out="" sc=$(((COLS - 70) / 2 + 1))
  for row in 0 1 2 3 4; do
    line=""

    for ch in T E T R I S; do
      IFS='|' read -ra parts <<<"${G[$ch]}"
      line+="${parts[row]} "
    done

    for ((i = 0; i < ${#line}; i++)); do
      if [[ ${line:i:1} == "█" ]]; then
        printf -v tmp '\033[%d;%dH  ' $((TOP + row)) $((sc + i * 2))
        out+=$tmp
      fi
    done
  done

  printf '%s' "${TC}${out}${Z}"
}

# ---------- Game logic ----------
# fits: checks whether the current piece can be placed at (row, column)
fits() {
  local k r c

  for ((k = 0; k < 8; k += 2)); do
    r=$(($1 + s[k]))
    c=$(($2 + s[k + 1]))
    ((c < 0 || c >= W || r >= H)) && return 1
    ((r >= 0 && b[r * W + c] != 0)) && return 1
  done

  return 0
}

# spawn: brings a new random piece. If there is no space, the game is over
spawn() {
  n=$((RANDOM % 7))
  col=$((n + 1))
  s=(${P[n]})
  y=0
  x=3
  fits $y $x || over=1
}

# place: fixes the piece on the board, removes full lines and adds 100 points per line
place() {
  local k r c full i

  for ((k = 0; k < 8; k += 2)); do
    b[(y + s[k]) * W + x + s[k + 1]]=$col
  done

  for ((r = H - 1; r >= 0; r--)); do
    full=1

    for ((c = 0; c < W; c++)); do
      ((b[r * W + c] == 0)) && full=0
    done

    if ((full)); then
      for ((i = r * W + W - 1; i >= W; i--)); do
        b[i]=${b[i - W]}
      done

      for ((c = 0; c < W; c++)); do
        b[c]=0
      done
      ((score += 100))
      ((r++))
    fi
  done

  spawn
}

# down: moves the piece one row down, or places it if it cannot move
down() {
  if fits $((y + 1)) $x; then
    ((y++))
  else
    place
  fi
}

# rotate: turns the piece (the square O piece does not need it)
rotate() {
  ((n == 1)) && return
  local k
  local -a old=("${s[@]}")
  for ((k = 0; k < 8; k += 2)); do
    s[k]=${old[k + 1]}
    s[k + 1]=$((3 - old[k]))
  done
  fits $y $x || s=("${old[@]}")
}

# new_game: clears the board and score, then starts a new game
new_game() {
  local i

  for ((i = 0; i < H * W; i++)); do
    b[i]=0
  done
  score=0
  over=0
  started=1
  msg=""
  spawn
}

# save_score: saves the score and keeps only the best 5
save_score() {
  ((score > 0)) || return
  echo $score >>"$SF"
  sort -rn "$SF" | head -5 >"$SF.tmp"
  mv "$SF.tmp" "$SF"
}

# ---------- Drawing ----------
# draw: shows the board, the falling piece, the score and the controls
draw() {
  local -a t=("${b[@]}")
  local k r c rr v out="" M ln pc pr

  for ((k = 0; k < 8; k += 2)); do
    ((y + s[k] >= 0)) && t[(y + s[k]) * W + x + s[k + 1]]=$col
  done

  printf -v M '\033[%d;%dH' $((GT + 1)) "$BC"
  out+="${M}${F}┌${HL}┐${Z}"

  for ((r = 0; r < H; r++)); do
    for ((rr = 0; rr < S; rr++)); do
      printf -v M '\033[%d;%dH' $((GT + 2 + r * S + rr)) "$BC"
      out+="${M}${F}│${Z}"

      for ((c = 0; c < W; c++)); do
        v=${t[r * W + c]}

        if ((S == 1)); then
          out+="${CELL[v]}"
        elif ((rr == S - 1)); then
          out+="${CELLB[v]}"
        else
          out+="${CELLA[v]}"
        fi
      done

      out+="${F}│${Z}"
    done
  done

  printf -v M '\033[%d;%dH' $((GT + 2 + H * S)) "$BC"
  out+="${M}${F}└${HL}┘${Z}"

  # Side panel: score and controls
  pc=$((BC + BWc + 2))
  pr=$((GT + 2))
  for ln in "Score: $score" "" "Left/Right = move" "Up         = rotate" "Down       = drop" "P / Esc    = menu"; do
    printf -v M '\033[%d;%dH' "$pr" "$pc"
    printf -v ln ' %-21s' "$ln"
    out+="${M}${PANEL}${ln}${Z}"
    ((pr++))
  done

  printf '%s' "$out"
}

# ---------- Input: keyboard (including arrow keys) and mouse ----------
# getkey: reads one keyboard or mouse input.
# It sets KEY to UP, DOWN, LEFT, RIGHT, ENTER, ESC, CLICK, MOVE, OTHER or the typed character
getkey() {
  local c c2 c3 c4 seq mb
  KEY=""
  IFS= read -rsn1 -t "$1" c || return 1

  if [[ -z $c || $c == $'\r' ]]; then
    KEY=ENTER
    return 0
  fi

  if [[ $c != $'\033' ]]; then
    KEY=$c
    return 0
  fi

  IFS= read -rsn1 -t 0.05 c2 || {
    KEY=ESC
    return 0
  }

  [[ $c2 == "[" ]] || {
    KEY=OTHER
    return 0
  }

  IFS= read -rsn1 -t 0.05 c3

  case $c3 in
    A) KEY=UP ;;
    B) KEY=DOWN ;;
    C) KEY=RIGHT ;;
    D) KEY=LEFT ;;
    "<")
      seq=""

      while IFS= read -rsn1 -t 0.05 c4; do
        [[ $c4 == "M" || $c4 == "m" ]] && break
        seq+=$c4
      done

      IFS=';' read -r mb MX MY <<<"$seq"

      if [[ $c4 == "M" && $mb == 0 ]]; then
        KEY=CLICK
      elif [[ $mb == 35 ]]; then
        KEY=MOVE
      else
        KEY=OTHER
      fi
      ;;
    *) KEY=OTHER ;;
  esac

  return 0
}

# mouse_on: starts mouse tracking
mouse_on() {
  printf '\033[?1000h\033[?1003h\033[?1006h'
}

# mouse_off: stops mouse tracking
mouse_off() {
  printf '\033[?1003l\033[?1000l\033[?1006l'
}

# cpad: centers text inside a given width. The result is stored in CP
cpad() {
  local t=$1 w=$2 l r
  l=$(((w - ${#t}) / 2))
  r=$((w - ${#t} - l))
  printf -v CP "%*s%s%*s" $l "" "$t" $r ""
}

# btn: creates a button (row, text, key) and remembers its position for mouse clicks
btn() {
  cpad "$2" 28
  local t=" $CP " col
  col=$(((COLS - ${#t}) / 2 + 1))
  BROW+=("$1")
  BX1+=("$col")
  BX2+=($((col + ${#t} - 1)))
  BKEY+=("$3")
  BTXT+=("$t")
}

# draw_buttons: shows all buttons and highlights the selected one
draw_buttons() {
  local i st

  for i in "${!BKEY[@]}"; do
    st=$D
    ((i == SEL)) && st=$SELC
    printf '\033[%d;%dH%s%s%s' "${BROW[i]}" "${BX1[i]}" "$st" "${BTXT[i]}" "$Z"
  done
}

# menu: shows the main menu, game over message and high score
menu() {
  local r sc=""
  resized=0
  fit_screen
  background
  title
  BROW=()
  BX1=()
  BX2=()
  BKEY=()
  BTXT=()
  SEL=0

  r=$((TOP + 8))
  btn $r "Start new game" s
  r=$((r + 2))
  if ((started)); then
    btn $r "Resume (score: $score)" r
    r=$((r + 2))
  fi

  btn $r "Quit" q
  draw_buttons
  # Show the game over message in the gap below the buttons
  if [[ -n $msg ]]; then
    cpad "Game Over !" 28
    center $((TOP + 13)) "$D" "$CP"
    cpad "$msg" 28
    center $((TOP + 14)) "$D" "$CP"
  fi

  cpad "High score" 28
  center $((TOP + 16)) "$WH" "$CP"

  # The score file is sorted, so the first line is the highest score
  if [[ -f $SF ]]; then
    read -r sc <"$SF"
  fi

  if [[ -n $sc ]]; then
    cpad "$sc" 28
  else
    cpad "(no scores yet)" 28
  fi

  center $((TOP + 17)) "$WH" "$CP"
}

# play: the game loop. Reads keys and moves the piece down every 0.5 seconds
play() {
  fit_screen
  background

  while true; do
    if ((resized)); then
      resized=0
      fit_screen
      background
    fi

    draw

    if getkey 0.5; then
      case $KEY in
        LEFT) fits $y $((x - 1)) && ((x--)) ;;
        RIGHT) fits $y $((x + 1)) && ((x++)) ;;
        UP) rotate ;;
        DOWN) down ;;
        p | P | ESC) return ;;
        q | Q) over=1 ;;
      esac
    elif ((resized)); then
      : # window resized: do not move the piece down
    else
      down
    fi

    if ((over)); then
      save_score
      msg="Score : $score"
      started=0
      return
    fi
  done
}

# ---------- Main ----------
# On exit, restore the terminal (typing, mouse and cursor)
trap 'stty echo 2>/dev/null; printf "\033[?1003l\033[?1000l\033[?1006l\033[0m\033[?25h"; clear' EXIT
stty -echo 2>/dev/null
trap 'resized=1' WINCH
printf '\033[?25l'
clear
bgbuild

# Main loop: show the menu, wait for a choice, then start, resume or quit
while true; do
  menu
  mouse_on
  act=""

  while [[ -z $act ]]; do
    if ! getkey 0.3; then
      ((resized)) && break
      continue
    fi

    case $KEY in
      UP)
        SEL=$(((SEL + ${#BKEY[@]} - 1) % ${#BKEY[@]}))
        draw_buttons
        ;;
      DOWN)
        SEL=$(((SEL + 1) % ${#BKEY[@]}))
        draw_buttons
        ;;
      ENTER) act=${BKEY[SEL]} ;;
      CLICK | MOVE)
        for i in "${!BKEY[@]}"; do
          if ((MY == BROW[i] && MX >= BX1[i] && MX <= BX2[i])); then
            if [[ $KEY == CLICK ]]; then
              act=${BKEY[i]}
            elif ((SEL != i)); then
              SEL=$i
              draw_buttons
            fi
          fi
        done
        ;;
      [sS]) act=s ;;
      [rR]) ((started)) && act=r ;;
      [qQ]) act=q ;;
    esac
  done

  mouse_off

  case $act in
    s)
      new_game
      play
      ;;
    r) play ;;
    q) break ;;
  esac
done