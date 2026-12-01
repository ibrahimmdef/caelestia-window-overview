# Greets you when a terminal opens: lightly sarcastic text on the left,
# "undefined" logo on the right (~3.5 seconds). Drawing is in ~/.config/fish/greeting.py
# The old greeting (Caelestia logo + fastfetch) is in fish_greeting.fish.bak
function fish_greeting
    set -l hour (date +%-H)

    # One line from each group = 6 lines (7 late at night). Keep each line short.
    set -l hello \
        "Oh, you again. Hi." \
        "Look who decided to be productive." \
        "Welcome back. The bugs missed you." \
        "Back so soon? The code is still broken."

    set -l mood \
        "I was just starting to enjoy the quiet." \
        "Mark the calendar, it's a rare day." \
        "Let's pretend you know what you're doing." \
        "Don't worry, I've lowered my expectations."

    set -l rules \
        "Try not to break anything today." \
        "Write code. Don't just stare at Stack Overflow." \
        "It worked yesterday. Keep it that way." \
        "Your projects are fragile. So is my patience."

    set -l rules2 \
        "Read the command before you rm -rf." \
        "Commit before you do something clever." \
        "Sudo is not a personality trait." \
        "Google it before you panic. Then panic."

    set -l tip \
        "Tests exist. Try them sometime." \
        "Save often. You know why." \
        "Push when it works, not when you hope it works." \
        "If it compiles, don't celebrate yet."

    set -l go \
        "Not drunk? Great, access granted." \
        "Alright. Impress me." \
        "Go on, show me what you got." \
        "Coffee ready? Fine. Let's go."

    # After 8 PM (and until 5 AM) the last line always asks if you're drunk
    set -l drunk \
        "Late coding session. Are you drunk? Be honest." \
        "Coding at this hour, huh? How many drinks so far?" \
        "Are you drunk? Yes or no. Don't lie to me." \
        "Sober? At this hour? I seriously doubt it."
    if test $hour -ge 20 -o $hour -lt 5
        set go $drunk
    end

    set -l lines
    for group in hello mood rules rules2 tip go
        set -l options $$group
        set -a lines $options[(random 1 (count $options))]
    end

    # Late night: one extra line
    if test $hour -lt 5
        set -a lines "It's $hour AM. Bold of you to code at this hour."
    end

    # Recent projects (last 7 days, up to 2). Type p1 / p2 to jump into one.
    set -l names
    for row in (python3 ~/.config/fish/greeting.py --projects)
        set -l parts (string split \t -- $row)
        set -a names $parts[1]
        set -l i (count $names)
        function p$i --inherit-variable parts -d "Open a recent project"
            __project_menu $parts[1] $parts[2]
        end
    end
    switch (count $names)
        case 1
            set -a lines "" "Lately you've been on $names[1]." "Back to it? Type p1."
        case 2
            set -a lines "" "Lately: $names[1] and $names[2]." "Which one are you breaking today? p1 or p2?"
    end
    test (count $names) -gt 0; and set -a lines "All projects: type p."

    python3 ~/.config/fish/greeting.py $lines
end
