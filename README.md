# Shell_Tris

**Presentation:** [View slides](https://tidy-island-s8aw.view.miinideck.com/index-jmC8RtjV9McS6lqQ14rJ1mv6QEc2SDdN)

**Shell_Tris** is a lightweight, terminal-based Tetris game written entirely in Bash as part of the **Operating System Lab** coursework for **CSE 210**.

Designed to run directly inside a Unix-like shell without external game engines or compiled binaries, it demonstrates low-level terminal control using ANSI escape sequences for rendering, `stty` and timed `read` calls for non-blocking keyboard and mouse input, and POSIX signal traps for dynamic resize handling and clean terminal restoration.

![Shell_Tris Main Menu](assets/img/menu.png)

---

## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation and Running](#installation-and-running)
  - [Linux](#linux)
  - [macOS](#macos)
  - [Windows](#windows)
- [Controls](#controls)
- [Configuration](#configuration)
- [Architecture and Loop System](#architecture-and-loop-system)
  - [System Architecture](#system-architecture)
  - [Two-Tier Loop System](#two-tier-loop-system)
  - [Input and Signal Handling](#input-and-signal-handling)
  - [Board Representation and Game Logic](#board-representation-and-game-logic)
- [Author](#author)

---

## Features

- **Pure Bash Implementation**: Runs natively in Bash (`tetris.sh`) using standard system utilities (`tput`, `stty`, `sort`, `head`, `mv`).
- **7 Classic Tetrominoes**: Implements I, O, T, S, Z, J, and L pieces with distinct colors and 90-degree rotation.
- **24-bit TrueColor and 256-Color Support**: Renders a procedural sky-and-hills background in 24-bit RGB by default, with an automatic fallback mode (`TETRIS_256=1`) for terminals limited to 256 colors.
- **Responsive Layout and Auto-Scaling**: Automatically selects small (`1`) or large (`2`) block scaling based on terminal dimensions and dynamically adapts to window resizing via `SIGWINCH`.
- **Interactive Menu with Mouse Support**: Supports both keyboard navigation and SGR mouse hover/click tracking (`\033[?1000h`, `\033[?1003h`, `\033[?1006h`) on the main menu.
- **Persistent High Scores**: Stores the top 5 scores locally in `~/.tetris_scores`.

---

## Requirements

- **Bash 4.0 or higher** (required for associative arrays via `declare -A` and `printf -v`).
- **Terminal size**: Minimum **80 columns x 28 lines** (large scale mode activates automatically at **100 columns x 42 lines** or larger).
- **UTF-8 locale** support (for box-drawing and block characters).
- Standard coreutils (`tput`, `stty`, `sort`, `head`, `mv`).

---

## Installation and Running

Clone the repository and make the script executable:

```bash
git clone https://github.com/SaKin32/Shell_Tris.git
cd Shell_Tris
chmod u+x tetris.sh
```

### Linux

Most modern Linux distributions ship with Bash 4+ pre-installed.

1. Open your terminal and ensure the window is at least **80x28** characters.
2. Run the game:

```bash
./tetris.sh
```

Or run it directly with `bash`:

```bash
bash tetris.sh
```

### macOS

macOS ships with Bash 3.2 by default due to licensing, which does not support `declare -A` (associative arrays). Install a modern version of Bash using Homebrew first.

1. Install Bash via Homebrew:

```bash
brew install bash
```

2. Verify the installed Bash version is 4.0 or newer:

```bash
/opt/homebrew/bin/bash --version   # Apple Silicon
/usr/local/bin/bash --version      # Intel Mac
```

3. Ensure your terminal window is at least **80x28** and run the game using the Homebrew Bash binary:

```bash
/opt/homebrew/bin/bash tetris.sh
```

*(If `bash` in your `PATH` already points to Homebrew Bash 4+, you can simply run `bash tetris.sh`.)*

### Windows

Because `tetris.sh` relies on Bash 4+, `stty`, `tput`, and ANSI terminal control, you can run it on Windows using **WSL (Windows Subsystem for Linux)** or **Git Bash**.

#### Option 1: WSL (Recommended)

1. Open **Windows Terminal** and launch your WSL distribution (e.g., Ubuntu).
2. Navigate to the project directory (Windows drives are mounted under `/mnt/`):

```bash
cd /mnt/d/Shell_Tris
```

3. Maximize or resize the terminal to at least **80x28** and run:

```bash
bash tetris.sh
```

#### Option 2: Git Bash

1. Open **Git Bash** (included with Git for Windows).
2. Navigate to the project directory:

```bash
cd /d/Shell_Tris
```

3. Resize the window to at least **80x28** and run:

```bash
bash tetris.sh
```

*(Note: If colors appear distorted in Git Bash or older Windows consoles, run with `TETRIS_256=1 bash tetris.sh`.)*

---

## Controls

### Main Menu

| Input | Action |
| :--- | :--- |
| `Up` / `Down` Arrow | Navigate menu buttons |
| `Enter` / Mouse Left-Click | Select highlighted option |
| Mouse Hover | Highlight menu button |
| `s` / `S` | Start new game |
| `r` / `R` | Resume paused game (when active) |
| `q` / `Q` | Quit game |

When a game is paused with `p`, `P`, or `Esc`, the main menu displays a **Resume** option with your current score:

![Paused Menu with Resume Option](assets/img/resume.png)

### In-Game

| Input | Action |
| :--- | :--- |
| `Left` / `Right` Arrow | Move piece horizontally |
| `Up` Arrow | Rotate piece |
| `Down` Arrow | Soft drop (move piece down one row) |
| `p` / `P` / `Esc` | Pause and return to main menu |
| `q` / `Q` | End current game and save score |

![Active Gameplay](assets/img/gameplay.png)

---

## Configuration

You can customize rendering behavior using environment variables at launch:

- **`TETRIS_SCALE`**: Override automatic board scaling (`1` for small cells, `2` for large cells).

```bash
TETRIS_SCALE=1 bash tetris.sh
```

- **`TETRIS_256`**: Force 256-color mode instead of 24-bit TrueColor if your terminal displays incorrect background colors.

```bash
TETRIS_256=1 bash tetris.sh
```

All color definitions are grouped in the "Color theme" block near the top of `tetris.sh`.

---

## Architecture and Loop System

### System Architecture

`tetris.sh` is structured into five logical layers inside a single self-contained script:

1. **Initialization and Terminal Setup**: Configures UTF-8 locale, validates minimum terminal dimensions (`LINES >= 28`, `COLS >= 80`), disables terminal echo (`stty -echo`), hides the cursor (`\033[?25l`), and registers `EXIT` and `WINCH` signal traps.
2. **Layout and Background Engine (`layout`, `bgbuild`, `fit_screen`)**: Calculates centered board coordinates (`BC`, `GT`), cell dimensions (`S`), and pre-renders the sky-and-hills backdrop into `$BG` so screen redraws remain fast.
3. **Input Subsystem (`getkey`, `mouse_on`, `mouse_off`)**: Reads raw single-character input with timeouts and decodes multi-byte ANSI escape sequences for arrow keys and SGR mouse events (`\033[<...M`).
4. **Game State Engine (`new_game`, `spawn`, `fits`, `down`, `rotate`, `place`, `save_score`)**: Manages the 10x20 board grid, collision checking, piece rotation, full-row clearing (+100 points per line), and high-score persistence.
5. **Renderer (`menu`, `draw`, `draw_buttons`, `title`)**: Buffers ANSI cursor-positioning sequences and color codes into a single string (`$out`) and flushes it with `printf` to minimize terminal flicker.

### Two-Tier Loop System

The game operates on a nested two-tier event loop:

```mermaid
flowchart TD
    A["Startup: stty -echo, hide cursor, bgbuild"] --> B["Outer Loop: Main Menu"]
    B --> C["Render menu + enable SGR mouse tracking"]
    C --> D["Inner Menu Loop: getkey 0.3s"]
    D -->|WINCH resize| B
    D -->|Arrow / Mouse / Shortcut| E{"Selected Action"}
    E -->|Start / Resume| F["Disable mouse, enter play()"]
    E -->|Quit| G["Break outer loop -> EXIT trap restores terminal"]
    F --> H["Game Loop: while true"]
    H --> I{"resized == 1?"}
    I -->|Yes| J["fit_screen + redraw background"]
    I -->|No| K["draw() board and side panel"]
    J --> K
    K --> L["getkey 0.5s (gravity tick)"]
    L -->|Key pressed| M["Handle Left / Right / Up / Down / Pause / Quit"]
    L -->|Timeout| N["down(): gravity step or place()"]
    L -->|Resize interrupt| O["Skip gravity step"]
    M --> P{"over == 1?"}
    N --> P
    O --> P
    P -->|No| H
    P -->|Yes| Q["save_score() -> return to Main Menu"]
    Q --> B
```

1. **Outer Loop (Main Menu Loop)**:
   - Draws the procedural background, ASCII-block `TETRIS` title, buttons (`Start new game`, `Resume`, `Quit`), and current high score.
   - Enables SGR mouse tracking and polls `getkey 0.3` until an action (`s`, `r`, or `q`) is chosen or a `SIGWINCH` resize occurs.
   - Disables mouse tracking before entering gameplay or exiting.

2. **Inner Loop (`play()` Game Loop)**:
   - Checks the `resized` flag; if set, recalculates layout and redraws the background.
   - Calls `draw()` to render the current board state, falling piece, score, and controls panel.
   - Waits up to `0.5` seconds in `getkey 0.5`:
     - **If a key is pressed**: Executes movement (`LEFT`, `RIGHT`), rotation (`UP`), soft drop (`DOWN`), pause (`p`/`P`/`ESC`), or quit (`q`/`Q`).
     - **If `getkey` times out**: Calls `down()`, applying one gravity step (moving the piece down one row, or locking it via `place()` if blocked).
     - **If interrupted by `WINCH`**: Skips the gravity step so resizing does not unfairly drop the piece.
   - When `over=1` (a newly spawned piece fails `fits`), saves the score if greater than zero and returns to the outer menu loop.

![Game Over Screen](assets/img/gameover.png)

   - Subsequent sessions read the top score directly from `~/.tetris_scores` and display it on the main menu:

![High Score Display](assets/img/highscore.png)

### Input and Signal Handling

- **Timed Raw Input**: `getkey` uses `IFS= read -rsn1 -t "$1"` to read without waiting for a newline and without blocking indefinitely, which drives the 0.5-second gravity tick directly in Bash.
- **Escape Sequence Parsing**: When `ESC` (`\033`) is read, `getkey` performs short `0.05s` reads to distinguish a standalone `Esc` press from arrow keys (`\033[A`..`D`) or SGR mouse sequences (`\033[<mb;mx;myM`).
- **Signal Traps**:
  - `trap 'resized=1' WINCH` flags terminal resize events asynchronously without corrupting mid-frame output.
  - `trap '...' EXIT` guarantees `stty echo`, mouse tracking off, color reset, cursor visibility (`\033[?25h`), and screen clear on any exit.

### Board Representation and Game Logic

- **1D Array Grid**: The 10x20 board (`W=10`, `H=20`) is stored in a flat indexed array `b` of 200 elements, where cell `(r, c)` maps to `b[r * W + c]`. Empty cells hold `0`; occupied cells hold piece color indices `1` through `7`.
- **Piece Geometry**: Each of the 7 pieces in `P` is stored as 4 `(row, col)` offset pairs.
- **Collision Detection (`fits`)**: Verifies all 4 blocks of a piece remain within `0 <= c < W`, `r < H`, and do not overlap any non-zero cell in `b`.
- **Rotation (`rotate`)**: Applies a 90-degree clockwise coordinate transform `(r, c) -> (c, 3 - r)` (skipped for the square `O` piece) and reverts to the previous state if `fits` fails.
- **Line Clearing (`place`)**: Locks the active piece into `b`, scans bottom-to-top for full rows, shifts upper rows downward, increments `score` by `100` per cleared line, and spawns the next random piece.

---

## Author

- **Name**: Md Showkotul Islam
- **ID**: 20255103058
