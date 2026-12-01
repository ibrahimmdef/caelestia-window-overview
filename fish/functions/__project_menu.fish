# Project menu used by p, p1 and p2.
# Goes into the project, shows its git status, then offers Claude / VS Code / dev server.
# Usage: __project_menu <name> <path>
function __project_menu -a name path -d "Open a project: status, Claude, VS Code, dev server"
    cd $path; or return

    set_color --bold 50dc64
    echo "You're in $name."
    set_color normal
    __project_status

    set -l dev (__project_dev_cmd)

    # Each option in its own color
    echo -n "  "; set_color --bold be8cff; echo -n "[c]"; set_color normal; echo " Claude, continue last conversation"
    echo -n "  "; set_color --bold 64b4ff; echo -n "[n]"; set_color normal; echo " Claude, new conversation"
    echo -n "  "; set_color --bold 50dc64; echo -n "[v]"; set_color normal; echo " open in VS Code"
    echo -n "  "; set_color --bold ffb450; echo -n "[b]"; set_color normal; echo " both: VS Code + continue Claude here"
    if test -n "$dev"
        echo -n "  "; set_color --bold ff7a90; echo -n "[d]"; set_color normal; echo " run dev server ($dev)"
    end
    echo -n "  "; set_color brblack; echo "[Enter] just stay here"; set_color normal

    read -n 1 -P "> " answer
    switch $answer
        case c C
            claude --continue
        case n N
            claude
        case v V
            code .
        case b B
            code .
            claude --continue
        case d D
            test -n "$dev"; and eval $dev
    end
end

# One dim line: branch, uncommitted changes, unpushed commits, last commit time.
function __project_status
    if not git rev-parse --is-inside-work-tree &>/dev/null
        set_color brblack; echo "  (not a git repo)"; set_color normal
        return
    end
    set -l info
    set -l branch (git branch --show-current 2>/dev/null)
    test -n "$branch"; and set -a info "branch $branch"

    set -l changed (git status --porcelain 2>/dev/null | count)
    if test $changed -gt 0
        set -a info "$changed uncommitted"
    else
        set -a info "clean"
    end

    set -l ahead (git rev-list --count '@{u}..HEAD' 2>/dev/null)
    test -n "$ahead"; and test $ahead -gt 0; and set -a info "$ahead unpushed"

    set -l last (git log -1 --format=%cr 2>/dev/null)
    test -n "$last"; and set -a info "last commit $last"

    set_color brblack
    echo "  "(string join " · " $info)
    set_color normal

    # And a little nudge if there is work lying around
    set -l nag
    if test $changed -gt 0
        set nag "Uncommitted changes. Commit your shit before you lose it."
    else if test -n "$ahead"; and test $ahead -gt 0
        set nag "Unpushed commits. Push them, your laptop is not a backup."
    end
    if test -n "$nag"
        set_color --bold ff7a90; echo "  $nag"; set_color normal
    end
end

# Prints the command that starts this project's dev server, or nothing.
function __project_dev_cmd
    if test -f package.json
        set -l script (python3 -c '
import json
try:
    s = json.load(open("package.json")).get("scripts", {})
except Exception:
    s = {}
print("dev" if "dev" in s else "start" if "start" in s else "")')
        test -z "$script"; and return
        set -l pm npm
        if test -f bun.lockb -o -f bun.lock
            set pm bun
        else if test -f pnpm-lock.yaml
            set pm pnpm
        else if test -f yarn.lock
            set pm yarn
        end
        echo "$pm run $script"
    else if test -f Cargo.toml
        echo "cargo run"
    else if test -f manage.py
        echo "python manage.py runserver"
    else if test -f go.mod
        echo "go run ."
    end
end
