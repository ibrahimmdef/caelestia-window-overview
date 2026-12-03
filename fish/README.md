# Fish terminal extras

A rude but useful fish setup that goes with the Caelestia desktop.

> Warning: the roasts swear a lot.

## What you get

- **Roasts for wrong commands.** Type a command that doesn't exist and it insults you, then tells you the right one (`gti status` → `git status`). It gets worse with every mistake in a row:
  1. light sarcasm
  2. "are you drunk?"
  3. swearing, plus career advice (go work at Starbucks)
  4. go to sleep
  5. and up: threatens to shut the system down (it only threatens)

  The streak resets after any command that works. It only runs in a terminal you type in, so scripts and `fish -c` are not affected.
- **Greeting.** A JARVIS-style greeting with an `undefined` logo. It roasts you by time of day and brings up things it knows about you: yesterday's typo count, how often you open terminals, your last commit, how long a project has been going. After 8 PM it always asks if you're drunk. It types at reading speed; press any key to skip straight to the prompt (the key is kept).
- **Recent projects.** The greeting lists the projects you touched in the last 7 days. Type `p1` / `p2` to open one.
- **`p`**: lists every project in `~/projects` and `~/Projects`, newest first. Projects with uncommitted or unpushed work get a red note with the changed files.
- **Project menu** (from `p`, `p1`, `p2`): shows branch / uncommitted / last commit, then:
  - `c`: Claude Code, continue last conversation
  - `n`: Claude Code, new conversation
  - `v`: open in VS Code
  - `b`: VS Code + Claude Code together
  - `d`: run the dev server (`npm`/`pnpm`/`yarn`/`bun run dev`, `cargo run`, Django, Go)

## Install

Needs fish and python3. Back up your own `fish_greeting.fish` first if you have one.

```bash
cp fish/functions/*.fish ~/.config/fish/functions/
cp fish/greeting.py ~/.config/fish/
```

Open a new terminal.

## Change things

- Roast lines: the lists at the top of `fish_command_not_found.fish`
- Greeting lines: the lists in `fish_greeting.fish`
- Logo, colours, typing speed: the top of `greeting.py`
- Project folders: `PROJECT_DIRS` in `greeting.py`
