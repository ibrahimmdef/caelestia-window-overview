# p: list every project (newest first), pick one by number, then open the project menu.
function p -d "Pick a project and open it"
    set -l names
    set -l paths
    set -l now (date +%s)
    set -l i 0
    for row in (python3 ~/.config/fish/greeting.py --projects --all)
        set -l parts (string split \t -- $row)
        set i (math $i + 1)
        set -a names $parts[1]
        set -a paths $parts[2]

        # How long ago it was touched, in plain words
        set -l mins (math --scale=0 "($now - $parts[3]) / 60")
        if test $mins -lt 60
            set ago "$mins min ago"
        else if test $mins -lt 1440
            set ago (math --scale=0 $mins / 60)" h ago"
        else
            set ago (math --scale=0 $mins / 1440)" days ago"
        end

        set_color --bold be8cff; printf "  %2d " $i
        set_color normal; printf "%-28s" $parts[1]
        set_color brblack; printf "%-14s" $ago; set_color normal

        # Red note next to projects with uncommitted or unpushed work
        set -l note
        if test -d $parts[2]/.git
            set -l changed (git -C $parts[2] status --porcelain 2>/dev/null | string sub -s 4 | string replace -r '.* -> ' '')
            if test (count $changed) -gt 0
                set -l shown (for f in $changed[1..(math min 3, (count $changed))]; string match -r -- '[^/]+/?$' $f; end)
                # The longer it sits, the ruder it gets
                set -l days (math --scale=0 "($now - $parts[3]) / 86400")
                set -l prefix
                if test $days -ge 14
                    set prefix "rotting for $days days, asshole:"
                else if test $days -ge 3
                    set prefix "still not committed, asshole:"
                else
                    set prefix "commit this, asshole:"
                end
                set note "$prefix "(string join ", " $shown)
                test (count $changed) -gt 3; and set note "$note +"(math (count $changed) - 3)" more"
            end
            set -l ahead (git -C $parts[2] rev-list --count '@{u}..HEAD' 2>/dev/null)
            if test -n "$ahead"; and test $ahead -gt 0
                set -l push "push your $ahead commits, asshole"
                test -n "$note"; and set note "$note · $push"; or set note $push
            end
        end
        if test -n "$note"
            set_color --bold ff5555; echo -n $note; set_color normal
        end
        echo
    end

    if test $i -eq 0
        echo "No projects found in ~/projects or ~/Projects."
        return 1
    end

    read -P "Which one? (number, Enter to cancel) > " pick
    if string match -qr '^[0-9]+$' -- $pick; and test $pick -ge 1 -a $pick -le $i
        __project_menu $names[$pick] $paths[$pick]
    end
end
