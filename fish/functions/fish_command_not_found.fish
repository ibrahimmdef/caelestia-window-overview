# Roasts you when you type a command that doesn't exist.
#   1st mistake   -> "yeah, I know you"
#   2nd mistake   -> "are you drunk", insults
#   3rd           -> sarcastic swearing, go work at Starbucks
#   4th           -> go to sleep
#   5th and up    -> threatens to shut the system down
# The streak resets after any command that works.
# Replies are typed out live, like someone is answering you.

# Prints text letter by letter. Usage: __roast_say <color> <text>
function __roast_say
    python3 -c '
import sys, time, random, shutil, textwrap
color, text = sys.argv[1], sys.argv[2]
out = sys.stdout
# "typing..." pause before the reply starts
for i in range(3):
    out.write("\033[2m.\033[0m"); out.flush(); time.sleep(0.12)
out.write("\r   \r")
# Break long lines on whole words to fit the terminal width
width = max(shutil.get_terminal_size().columns - 1, 20)
for part in textwrap.wrap(text, width) or [""]:
    out.write(color)
    for ch in part:
        out.write(ch); out.flush()
        time.sleep(0.25 if ch in ".?!" else random.uniform(0.012, 0.03))
    out.write("\033[0m\n"); out.flush()' $argv[1] $argv[2]
end

# Picks a line from a list without repeating, until every line has been shown once.
# Usage: __roast_pick <list-name> <lines...>
function __roast_pick
    set -l name __roast_seen_$argv[1]
    set -l lines $argv[2..-1]
    set -q $name; or set -g $name
    set -l unused
    for i in (seq (count $lines))
        contains $i $$name; or set -a unused $i
    end
    if test (count $unused) -eq 0
        set -g $name
        set unused (seq (count $lines))
    end
    set -l pick $unused[(random 1 (count $unused))]
    set -a $name $pick
    echo $lines[$pick]
end

function fish_command_not_found
    # Only roast in a terminal you're typing in. Scripts and `fish -c`
    # get the plain error instantly, with no delay.
    if not status is-interactive
        echo "fish: Unknown command: $argv[1]" >&2
        return 127
    end

    set -g ROAST_COUNT (math (set -q ROAST_COUNT; and echo $ROAST_COUNT; or echo 0) + 1)

    # Remember the date of every typo, so the greeting can bring it up later
    set -l state ~/.local/state/fish-roast
    mkdir -p $state
    date +%F >> $state/typos
    set -l cmd $argv[1]
    set -l n $ROAST_COUNT
    set -l hour (date +%-H)

    # 1st mistake: "yeah, I know you"
    set -l tier1 \
        "'$cmd'? Yeah, I knew this was coming, dumbass." \
        "First fuck-up of the night. Right on schedule." \
        "'$cmd'. Classic fucking you." \
        "You didn't even look at the keyboard, did you, idiot?" \
        "'$cmd'? Wow. Off to a shit start already." \
        "Typing with one eye open again? Pathetic."

    # 2nd mistake: are you drunk
    set -l tier2 \
        "Are you drunk? Yes. Be honest. You're fucking drunk." \
        "Twice. You stupid asshole. Don't even try to explain." \
        "'$cmd' again? You stupid fucking asshole." \
        "How many drinks tonight? Too many, obviously, you dumb shit." \
        "You're the reason senior devs have drinking problems, you prick." \
        "Stack Overflow didn't die because of AI. It died because of idiots like you." \
        "Two in a row. Your brain left the chat, didn't it?"

    # 3rd mistake: no more mercy, career advice
    set -l tier3 \
        "Three in a row. This is exactly why nobody lets you near production." \
        "Fucking hell, '$cmd'? You do this shit every single time." \
        "Go work at Starbucks. Coding is not for you. It never was." \
        "Coding is not for you, asshole. Starbucks is hiring." \
        "Every senior dev who's seen your code drinks now. Every. Single. One." \
        "Three times. And you still wonder why your projects never fucking ship." \
        "'$cmd'. Same shit as last night. You never learn, do you?" \
        "Be honest, you'd make a better barista than a developer. Actually no, you'd fuck that up too." \
        "Holy shit, you're actually getting worse."

    # 4th mistake: go to sleep
    set -l bedtime \
        "Four. That's it. Go to sleep, asshole, before you sudo rm -rf your whole fucking system." \
        "Bed. NOW. Before you delete /usr and cry about Linux." \
        "Close the laptop and go the fuck to sleep. You're done for today." \
        "Go to sleep before you reboot into a black screen and lose everything, asshole." \
        "Enough. Shut the laptop, go to bed. Your projects will thank me."

    # 5th mistake and up: you didn't go to sleep. Now it gets ugly.
    set -l tier4 \
        "I told you to go to sleep. Do it again and I'm shutting this fucking system down myself." \
        "You're still here? One more and I pull the plug. I'm not joking." \
        "$n fuck-ups. Next one, I kill the terminal. Try me." \
        "Go fuck yourself. Then go to bed. In that order." \
        "Are you deaf? BED. One more typo and I'm turning this shit off." \
        "I said sleep. You said '$cmd'. Last warning, asshole." \
        "$n in a row. I'm this close to running shutdown on you." \
        "Get the fuck out of my terminal. Next one, I shut everything down."

    # Late night? Then it knows exactly what's going on.
    if test $hour -lt 5
        set -a tier2 "It's $hour AM. You're drunk as shit. Don't even try to deny it."
        set -a tier3 "It's $hour AM and you're still fucking this up. Of course you are."
        set -a bedtime "It's $hour AM. Go the fuck to sleep. Now."
        set -a tier4 "It's $hour AM, I told you to sleep, and you typed '$cmd'. Next one, I shut it all down."
    end

    switch $n
        case 1
            set msg (__roast_pick tier1 $tier1)
        case 2
            set msg (__roast_pick tier2 $tier2)
        case 3
            set msg (__roast_pick tier3 $tier3)
        case 4
            set msg (__roast_pick bedtime $bedtime)
        case '*'
            set msg (__roast_pick tier4 $tier4)
    end

    set -l color (test $n -ge 4; and echo '\033[1;31m'; or echo '\033[1;91m')
    __roast_say (printf $color) $msg

    # Find the closest real command (PATH binaries + fish functions/builtins)
    set -l fix (begin; functions -a; builtin -n; end | python3 -c '
import sys, os, difflib
cmds = {l.strip() for l in sys.stdin if l.strip()}
for d in os.environ.get("PATH", "").split(":"):
    try:
        cmds.update(f for f in os.listdir(d) if os.access(os.path.join(d, f), os.X_OK))
    except OSError:
        pass
typo = sys.argv[1]
# Swapped letters (gti -> git) beat everything else
swaps = sorted((c for c in cmds if c != typo and sorted(c) == sorted(typo)), key=len)
m = swaps[:1] or difflib.get_close_matches(typo, sorted(cmds), n=1, cutoff=0.6)
print(m[0] if m else "")' $cmd)

    if test -n "$fix"
        set -l f (string join -- " " $fix $argv[2..-1])
        set -l hints
        switch $n
            case 1
                set hints \
                    "It's '$f'. Obviously, dumbass." \
                    "'$f'. You knew that, idiot." \
                    "'$f'. Slow the fuck down." \
                    "'$f'. Eyes on the keyboard, genius."
            case 2
                set hints \
                    "It's '$f'. Put the fucking drink down first." \
                    "'$f'. Sober people get it on the first fucking try." \
                    "'$f'. Open both eyes, asshole." \
                    "It's '$f'. Read it twice, then type it."
            case 3
                set hints \
                    "It's '$f'. FUCKING '$f'. You type it every damn day." \
                    "'$f'. You've typed this a thousand fucking times." \
                    "'$f'. Same as yesterday, you absolute idiot." \
                    "Jesus fucking Christ. '$f'."
            case 4
                set hints \
                    "'$f'. But you're not typing it. You're going to bed." \
                    "It's '$f'. Doesn't matter. Sleep." \
                    "'$f'. Tomorrow. Not now." \
                    "Fine. '$f'. Then fuck off to bed."
            case '*'
                set hints \
                    "'$f'. Last time I'm telling you anything tonight." \
                    "It's '$f'. Type it right or I turn this off." \
                    "'$f'. One more mistake and the terminal goes dark." \
                    "'$f'. And that's your final warning."
        end
        __roast_say (printf '\033[36m') (__roast_pick hints(math min $n, 5) $hints)
    else
        set -l lost \
            "What the fuck was that? You don't even know, do you?" \
            "That's not a typo. That's you, drunk as shit." \
            "No idea what that was. Neither do you, dumbass." \
            "Not even fucking close. How much did you drink?"
        __roast_say (printf '\033[36m') (__roast_pick lost $lost)
    end
end

# Reset the streak after any command that wasn't "not found"
function __roast_reset --on-event fish_postexec
    test $status -ne 127; and set -g ROAST_COUNT 0
end
