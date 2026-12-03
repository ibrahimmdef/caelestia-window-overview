#!/usr/bin/env python3
# Draws the terminal greeting: typed text on the left, "undefined" logo on the right.
# Called by ~/.config/fish/functions/fish_greeting.fish with the lines to show.
import os
import shutil
import signal
import sys
import textwrap
import time

LOGO = [
    r"                       __         ____  _                       __",
    r"  __  __  ____    ____/ / ___    / __/ (_)  ____    ___    ____/ /",
    r" / / / / / __ \  / __  / / _ \  / /_  / /  / __ \  / _ \  / __  /",
    r"/ /_/ / / / / / / /_/ / /  __/ / __/ / /  / / / / /  __/ / /_/ /",
    r"\__,_/ /_/ /_/  \__,_/  \___/ /_/    /_/ /_/ /_/  \___/  \__,_/",
]
LOGO_W = max(len(r) for r in LOGO)

TEXT_COLOR = "\033[1;38;2;80;220;100m"  # bold green
LOGO_COLOR = "\033[1;38;2;190;140;255m" # bold purple
ACCENT_COLOR = "\033[1;38;2;255;121;198m" # bold pink, for lines starting with @accent@
ACCENT = "@accent@"
RESET = "\033[0m"
CHAR_DELAY = 0.035                      # seconds per letter (~reading speed)
SENTENCE_PAUSE = 0.3                    # extra pause after . ? !
GAP = 4                                 # spaces between text and logo

# Ctrl-C or a closed pipe just stops the greeting quietly, no Python errors
signal.signal(signal.SIGINT, signal.SIG_DFL)
signal.signal(signal.SIGPIPE, signal.SIG_DFL)

# --- "greeting.py --projects": the 2 most recently worked-on projects (last 7 days)
# --- "greeting.py --projects --all": every project, newest first
# Output: name<TAB>path<TAB>last-touched-unix-time
PROJECT_DIRS = ["~/projects", "~/Projects"]
RECENT_DAYS = 7
SKIP = {"node_modules", ".git", "dist", "build", ".next", "target", "__pycache__"}


def last_touched(path):
    """Latest of: last git action, last staged change, last top-level file change."""
    newest = 0
    for f in (".git/logs/HEAD", ".git/index"):
        try:
            newest = max(newest, os.stat(os.path.join(path, f)).st_mtime)
        except OSError:
            pass
    try:
        for e in os.scandir(path):
            if e.name not in SKIP:
                newest = max(newest, e.stat(follow_symlinks=False).st_mtime)
    except OSError:
        pass
    return newest


if sys.argv[1:2] == ["--projects"]:
    show_all = "--all" in sys.argv
    cutoff = 0 if show_all else time.time() - RECENT_DAYS * 86400
    found = []
    for root in PROJECT_DIRS:
        root = os.path.expanduser(root)
        try:
            entries = list(os.scandir(root))
        except OSError:
            continue
        for e in entries:
            if e.is_dir() and not e.name.startswith("."):
                t = last_touched(e.path)
                if t >= cutoff:
                    found.append((t, e.name, e.path))
    found.sort(reverse=True)
    for t, name, path in (found if show_all else found[:2]):
        print(f"{name}\t{path}\t{int(t)}")
    sys.exit(0)

out = sys.stdout
cols = shutil.get_terminal_size().columns
paragraphs = sys.argv[1:]


line_colors = []


def wrap(width):
    """Wrap every paragraph; remember each wrapped line's color in line_colors."""
    lines = []
    line_colors.clear()
    for p in paragraphs:
        color = TEXT_COLOR
        if p.startswith(ACCENT):
            color, p = ACCENT_COLOR, p[len(ACCENT):]
        parts = textwrap.wrap(p, width) or [""]
        lines += parts
        line_colors.extend([color] * len(parts))
    return lines


# Side by side when there is room, otherwise logo on top, otherwise text only.
text_w = min(52, cols - LOGO_W - GAP - 1)
if text_w >= 30:
    mode = "side"
    text = wrap(text_w)
elif cols > LOGO_W:
    mode = "stack"
    text = wrap(max(cols - 1, 20))
else:
    mode = "text"
    text = wrap(max(cols - 1, 20))

# --- Press any key to skip -------------------------------------------------
# While typing, the terminal is put in "no echo, no line buffering" mode and we
# watch for a key press. The key is NOT read, so it stays queued and lands in
# your prompt as soon as the greeting is done.
skipped = False
saved_tty = None
if sys.stdin.isatty():
    import select
    import termios
    try:
        saved_tty = termios.tcgetattr(sys.stdin)
        quiet = termios.tcgetattr(sys.stdin)
        quiet[3] &= ~(termios.ICANON | termios.ECHO)
        termios.tcsetattr(sys.stdin, termios.TCSANOW, quiet)
    except termios.error:
        saved_tty = None


def restore_tty():
    if saved_tty is not None:
        termios.tcsetattr(sys.stdin, termios.TCSANOW, saved_tty)


def on_ctrl_c(*_):
    # Put the terminal back to normal before quitting, or typing stays invisible
    restore_tty()
    out.write(RESET + "\n")
    out.flush()
    os._exit(0)


signal.signal(signal.SIGINT, on_ctrl_c)


def wait(seconds):
    """Sleep, but stop early (and skip the rest) if a key is pressed."""
    global skipped
    if skipped:
        return
    if saved_tty is None:
        time.sleep(seconds)
        return
    ready, _, _ = select.select([sys.stdin], [], [], seconds)
    if ready:
        skipped = True


def type_out(s, color=TEXT_COLOR):
    out.write(color)
    for ch in s:
        out.write(ch)
        out.flush()
        wait(SENTENCE_PAUSE if ch in ".?!" else CHAR_DELAY)
    out.write(RESET)


try:
    if mode == "stack":
        for r in LOGO:
            out.write(LOGO_COLOR + r + RESET + "\n")
        out.write("\n")

    if mode == "side":
        rows = max(len(text), len(LOGO))
        top = (rows - len(LOGO)) // 2       # center the logo next to the text
        for i in range(rows):
            line = text[i] if i < len(text) else ""
            type_out(line, line_colors[i] if i < len(text) else TEXT_COLOR)
            j = i - top
            if 0 <= j < len(LOGO):
                out.write(" " * (text_w - len(line) + GAP) + LOGO_COLOR + LOGO[j] + RESET)
            out.write("\n")
            out.flush()
    else:
        for line, color in zip(text, line_colors):
            type_out(line, color)
            out.write("\n")
            out.flush()
finally:
    restore_tty()
