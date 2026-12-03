# Greets you when a terminal opens: a JARVIS-style roast that knows your habits,
# "undefined" logo on the right. Types at reading speed; press any key to skip. Drawing is in ~/.config/fish/greeting.py
# The old greeting (Caelestia logo + fastfetch) is in fish_greeting.fish.bak
function fish_greeting
    set -l hour (date +%-H)
    set -l now (date +%s)
    set -l today (date +%F)
    set -l yesterday (date -d yesterday +%F)
    set -l weekday (date +%u)   # 1 = Monday ... 7 = Sunday
    # Your name, from your login (ibrahim -> Ibrahim)
    set -l me (string sub -l 1 -- $USER | string upper)(string sub -s 2 -- $USER)

    set -l state ~/.local/state/fish-roast
    mkdir -p $state

    # ---- 1. Opener, by time of day ----
    set -l hello
    if test $hour -ge 5 -a $hour -lt 12
        set hello \
            "Good morning, genius. And I mean that sarcastically. Coffee first, mistakes second." \
            "Good morning, $me. Asshole, as always. Let's see what you break before lunch." \
            "Rise and shine, $me. Systems are online. You're not, but we work with what we have."
    else if test $hour -ge 12 -a $hour -lt 17
        set hello \
            "Good afternoon, $me. Nice of you to finally wake up. Half the day is gone, no pressure." \
            "Afternoon, asshole. The morning gave up on you, so the afternoon is all yours." \
            "Oh look, the genius is awake. Good afternoon, $me. The bugs waited for you, how sweet."
    else if test $hour -ge 17 -a $hour -lt 20
        set hello \
            "Good evening, $me. Our resident genius. Allegedly. Nobody has seen proof yet." \
            "Evening, $me. Ready to ruin another night of sleep for code you will rewrite tomorrow?" \
            "Good evening, asshole. The usual disappointments? I already set them up for you."
    else
        set hello \
            "Still up, $me? Of course you are. Normal people are asleep. You are not normal people." \
            "Welcome back, genius. Sleep is for people with working code, so I see why you are here." \
            "Ah, $me on the night shift again. Of course, asshole. Who needs a sleep schedule anyway?"
    end

    # ---- 2. Things it actually knows about you ----
    set -l facts

    # When you last opened a terminal
    if test -f $state/last-open
        set -l gap (math --scale=0 "($now - "(cat $state/last-open)") / 60")
        if test $gap -ge 2880
            set -a facts "Back after "(math --scale=0 $gap / 1440)" days, $me. Missed me, or did your code miss you? Neither, probably."
        else if test $gap -lt 2
            set -a facts "Another terminal already? You opened one a minute ago. Commitment issues, or did you forget what you were doing?"
        else if test $gap -lt 10
            set -a facts "Another terminal already? You opened one $gap minutes ago. Commitment issues, or did you forget what you were doing?"
        end
    end
    echo $now > $state/last-open

    # How many commands you botched yesterday / today
    if test -f $state/typos
        set -l y (string match -e -- $yesterday < $state/typos | count)
        set -l t (string match -e -- $today < $state/typos | count)
        test $y -ge 3; and set -a facts "Yesterday you botched $y commands, $me. I counted every single one. Let's not beat that record today."
        test $t -ge 3; and set -a facts "$t typos today already, $me. Impressive. Not in a good way. Maybe look at the keyboard this time."
        # Keep the log small: only the last 30 days
        set -l keep (date -d '30 days ago' +%Y%m%d)
        string match -r -- '^\d{4}-\d{2}-\d{2}$' < $state/typos | while read -l d
            test (string replace -a -- - '' $d) -gt $keep; and echo $d
        end > $state/typos.tmp
        mv $state/typos.tmp $state/typos
    end

    # Your latest commit and how long the newest project has been going
    set -l recent (python3 ~/.config/fish/greeting.py --projects)
    if test (count $recent) -gt 0
        set -l top (string split \t -- $recent[1])
        set -l msg (git -C $top[2] log -1 --format=%s 2>/dev/null)
        test -n "$msg"; and set -a facts "Your last commit on $top[1]: \"$msg\". Groundbreaking. The world will never be the same."
        set -l first (git -C $top[2] log --reverse --format=%ct 2>/dev/null | head -1)
        if test -n "$first"
            set -l age (math --scale=0 "($now - $first) / 86400")
            test $age -ge 3; and set -a facts "Day $age of $top[1]. 'Almost done', right? You said that last week too, genius."
        end
    end

    # Day of the week
    switch $weekday
        case 1
            set -a facts "Monday, $me. Your code is as tired as you are, and neither of you wants to be here."
        case 5
            set -a facts "Friday, $me. Do not deploy anything. I'm begging you. Let the weekend live."
        case 6 7
            set -a facts "Coding on the weekend, $me? No social life confirmed. At least your terminal still talks to you."
    end

    # Fallbacks, so there is always something to say
    set -a facts \
        "Running diagnostics... $me is still not a senior dev. Rerunning... nope, still not." \
        "Systems at 100%. Your skills at roughly 12%, and that's on a good day."

    # ---- 3. A rule and a sign-off ----
    set -l rules \
        "Try not to break anything today. I know, big ask. Just humor me for once." \
        "Read the command before you rm -rf, genius. Twice. Out loud if you have to." \
        "Commit before you do something clever. Or stupid. With you it's usually the same thing." \
        "Tests exist, $me. You've heard of them, right? They're the things you keep promising to write later."

    set -l go \
        "Coffee ready? Fine. Let's go, and try to make it count this time." \
        "Alright. Impress me. I'll wait. I've gotten very good at waiting." \
        "Not drunk? Great, access granted. Don't make me regret it." \
        "Go on, $me. Show me what you got. The bar is low, try not to trip over it."

    # After 8 PM (and until 5 AM) the last line always asks if you're drunk
    if test $hour -ge 20 -o $hour -lt 5
        set go \
            "Late coding session. Are you drunk, $me? Be honest. Your commit history will tell me anyway." \
            "Coding at this hour, huh? How many drinks so far? Don't round down." \
            "Are you drunk? Yes or no. Don't lie to me, $me. I can see your typos." \
            "Sober? At this hour? I seriously doubt it. Prove me wrong, genius."
    end

    # Pick: opener, two different facts, a rule, a sign-off
    set -l lines $hello[(random 1 (count $hello))]
    set -l a (random 1 (count $facts))
    set -a lines $facts[$a]
    set -e facts[$a]
    set -a lines $facts[(random 1 (count $facts))]
    set -a lines $rules[(random 1 (count $rules))]
    set -a lines $go[(random 1 (count $go))]

    # Late night: one extra line
    if test $hour -lt 5
        set -a lines "It's $hour AM, $me. Bold of you to code at this hour. Bolder to think it will work."
    end

    # Recent projects (last 7 days, up to 2). Type p1 / p2 to jump into one.
    set -l names
    for row in $recent
        set -l parts (string split \t -- $row)
        set -a names $parts[1]
        set -l i (count $names)
        function p$i --inherit-variable parts -d "Open a recent project"
            __project_menu $parts[1] $parts[2]
        end
    end
    switch (count $names)
        case 1
            set -a lines "" "@accent@Lately you've been on $names[1]." "@accent@Back to it? Type p1."
        case 2
            set -a lines "" "@accent@Lately: $names[1] and $names[2]." "@accent@Which one are you breaking today? p1 or p2?"
    end
    test (count $names) -gt 0; and set -a lines "@accent@All projects: type p."

    python3 ~/.config/fish/greeting.py $lines
end
