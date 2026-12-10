#!/usr/bin/env bash
# Staged end-to-end checks for the s390x binary. Runs inside the runtime container (see run-container.sh).
# Usage: zstage.sh <stage> <provider/model>
#   1     --version and --help
#   2     one prompt end to end
#   3     built-in tools: bash, write, edit, read, grep, glob
#   4     sessions: --title, resume with -s, session list
#   long  a single tool call held open past Node fetch's 300 s headers timeout
# Results append to $RESULTS/STATUS (default /work/results); each stage writes its own logs next to it.
# Run detached so an ssh drop does not end it:
#   podman exec -d <ctr> bash -c 'setsid nohup bash zstage.sh 3 <model> > /work/results/driver.log 2>&1 < /dev/null'
set -uo pipefail
stage=${1:?usage: zstage.sh <stage> <provider/model>}
model=${2:-}
R=${RESULTS:-/work/results}
P=${PROJECT:-/work/proj}
mkdir -p "$R" "$P"
log() { echo "$(date '+%F %T %Z') stage$stage $*" | tee -a "$R/STATUS"; }
run() { timeout "$1" opencode run ${model:+-m "$model"} --format json "${@:2}"; }

case $stage in
1)
  opencode --version > "$R/s1-version.txt" 2>&1
  log "version rc=$? $(head -c 200 "$R/s1-version.txt" | tr '\n' ' ')"
  opencode --help > "$R/s1-help.txt" 2>&1
  log "help rc=$? lines=$(wc -l < "$R/s1-help.txt")"
  ;;
2)
  cd "$P"
  run 600 "Reply with exactly: OK-Z" > "$R/s2-run.jsonl" 2> "$R/s2-run.err"
  log "run rc=$? events=$(wc -l < "$R/s2-run.jsonl") ok_text=$(grep -c 'OK-Z' "$R/s2-run.jsonl")"
  ;;
3)
  cd "$P"
  rm -f z-edit.txt
  run 900 --title z-tools \
    "Do these steps using your tools, then stop: 1) run the shell command 'uname -m'. 2) create the file z-edit.txt containing the single line 'alpha'. 3) edit z-edit.txt so the line reads 'alpha beta'. 4) read z-edit.txt back. 5) grep this directory for the word 'needle'. 6) glob for '**/*.py'. Finally reply with the uname output, the final file content, the grep match file, and the glob result." \
    > "$R/s3-run.jsonl" 2> "$R/s3-run.err"
  log "run rc=$? s390x_seen=$(grep -c s390x "$R/s3-run.jsonl") file='$(cat z-edit.txt 2>/dev/null)'"
  ;;
4)
  cd "$P"
  run 600 --title z-session "Remember the code word ZEBRA-42. Reply only: stored." > "$R/s4-a.jsonl" 2> "$R/s4-a.err"
  sid=$(grep -o '"sessionID":"[^"]*"' "$R/s4-a.jsonl" | head -1 | cut -d'"' -f4)
  log "first session=$sid"
  run 600 -s "$sid" "What was the code word? Reply with it only." > "$R/s4-b.jsonl" 2> "$R/s4-b.err"
  log "resume rc=$? zebra_seen=$(grep -c ZEBRA-42 "$R/s4-b.jsonl")"
  opencode session list > "$R/s4-list.txt" 2>&1
  log "list rc=$? titled=$(grep -c z-session "$R/s4-list.txt")"
  ;;
long)
  cd "$P"
  run 900 --title z-long \
    "Use the bash tool to run exactly: sleep 330 && echo SLEPT  (set the tool timeout to 400000 ms). Then reply with only the word DONE." \
    > "$R/long-run.jsonl" 2> "$R/long-run.err"
  log "run rc=$? slept=$(grep -c SLEPT "$R/long-run.jsonl") done=$(grep -c DONE "$R/long-run.jsonl") fetch_failed=$(grep -c 'fetch failed' "$R/long-run.jsonl" "$R/long-run.err" | awk -F: '{s+=$2} END {print s}')"
  ;;
*)
  echo "unknown stage $stage" >&2
  exit 2
  ;;
esac
