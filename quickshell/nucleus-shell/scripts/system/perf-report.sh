#!/usr/bin/env bash
# Where does the shell's CPU and memory go?
#
#   perf-report.sh [seconds] [--pid PID]
#
# Samples every thread of the running shell for <seconds> (default 5) and prints:
#   * per-thread CPU (thread names tell you what they do:
#       QSGRenderThread = drawing a window, QQmlThread = loading QML, "quickshell" = the GUI/JS thread,
#       other names = Qt/Mesa workers)
#   * memory, thread count
#   * the busiest processes on the machine (is it the compositor?)
#   * the layer-shell surfaces the compositor knows about (niri / Hyprland)
#
# Run it while the machine is idle, then again while you do whatever feels slow.

SECS=5
PID=""
while [ $# -gt 0 ]; do
    case "$1" in
        --pid) PID="$2"; shift 2 ;;
        ''|*[!0-9]*) echo "usage: perf-report.sh [seconds] [--pid PID]"; exit 2 ;;
        *) SECS="$1"; shift ;;
    esac
done

if [ -z "$PID" ]; then
    # the quickshell process that runs this shell
    for p in $(pgrep -x quickshell; pgrep -x qs); do
        if tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -q "nucleus-shell"; then PID="$p"; break; fi
    done
fi
if [ -z "$PID" ] || [ ! -d "/proc/$PID/task" ]; then
    echo "Could not find the running shell (is it started with -c nucleus-shell?). Use --pid PID."
    exit 1
fi

TCK=$(getconf CLK_TCK 2>/dev/null || echo 100)

# prints "tid<TAB>name<TAB>ticks" for every thread
snapshot() {
    local f stat comm rest
    for f in /proc/"$PID"/task/*/stat; do
        stat=$(cat "$f" 2>/dev/null) || continue
        comm=${stat#*(}; comm=${comm%)*}
        rest=${stat##*) }
        set -- $rest
        printf '%s\t%s\t%s\n' "$(basename "$(dirname "$f")")" "$comm" "$(( ${12} + ${13} ))"
    done
}

echo "Shell PID $PID, sampling $SECS s ..."
A=$(snapshot); sleep "$SECS"; B=$(snapshot)

echo
echo "== Threads (CPU as % of ONE core) =="
printf '%7s  %-22s %s\n' "TID" "NAME" "CPU%"
join -t $'\t' <(echo "$A" | sort -t $'\t' -k1,1) <(echo "$B" | sort -t $'\t' -k1,1) 2>/dev/null \
  | awk -F'\t' -v tck="$TCK" -v secs="$SECS" '{ d=($5-$3); printf "%7s  %-22s %.1f\n", $1, $4, d*100/(tck*secs) }' \
  | sort -k3,3 -nr | head -15

TOTAL=$(join -t $'\t' <(echo "$A" | sort -t $'\t' -k1,1) <(echo "$B" | sort -t $'\t' -k1,1) 2>/dev/null \
  | awk -F'\t' -v tck="$TCK" -v secs="$SECS" '{ s+=($5-$3) } END { printf "%.1f", s*100/(tck*secs) }')
echo "-- total for the shell: ${TOTAL}% of one core"

echo
echo "== Memory =="
grep -E "VmRSS|RssAnon|RssFile|RssShmem|Threads" "/proc/$PID/status" | sed 's/\t/ /g;s/  */ /g'

echo
echo "== Busiest processes right now =="
ps -eo pid,pcpu,pmem,comm --sort=-pcpu | head -6

echo
echo "== Layer-shell surfaces the compositor sees =="
if command -v niri >/dev/null 2>&1 && niri msg layers >/tmp/.nucleus-layers 2>/dev/null; then
    grep -iE "namespace|layer|output" /tmp/.nucleus-layers | grep -iE "nucleus|quickshell|Output|Layer" | head -60
    rm -f /tmp/.nucleus-layers
elif command -v hyprctl >/dev/null 2>&1; then
    hyprctl layers 2>/dev/null | grep -iE "nucleus|quickshell|Layer level|monitor" | head -60
else
    echo "(no niri / hyprctl found)"
fi

cat <<'TXT'

== How to read this ==
* Mostly QSGRenderThread busy  -> something is repainting a window a lot (animation, per-second tick).
* The "quickshell" (GUI) thread busy -> JavaScript / bindings / processes (polling, event storms).
* Compositor (niri / Hyprland) high while the shell is low -> look at the surface list: many big
  translucent full-screen surfaces cost the compositor on every redraw.
* To see the renderer in use (software rendering = "llvmpipe"), start the shell with:
      QSG_INFO=1 quickshell -c nucleus-shell 2>&1 | grep -i -E "renderer|backend|llvmpipe"
* To compare render loops: QSG_RENDER_LOOP=basic quickshell -c nucleus-shell
TXT
