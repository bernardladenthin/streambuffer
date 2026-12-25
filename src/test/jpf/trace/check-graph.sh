#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
#
# SPDX-License-Identifier: Apache-2.0
#
# Roadmap A18: every interleaving JPF explores of one scenario is a run of the model.
#   1. JPF runs JpfTraceHarness over the instrumented class of A6 (TracedClassDump's output), with
#      state matching, and GraphExport writes the state graph, each transition labelled with the
#      accesses it logged;
#   2. graphmin.py reduces it to the minimal deterministic automaton over those events, a module of
#      TraceGraph.tla;
#   3. TLC dumps the product of that automaton and the trace acceptance of TraceStreamBuffer.tla;
#   4. GraphCheck.java decides, by a subset construction, whether every word of the automaton is
#      accepted; an empty set of model states is a counterexample, printed as its word. It is
#      graphcheck.py (the reference) in at most about 70 bytes per product state instead of
#      about 700; with zstd on the path TLC's dump goes through it into product.dot.zst (S6A:
#      3.32 GB to 0.22 GB, 15:1).
# With "controls" it also checks that the chain fails where it must: a model whose writer never
# signals, a corrupted returned byte, a class whose reads (readSingleByte, readIntoArray) do not
# lower the count, and a class whose write never signals. "controls-noclass" runs them without the
# last, "class" runs only the last (not the class itself): its JPF is a whole search, about as long
# as the scenario's own, so a long scenario can run it beside the rest.
#
# Usage: src/test/jpf/trace/check-graph.sh <name> <bytes> <chunk> <read length> <read() readers>
#          <record readers> <waitForAtLeast callers> <after|any> [controls|controls-noclass|class]
# Environment: JPF_CORE (jpf-core, built), JAVA_JPF (a JDK 11 java for JPF), JAVA_TLC (java 11+
#   for TLC), TLA2TOOLS (the jar), TRACED (the instrumented class files), TRACED_MUTANT (the same
#   with TracedClassDump's no-decrement, for the controls), TRACED_NOSIGNAL (the same with
#   no-write-signal: a write never wakes a waiting reader, for the controls), LIB (the annotation jars:
#   checker-qual.jar, jspecify.jar, error-prone-annotations.jar), WORK (a scratch directory),
#   JPF_HEAP (default 6g), TLC_WORKERS (default auto), TLC_HEAP (optional: TLC's -Xmx; the JVM's
#   default is a quarter of the memory, and a product of millions of states grows past it), GRAPHMIN_LOCK (optional: a lock file, so
#   that the graphmin.py of scenarios run at once take turns; each holds its whole graph in
#   memory, about 0.7 GB per GB of graph), REUSE_GRAPH (1: take the graph and JPF log of an earlier run
#   in the same WORK, of the same arguments and instrumented classes, instead of running JPF
#   again, checked as a new one is: to finish a scenario
#   whose later steps were cut off, without repeating a day of JPF), GRAPHCHECK_HEAP (optional:
#   GraphCheck's -Xmx), GRAPHCHECK_REFERENCE (1: run graphcheck.py too and fail unless both print
#   the same; for small scenarios, it needs about 700 bytes per product state), GRAPHMIN_CACHE (1:
#   keep graphmin.py's module per graph file and take it again for the same graph, arguments and
#   graphmin.py, in $WORK/graphmin-cache), PRODUCT_SPURIOUS (the product's budget of spurious
#   wake-ups, default 0).
set -euo pipefail
name="$1" bytes="$2" chunk="$3" readlen="$4" nbyte="$5" nrecord="$6" nwait="$7" close="$8"
controls="${9:-}"
case "$controls" in
  "" | controls | controls-noclass | class) ;;
  *) echo "unknown mode $controls (controls, controls-noclass or class)" >&2; exit 2 ;;
esac
here="$(cd "$(dirname "$0")" && pwd)"
tla="$(cd "$here/../../tla" && pwd)"
py="$(command -v python3 || command -v python)"
javac_jpf="$(dirname "$JAVA_JPF")/javac"
mkdir -p "$WORK"
failed=0

# the reader names of the harness: r1.. as read() readers, record readers, wait callers
readers="" byte_readers="" wait_callers=""
n=$((nbyte + nrecord + nwait))
for ((i = 1; i <= n; i++)); do
  readers="${readers:+$readers,}r$i"
  if [ "$i" -le "$nbyte" ]; then byte_readers="${byte_readers:+$byte_readers,}r$i"; fi
  if [ "$i" -gt $((nbyte + nrecord)) ]; then wait_callers="${wait_callers:+$wait_callers,}r$i"; fi
done

jpf_graph() {  # jpf_graph <label> <traced classes> [mutant]: writes $WORK/<label>.graph
  local out="$WORK/$1-classes"
  rm -rf "$out" && mkdir -p "$out"
  "$javac_jpf" --release 8 -nowarn -cp "$2:$LIB/*:$JPF_CORE/build/jpf-classes.jar:$JPF_CORE/build/jpf.jar" -d "$out" \
    "$here/net/ladenthin/streambuffer/trace/TraceRecorder.java" \
    "$here/net/ladenthin/streambuffer/jpf/JpfTraceHarness.java" \
    "$here/net/ladenthin/streambuffer/jpf/GraphExport.java"
  cat > "$WORK/$1.jpf" <<EOF
target = net.ladenthin.streambuffer.jpf.JpfTraceHarness
target.args = $bytes,$chunk,$readlen,$nbyte,$nrecord,$nwait,false,$close
classpath = $out;$2;$LIB/checker-qual.jar;$LIB/jspecify.jar;$LIB/error-prone-annotations.jar;$JPF_CORE/build/jpf-classes.jar
native_classpath+=;$out
listener = net.ladenthin.streambuffer.jpf.GraphExport
graph.out = $WORK/$1.graph
vm.enable_assertions = true
# a yield is the scheduling point of every logged access (the JPF tracer); set, not left to the
# default: the key AllRunnablesSyncPolicy reads (jpf.properties' cg.threads.break_yield is read by
# nothing)
cg.break_yield = true
EOF
  local s
  s=$(date +%s)
  stamp "$2" > "$WORK/$1.stamp"
  "$JAVA_JPF" "-Xmx${JPF_HEAP:-6g}" -jar "$JPF_CORE/build/RunJPF.jar" "$WORK/$1.jpf" > "$WORK/$1.jpf.log" 2>&1 || true
  echo "  JPF $1: $(grep -oE 'new=[0-9]+' "$WORK/$1.jpf.log" | head -1) states, $(grep -cE '^error #' "$WORK/$1.jpf.log" || true) errors, $(( $(date +%s) - s )) s"
  graph_ok "$@"
}

stamp() {  # stamp <traced classes>: the scenario's arguments and a digest of the classes
  echo "args $bytes,$chunk,$readlen,$nbyte,$nrecord,$nwait,false,$close"
  echo "classes $(cd "$1" && find . -type f -name '*.class' | LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c1-16)"
}

graph_ok() {  # graph_ok <label> <traced classes> [mutant]: $WORK/<label>.graph is a whole search
  # the graph is the whole search only if JPF finished it: no error (it stops at the first one),
  # no search constraint (JPF stops early when the heap runs low, search.min_free, and still
  # writes the trailer), and the listener's trailer written (graphmin.py checks its edge count);
  # the class mutant is expected to stop at its error
  if ! tail -c 4096 "$WORK/$1.graph" 2>/dev/null | grep -q '^# edges '; then
    echo "FAIL  JPF $1: the graph is incomplete (no trailer)"
    return 1
  fi
  if [ -z "${3:-}" ] && ! grep -q 'no errors detected' "$WORK/$1.jpf.log"; then
    echo "FAIL  JPF $1: JPF reported an error or did not finish; the graph is no complete search"
    grep -A3 '^error #' "$WORK/$1.jpf.log" | head -8 | sed 's/^/      /'
    return 1
  fi
  if ! grep -qE 'constraints=0$' "$WORK/$1.jpf.log"; then
    echo "FAIL  JPF $1: a search constraint cut the search short (heap or depth); the graph is no complete search"
    grep -iE 'constraint' "$WORK/$1.jpf.log" | head -4 | sed 's/^/      /'
    return 1
  fi
}

product() {  # product <label> <graph> <model dir> [sed for the cfg]: TLC's dump and the check
  local d="$WORK/$1"
  rm -rf "$d" && mkdir -p "$d"
  cp "$3/StreamBuffer.tla" "$3/TraceStreamBuffer.tla" "$3/TraceGraph.tla" "$d/"
  # GRAPHMIN_CACHE=1: the module of a graph file is kept and taken again while the graph (its
  # sha256: S3N's 70 GB in minutes), the arguments and graphmin.py are the same (S3N's graphmin.py
  # took 4 h 46 min; the control without the writer's signal has the same graph). Not for a fifo
  # (the byte control).
  local key="" cache=""
  if [ "${GRAPHMIN_CACHE:-}" = 1 ] && [ -f "$2" ]; then
    key="$(sha256sum "$2" | cut -c1-32) $name $readers/$byte_readers/$wait_callers $bytes $chunk $readlen $(sha256sum "$here/graphmin.py" | cut -c1-16)"
    cache="$WORK/graphmin-cache/$(basename "$2")"
  fi
  if [ -n "$cache" ] && [ -f "$cache/key" ] && [ "$(cat "$cache/key")" = "$key" ]; then
    cp "$cache/Graph_$name.tla" "$cache/Graph_$name.cfg" "$cache/graphmin.log" "$d/" || return 2
    echo "  graphmin: the module of an earlier run of the same graph ($cache)"
  else
    local lock=()
    [ -z "${GRAPHMIN_LOCK:-}" ] || lock=(flock "$GRAPHMIN_LOCK")
    "${lock[@]}" "$py" -I "$here/graphmin.py" "$2" "Graph_$name" "$d" "$readers" "$byte_readers" "$wait_callers" \
      "$bytes" "$chunk" "$readlen" > "$d/graphmin.log" 2>&1 || { sed 's/^/  /' "$d/graphmin.log"; return 2; }
    if [ -n "$cache" ]; then
      rm -rf "$cache" && mkdir -p "$cache" \
        && cp "$d/Graph_$name.tla" "$d/Graph_$name.cfg" "$d/graphmin.log" "$cache/" && echo "$key" > "$cache/key"
    fi
  fi
  sed 's/^/  /' "$d/graphmin.log"
  # the product without spurious wake-ups (PRODUCT_SPURIOUS, default 0): JPF's Condition.await()
  # returns only after a signal, and a word accepted without one is accepted with any budget (the
  # runs are a subset); about a quarter of the states (S1A 24,217 instead of 94,555)
  sed -i "s/^    Spurious = [0-9]*/    Spurious = ${PRODUCT_SPURIOUS:-0}/" "$d/Graph_$name.cfg" || return 2
  grep -q "^    Spurious = ${PRODUCT_SPURIOUS:-0}$" "$d/Graph_$name.cfg" || { echo "  no Spurious in the cfg"; return 2; }
  if [ -n "${4:-}" ]; then sed -i "$4" "$d/Graph_$name.cfg" || return 2; fi
  local s dump="$d/product.dot" zpid=""
  s=$(date +%s)
  # with zstd, TLC writes its dump into a pipe that zstd compresses (about 6:1; the plain dump of
  # S3A was 29 GB): TLC opens product.dot as a file, and the fifo there is zstd's input
  if command -v zstd > /dev/null && mkfifo "$d/product.dot"; then
    dump="$d/product.dot.zst"
    zstd -q -T2 -f -o "$dump" < "$d/product.dot" &
    zpid=$!
  fi
  # a temporary directory of its own: TLC writes its standard modules (TLC.tla, ...) into
  # java.io.tmpdir, and two products started at once in the shared /tmp read each other's
  # half-written copy (a run of 12 scenarios: "Could not parse module TLC", no result)
  rm -rf "$d/tmp" && mkdir -p "$d/tmp" || return 2
  (cd "$d" && "$JAVA_TLC" -XX:+UseParallelGC ${TLC_HEAP:+"-Xmx$TLC_HEAP"} -Djava.io.tmpdir="$d/tmp" \
     -cp "$TLA2TOOLS" tlc2.TLC -noGenerateSpecTE -workers "${TLC_WORKERS:-auto}" \
     -dump dot,actionlabels product.dot -config "Graph_$name.cfg" "Graph_$name.tla" > tlc.log 2>&1) || true
  rm -rf "$d/tmp"
  local ze=0
  if [ -n "$zpid" ]; then
    # a TLC that stopped before it opened the dump leaves zstd waiting for a writer
    if kill -0 "$zpid" 2> /dev/null; then timeout 10 sh -c ': > "$1"' _ "$d/product.dot" || true; fi
    wait "$zpid" || ze=$?
    rm -f "$d/product.dot"
  fi
  echo "  TLC $1: $(grep -oE '[0-9]+ distinct states found' "$d/tlc.log" | tail -1), $(( $(date +%s) - s )) s"
  if ! grep -q 'Model checking completed. No error has been found.' "$d/tlc.log" || [ ! -s "$dump" ] || [ "$ze" != 0 ]; then
    echo "  TLC $1 did not complete; no result"
    grep -E 'Error' "$d/tlc.log" | head -3 | sed 's/^/    /'
    [ "$ze" = 0 ] || echo "    zstd exit $ze"
    return 2
  fi
  local e=0
  "$JAVA_TLC" ${GRAPHCHECK_HEAP:+"-Xmx$GRAPHCHECK_HEAP"} "$here/GraphCheck.java" "$dump" "$d/Graph_$name.tla" \
    > "$d/check.log" 2>&1 || e=$?
  grep -E '^OK|^REJECTED|^FAIL' "$d/check.log" | head -1 | sed 's/^/  /'
  if [ "${GRAPHCHECK_REFERENCE:-}" = 1 ]; then
    # the reference: graphcheck.py must print the same (timings aside) and exit the same
    local re=0
    "$py" -I "$here/graphcheck.py" "$dump" "$d/Graph_$name.tla" > "$d/check-reference.log" 2>&1 || re=$?
    if [ "$re" != "$e" ] || ! diff <(sed -E 's/ \([0-9.]+s\)//' "$d/check-reference.log") \
        <(sed -E 's/ \([0-9.]+s\)//' "$d/check.log") > "$d/check-diff.log"; then
      echo "  FAIL  GraphCheck.java (exit $e) and graphcheck.py (exit $re) differ:"
      head -10 "$d/check-diff.log" | sed 's/^/    /'
      rm -f "$dump"
      return 2
    fi
    echo "  GraphCheck.java and graphcheck.py agree (exit $e)"
  fi
  rm -f "$dump"
  return "$e"
}

product_fed() {  # product_fed <writer pid> <label> <graph fifo> <model dir>: the product of a
  # graph a writer feeds through a fifo; no result unless the writer wrote it whole
  local w="$1" e=0
  shift
  product "$@" || e=$?
  # a product that stopped before it opened the fifo leaves the writer waiting in its open
  if [ "$e" != 0 ] && [ "$e" != 3 ]; then kill "$w" 2> /dev/null || true; fi
  if ! wait "$w"; then
    echo "  the graph through the fifo was not written whole; no result"
    return 2
  fi
  return "$e"
}

expect() {  # expect <label> <0 accepted | 1 rejected> <command...>
  local label="$1" want="$2"
  shift 2
  local e=0
  "$@" || e=$?
  if [ "$want" = 0 ] && [ "$e" = 0 ]; then echo "OK    $label: every word accepted"
  elif [ "$want" = 1 ] && [ "$e" = 3 ]; then echo "OK    $label: rejected, as it must be"
  else echo "FAIL  $label (exit $e: 0 accepted, 3 rejected, else no result)"; failed=1
  fi
}

class_control() {
  # a class whose write never signals: the closer's signal wakes its readers later, so JPF finds
  # no deadlock and the graph is a whole search; the product must reject it, since the model's
  # writer signals only at the code's lines of it (SignalAt in TraceStreamBuffer.tla)
  jpf_graph "$name-nosignal-class" "$TRACED_NOSIGNAL" || failed=1
  expect "control: the class's write never signals" 1 \
    product "$name-nosignal-class" "$WORK/$name-nosignal-class.graph" "$tla"
}
if [ "$controls" = class ]; then
  class_control
  exit "$failed"
fi

if [ "${REUSE_GRAPH:-}" = 1 ]; then
  echo "  JPF $name: the graph of an earlier run, $(grep -oE 'new=[0-9]+' "$WORK/$name.jpf.log" | head -1) states"
  # the same scenario and the same instrumented classes; a run before the stamp has the arguments
  # in its .jpf, or (a graph copied from another machine without it) in JPF's log, and its classes
  # are not checked
  sut="JpfTraceHarness.main(\"$bytes\",\"$chunk\",\"$readlen\",\"$nbyte\",\"$nrecord\",\"$nwait\",\"false\",\"$close\")"
  if [ -f "$WORK/$name.stamp" ]; then
    if [ "$(cat "$WORK/$name.stamp")" != "$(stamp "$TRACED")" ]; then
      echo "FAIL  JPF $name: the earlier graph is of other arguments or classes ($WORK/$name.stamp)"
      exit 1
    fi
  elif grep -qxF "target.args = $bytes,$chunk,$readlen,$nbyte,$nrecord,$nwait,false,$close" "$WORK/$name.jpf" 2> /dev/null \
    || { [ ! -f "$WORK/$name.jpf" ] && grep -qF "$sut" "$WORK/$name.jpf.log"; }; then
    echo "  JPF $name: an earlier run without a stamp: the arguments match, the classes are not checked"
  else
    echo "FAIL  JPF $name: the earlier graph is of other arguments ($WORK/$name.jpf, or JPF's log without one)"
    exit 1
  fi
  graph_ok "$name" "$TRACED" || exit 1
else
  jpf_graph "$name" "$TRACED" || exit 1
fi
expect "$name" 0 product "$name" "$WORK/$name.graph" "$tla"
if [ "$controls" = controls ] || [ "$controls" = controls-noclass ]; then
  mutant="$WORK/$name-model-nosignal"
  rm -rf "$mutant" && mkdir -p "$mutant" && cp "$tla/StreamBuffer.tla" "$tla/TraceStreamBuffer.tla" "$tla/TraceGraph.tla" "$mutant/"
  sed -i 's/IF waiters # 0 THEN "siglock" ELSE WriterDone/WriterDone/' "$mutant/StreamBuffer.tla"
  if grep -q 'ELSE WriterDone' "$mutant/StreamBuffer.tla"; then echo "FAIL  the writer's signal not found"; failed=1; fi
  # no spurious wake-ups here: they could explain the wake-ups the missing signal leaves out
  expect "control: the model's writer never signals" 1 \
    product "$name-nosignal" "$WORK/$name.graph" "$mutant" 's/    Spurious = [0-9]*/    Spurious = 0/'
  # the corrupted graph goes through a fifo into graphmin.py, which reads it once from the start:
  # a copy on disk would be as large as the graph (S3N: ~75 GB). Without mkfifo, a file.
  corrupt="$WORK/$name-byte.graph"
  rm -f "$corrupt"
  cat > "$WORK/$name-corrupt.py" <<'EOF'
import re, sys
# the first byte a read returned; in a scenario without reads, the count a waitForAtLeast returned.
# Line by line (a graph of two readers is 9 GB): first the line to change, then the copy. The
# output is opened first, so a reader of the fifo never waits for a writer that failed before it.
out = open(sys.argv[2], "w", encoding="utf-8", newline="\n")
ret, wfa = re.compile(r"\tret\t\d+\t\d+\t(\d+)"), re.compile(r"\twfa\t\d+\t(-?\d+)\t")
target = None
first_wfa = None
with open(sys.argv[1], encoding="utf-8") as f:
    for k, line in enumerate(f):
        if ret.search(line):
            target = (k, ret)
            break
        if first_wfa is None and wfa.search(line):
            first_wfa = k
if target is None:
    target = (first_wfa, wfa)
with open(sys.argv[1], encoding="utf-8") as f, out:
    for k, line in enumerate(f):
        if k == target[0]:
            m = target[1].search(line)
            line = line[:m.start(1)] + str(int(m.group(1)) + 1) + line[m.end(1):]
        out.write(line)
EOF
  if mkfifo "$corrupt" 2> /dev/null; then
    "$py" -I "$WORK/$name-corrupt.py" "$WORK/$name.graph" "$corrupt" &
    expect "control: a returned byte (or count) + 1 in the graph" 1 product_fed "$!" "$name-byte" "$corrupt" "$tla"
    rm -f "$corrupt"
  else
    "$py" -I "$WORK/$name-corrupt.py" "$WORK/$name.graph" "$corrupt" || { echo "FAIL  the corrupted graph"; failed=1; }
    expect "control: a returned byte (or count) + 1 in the graph" 1 product "$name-byte" "$corrupt" "$tla"
  fi
  if [ $((nbyte + nrecord)) -gt 0 ]; then
    jpf_graph "$name-mutant" "$TRACED_MUTANT" mutant || failed=1
    expect "control: the reads do not lower the count" 1 product "$name-mutant" "$WORK/$name-mutant.graph" "$tla"
  else
    # the mutation is on the read paths, which a scenario of waitForAtLeast callers only never runs
    echo "SKIP  control: the reads do not lower the count (no reader in this scenario)"
  fi
  if [ "$controls" = controls ]; then class_control; fi
fi
exit "$failed"
