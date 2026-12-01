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
RESET = "\033[0m"
TYPE_SECONDS = 3.1                      # how long the text takes to type out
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


def wrap(width):
    lines = []
    for p in paragraphs:
        lines += textwrap.wrap(p, width) or [""]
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

delay = TYPE_SECONDS / max(sum(len(t) for t in text), 1)


def type_out(s):
    out.write(TEXT_COLOR)
    for ch in s:
        out.write(ch)
        out.flush()
        time.sleep(delay)
    out.write(RESET)


if mode == "stack":
    for r in LOGO:
        out.write(LOGO_COLOR + r + RESET + "\n")
    out.write("\n")

if mode == "side":
    rows = max(len(text), len(LOGO))
    top = (rows - len(LOGO)) // 2       # center the logo next to the text
    for i in range(rows):
        line = text[i] if i < len(text) else ""
        type_out(line)
        j = i - top
        if 0 <= j < len(LOGO):
            out.write(" " * (text_w - len(line) + GAP) + LOGO_COLOR + LOGO[j] + RESET)
        out.write("\n")
        out.flush()
else:
    for line in text:
        type_out(line)
        out.write("\n")
        out.flush()
