# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build Commands

```bash
mvn compile          # Compile
mvn test             # Run all tests with coverage
mvn package          # Build JAR
mvn install -Dgpg.skip=true  # Install to local repo without GPG signing
```

`mvn verify` also runs the **API compatibility gate** (japicmp, `japicmp.baseline.version` in `pom.xml` =
the last release on Maven Central): it fails when the version step is too small for the change under
semantic versioning (a removed or changed public member needs a new major version). The report is in
`target/japicmp/`. Raise the baseline after every release (`docs/RELEASE.md`).

**Run a single test:**
```bash
mvn test -Dtest=StreamBufferTest#testSimpleRoundTrip
```

**Run mutation tests** (the `test-compile` prefix is required — see the
[PIT policy](../workspace/policies/pit-mutation-testing.md)):
```bash
mvn test-compile org.pitest:pitest-maven:mutationCoverage
```

**Run JMH benchmarks:**

JMH benchmarks live in `src/test/java/net/ladenthin/streambuffer/benchmark/` (e.g. `StreamBufferThroughputBenchmark`). They are not executed by `mvn test`; invoke them directly via the `exec-maven-plugin` whose default `mainClass` is `org.openjdk.jmh.Main`:

```bash
# All benchmarks
mvn test-compile exec:java

# Filter by regex (class or method name)
mvn test-compile exec:java -Dexec.args="StreamBufferThroughput"

# Allocation profile (built-in, no extra setup)
mvn test-compile exec:java -Dexec.args="StreamBufferThroughput -prof gc"

# CPU profile via async-profiler (set ASYNC_PROFILER_LIB to libasyncProfiler.so)
mvn test-compile exec:java \
  -Dexec.args="StreamBufferThroughput -prof async:libPath=$ASYNC_PROFILER_LIB;output=flamegraph"
```

`-prof gc` reports `gc.alloc.rate.norm` (bytes allocated per op) — useful for spotting hidden allocations on the read/write hot paths. `-prof async` produces flamegraphs and requires async-profiler installed locally; CI does not run it.

`mvn test` also runs `StreamBufferVirtualThreadsTest` (64 virtual readers, 4 virtual writers; a JFR
`jdk.VirtualThreadPinned` check that requires no pinning inside `StreamBuffer` on JDK 24+ and only
reports on 21-23, see the `virtual-threads-jdk21` job) and the Lincheck tests (`StreamBufferLincheckTest`,
`StreamBufferTrimLincheckTest` with `maxBufferElements` 2; reads in one `nonParallelGroup`).
The contended JMH benchmark `StreamBufferContendedBenchmark` (platform vs virtual threads, 1/4 writers
and readers, trim threshold `maxBufferElements` 100/0/1000) is a report. Measured on dedicated cores
(TODO.md, A8 and A14): before A14 the trim took most of the time; since A14 the threads queue at
`bufferLock`, and a `ReentrantLock` A/B was mixed (A8 parked). It starts new threads for every
transfer of a few ms, so thread creation is part of the score.

`mvn test` also runs:
- **jqwik properties** (`StreamBufferProperties`) — a JUnit Platform engine; Surefire runs the class
  only because `pom.xml` adds `**/*Properties.java` to its include patterns (until 2026-10-19 it ran
  in no build, since the name matches none of Surefire's defaults). Under `-Pjml-rac` they run with
  100 tries instead of 1000 (`jqwik.tries.default`).
- **Lincheck** linearizability test (`StreamBufferLincheckTest`) over the non-blocking subset (`write`, `available`, `close`, `isClosed`).

**Opt-in jcstress concurrency stress tests:**
```bash
mvn -Pjcstress test
```
jcstress tests under `net.ladenthin.streambuffer.jcstress` live behind the `jcstress` profile. The profile binds `exec-maven-plugin` to the `test` phase to run the jcstress harness in a forked JVM (`-m default`). Off by default because the harness needs annotation-processor-generated test resources that are skipped by `-DskipTests` / `-Dmaven.test.skip=true` (would otherwise NPE) and because the run is slow. The mode is `jcstress.mode`: `quick` by default (every pull request's Test job), `default` in the scheduled `jcstress-default` job and the dispatch-only `arm64-jcstress-benchmark` job of `formal-verification.yml` (`-Djcstress.mode=default` locally).

**Opt-in vmlens interleaving analysis:**
```bash
mvn -Pvmlens test
```
The `vmlens` profile pulls in `com.vmlens:api` and runs the `vmlens-maven-plugin` during the `test` phase. Tests using `com.vmlens.api.AllInterleavings` are then driven through every possible thread interleaving. The profile is off by default — vmlens overhead is too high for every build. The plugin **fails the build on any data race** (`There are N data races`), which makes the `vmlens` job the race gate of the data-race-freedom argument (README). The profile sets `jacoco.skip`: JaCoCo's unsynchronized coverage arrays made two threads in the same method look like a race. Restrict a local run with `-Dtest=...`.

## Formal Verification

`VERIFICATION-ASSUMPTIONS.md` (A16) has one row per result (`V1`...): property, tool, scope,
assumptions, CI job; the READMEs name a claim's row as `[V<n>]`, and `VerificationAssumptionsTest`
fails on a reference to no row or a row named nowhere. A new result gets a row and a reference.
Every formal job ends with `src/test/verification/manifest.sh` (commit, tools, counts) uploaded as
`manifest-<job>`; a new formal job gets one too.

Two layers, run in a **separate** CI pipeline (`.github/workflows/formal-verification.yml` —
deliberately not part of the synchronous Publish pipeline and never a required check):

1. **OpenJML ESC** (deductive proof): the 17 static sequential-core methods (2 validators +
   15 pure helpers) are proven against full functional contracts, **twice**: with Z3 and again with
   cvc5 (both bundled with OpenJML), so no proof rests on one solver. Yices2, also bundled, fails
   every obligation with `ERROR` and is not used. Local: `--prover=cvc5`.
2. **OpenJML RAC**: the existing JUnit suite runs against RAC-instrumented classes
   (violations throw), checking the static contracts plus the instance/stream-adapter contracts.
3. **JPF interleavings** (`src/test/jpf/`, scheduled/dispatch CI job `jpf-interleavings`): Java
   PathFinder exhaustively model-checks the concurrent read/write/close protocol with seven harnesses:
   `StreamBuffer.jpf` (a writer that closes after its writes, a reader), `WriteClose.jpf` (writer,
   closer and reader in three threads -- the order of write and close, which the first cannot see;
   red before bug-hunt fix F149), `TwoReaders.jpf` (a writer that closes, two readers on one
   stream; red before bug-hunt fix F278) and `RecordReaders.jpf` (two readers of 2-byte records written
   fragmented across the record boundary; red before `read(b, off, len)` took its bytes in one step),
   `WaitAndRead.jpf` (a `waitForAtLeast(2)` caller next to a reader; red before F278),
   `WaitSnapshot.jpf` (the same next to a 2-byte write: fewer than 2 only once the buffer is
   closed; red before `waitForAtLeast` returned the count it checked) and
   `TrimReentrancy.jpf` (a trim start signal writing from inside the trim, a reader).
   Requires JDK 11; builds jpf-core from a pinned commit with a
   one-file `AtomicLong` model patch; the harnesses are compiled at `--release 8` and run under JPF. Local recipe (Docker+JDK 11) in
   `src/test/jpf/README.md`. Never touches the shipped jar. The gate requires `constraints=0` (JPF
   prints "no errors detected" after a search cut short by the heap too) and at least each
   harness's states of 2026-11-25 (`min_states` in the workflow; a change that lowers one updates it).

4. **TLA+ model** (`src/test/tla/`, scheduled/dispatch CI job `tla-model`): `StreamBuffer.tla` models
   the wait/wake-up/close protocol, the writes (one FIFO entry each) and the reads; TLC checks safety
   and liveness (weak fairness per thread, no lock fairness). `check.sh` compares 55 models with
   their expected outcomes, the distinct states of every clean one included (a spec change that
   changes a count updates it there, with the reason), runs four mutants (one in two models; the
   others show `Fifo`, `ReaderOrder` and `AllReadersFinish` can fail) and fails on a `.cfg` no
   script runs: the current code checks
   clean (`read()` with 1, 2, 3 readers, `read(b, 0, 2)` records, records across entries, a `read()`
   reader next to a record reader, `waitForAtLeast` next to a reader, also next to a 2-byte write),
   the older code fails with its counterexamples (F278: an empty take, a deadlock after the close or
   next to a waiter; #212: a torn record; F279: a count from the middle of a read; before
   `CheckedReturn`: `waitForAtLeast(2)` returning 1 on an open buffer). Constants `Protocol`,
   `ReCheck`, `AtomicRead`, `CountOnce`, `CheckedReturn` select the code version; `ChunkLen`,
   `ByteReaders`, `WaitCallers`, `NW` writers and `NC` closers (sharing the bytes in commit order)
   the scenario; `Spurious` is the budget of spurious wake-ups of
   `Condition.await()` (`SpuriousWake(r)`, not under fairness; 0 in the existing configurations,
   2 in the `*Spurious*` models, 3 in the traces; also in `StreamBufferWait.tla` and its proofs). Every other
   step keeps the ghost `spurious` (`StreamBuffer.tla`: in `WriterStep`/`CloserStep`/`ReaderStep`;
   `StreamBufferWait.tla`: in each writer, closer and thread action), so a new action needs
   `UNCHANGED spurious` too. A13: counter abstractions of `read()`
   (`StreamBufferCounters.tla`), of fixed-size records (`StreamBufferRecords.tla`, several writers
   and closers) and of the calls of the reading side (`StreamBufferWait.tla`: every thread any
   number of calls, each a read of its own size or a wait of its own request, several writers and
   closers) have inductive invariants -- `inductive.sh` checks them with Apalache v0.63.0 (fixed
   threads, any bytes, sizes, requests and calls) and checks with TLC that the model refines them
   (`RefineCounters.tla`, `RefineRecords.tla`, `RefineWait.tla`; `RefineWaitNoReCheck2` must fail);
   `proof.sh` proves them with TLAPS
   for any number of threads (the `*Proof.tla`; it requires each module's exact obligation count,
   so a proof change that adds or removes obligations updates its count there), and the liveness of `StreamBufferWait.tla`
   (`StreamBufferWaitLive.tla`: with a closer, weak fairness of `Next` ends with all done;
   `StreamBufferWaitLiveProof.tla` with `StreamBufferCountLemmas.tla` and
   `StreamBufferWaitEnabled.tla`), and that `StreamBuffer.tla` refines `StreamBufferWait.tla` for
   any number of readers, writers and closers (`RefineWaitProof.tla`); the scheduled/dispatch CI job `tlaps-proofs` builds tlapm from a
   pinned commit. Liveness with threads that call forever: `StreamBufferWaitForever.tla` (a ghost
   `Refill` of the call budget) and `StreamBufferForever.tla` (the detailed model, `Restart` when
   done), checked by TLC in `check.sh` (`WaitForever*`, `Forever*`); `StreamBufferWaitForeverLiveProof.tla`
   proves every call returns for any number of threads under the fairness by role of
   `StreamBufferWaitForeverLive.tla`, with a measure per thread (its parts and weights there; a new
   step of `StreamBufferWait.tla` needs its stage and rank in `FV` and `FRank`, and a case in the
   action lemmas). Its role actions live in `StreamBufferWaitForeverRoles.tla` and their ENABLED
   proofs in `StreamBufferWaitForeverEnabled.tla`, apart from the temporal definitions, which crash
   tlapm when it expands ENABLED; an ENABLED term with a lemma parameter goes behind an operator
   (`EnR`), since tlapm does not instantiate a lemma inside ENABLED. The external signals
   (`addSignal`, the trim signals; F280): `releaseMaxOnePermit` checks for no permit and claims the
   semaphore in `releasingSignals` under `signalLock`, releases outside it; a signaler that finds the
   claim notes its signal in `signaledWhileReleasing`, and the claimant releases again if the note is
   there and the permit is gone, else drops the claim (also when `release()` throws). A plain skip
   lost a signal (the observer took the permit in between). `signalLock` is never held during a `release()` or while waiting for `bufferLock`
   (order `bufferLock` -> `signalLock` only). `releasingSignals` is an `ArrayDeque` searched by
   identity, not an `IdentityHashMap`-backed set: OpenJML RAC instruments `IdentityHashMap` into an
   access to its private fields, which the module system refuses (every RAC test failed with
   `IllegalAccessError`); before using another JDK collection in `StreamBuffer`, run the RAC job. `StreamBufferSignal.tla` (TLC: the old release
   reaches two permits, the plain skip loses a signal) and `StreamBufferSignalProof.tla` (TLAPS: at
   most one permit and no lost signal, any number of signalers) model it; change them with that
   code. Apalache is pinned by SHA-256; `tla2tools.jar` is built from a pinned
   tlaplus commit (`src/test/tla/build-tools.sh`; version and commit in the workflow, twice): upstream
   replaces its 1.8.0 jar with every commit, and 1.7.4 can miss a liveness violation (tlaplus issue
   1523). A bump runs `check.sh`, `trace.sh` with its controls, the `Refine*` models and `check-graph.sh`
   S1A. TLC runs with `-noGenerateSpecTE`, else every expected violation leaves a trace spec behind. When the wait/signal
   code changes, change the model with it, and the abstractions, the mappings in the `Refine*.tla`
   modules and the proofs too (a new step of `StreamBufferWait.tla` also needs its rank in
   `StreamBufferWaitLive.tla` and a witness action in `StreamBufferWaitEnabled.tla`; a new step of
   `StreamBuffer.tla` a lemma in one of the parts of `RefineWaitProof.tla`: `RefineWaitWriters.tla`,
   `RefineWaitReadersA.tla`, `RefineWaitReadersB.tla`; split because tlapm needs over 8 GB for them in one). `StreamBuffer.tla` must stay free of
   RECURSIVE operators (tlapm cannot parse them; `Flat` is a recursive function).
   An existential in an abstraction may range only over `a..b` that is never empty
   (`1..Bytes`, `0..left[r]`, `0..calls`, filter inside): Apalache 0.63.0 asserts the bounds of
   `\E c \in a..b` globally, so an empty range silently cuts executions (README, "An Apalache
   pitfall"); `inductive.sh` fails otherwise, and on a constant init without a writer or a closer.
   **Trace validation** (A6, `tla-model` job): `net.ladenthin.streambuffer.trace` (test code) loads
   `StreamBuffer` through `TracingClassLoader`, which rewrites with ASM every access to
   `availableBytes`, `streamClosed`, `waitingReaders`, `bufferLock`, `waitLock` and
   `modified.await()`/`signalAll()` (not the timed `awaitNanos`, which no scenario calls) into
   calls of `TraceRecorder`, with assertions enabled; `TraceGenerator` runs the scenarios and writes each trace as a
   TLA+ module, `trace.sh` checks them against `TraceStreamBuffer.tla` (every trace must be
   accepted) and `trace-controls.sh` checks that wrong models and corrupted traces are rejected.
   Several writers choose their bytes before writing, the model numbers them in commit order, so
   `TraceScenario.renumber` renumbers a trace by the commits (`COMMIT`, a write's
   `writeFromArray.putAvail#0`): if `writeFromArray` changes, `COMMIT` changes with it.
   The lines name a method and its n-th access of a kind (`waitForAtLeast.getAvail#0`), so when
   one of those methods changes, `TraceStreamBuffer.tla` (`WaitPc`) and the expected list of
   `TraceRecorderTest` change with it; a new access to shared state needs its rewrite in
   `TracingClassLoader`.
   **Every interleaving** (A18, `src/test/jpf/trace/`, the `jpf-interleavings` job): JPF runs the
   instrumented class (`TracedClassDump`) under a JPF-only `TraceRecorder` (an atomic block per
   access behind one `Thread.yield()`; keep its API in step with the JVM's tracer), `GraphExport`
   writes the state graph, `graphmin.py` the minimal automaton as a module of `TraceGraph.tla`, and
   `GraphCheck.java` runs a subset construction over TLC's dump of the product (zstd-compressed
   through a pipe when zstd is there; `graphcheck.py` is its reference, `graphcheck-test.sh` tests
   both, and with `GRAPHCHECK_REFERENCE=1` both run on every product and must agree);
   `check-graph.sh` does it per scenario with its controls. A change of `TraceStreamBuffer.tla`'s `StepFor` or `Obs`
   changes this check too (it uses them as they are). `StepFor` lets a writer or closer take its
   signal steps only at the code's lines of them (`SignalAt`: the read of `waitingReaders` at its
   `waitersGet`, the signal at its `signalAll`); without that, a class whose write never signals
   was accepted. The class controls are `TraceMutants` (`no-decrement`, `no-write-signal`), used by
   `TracedClassDump` (A18), `TracingClassLoader(mutant)` and `TraceGenerator`'s fourth argument (A6,
   `trace-controls.sh`); a change of `writeFromArray`'s call of `signalModification()` or of the
   reads' decrement changes them with it. The products run without spurious
   wake-ups (`PRODUCT_SPURIOUS`, default 0): JPF's `await()` returns only after a signal, and with
   a budget a missing signal could pass as one. The finally block of `awaitAtLeast` is a step of
   its own (`ReaderWaitExit`, the pcs `WaitExits`; in `StreamBufferCounters.tla` too), and
   `TraceStreamBuffer.tla` checks `waitingReaders` exactly; `RefineWait.tla`, `RefineRecords.tla`
   and `RefineWaitProof.tla` map a thread in it to where it goes next (`MapPc`, `MapWl`). A table that comes from the cfg
   (`GEdge <- TEdge`, `TraceLog <- TTrace`) is read only through a definition of its own (`Edges`,
   `Out`, `Log`): TLC evaluates a substituted constant anew at every use (tlaplus issue 648),
   which made the products ~36 times slower; `check.sh` counts the evaluations (`ConstCache*`).
   **Long runs on a rented machine** (`src/test/remote/`, README there): `pack.sh` builds the
   payload locally, `setup.sh` installs the tools at the workflow's pins, `run-a18.sh` and
   `run-formal.sh` run without a time limit, `detach.sh` starts them past the ssh session,
   `status.sh` is the 30-minute check. Nothing about the provider, machine or key goes into the
   repository.

The `@GuardedBy("bufferLock")` lock discipline is gated separately by Error Prone in the default
build. The Checker Framework Lock Checker was evaluated as a further layer and deferred — see
TODO.md "Formal verification".

**Local commands** (OpenJML 21.0.30, pinned in the workflow; native Windows builds exist since 21.0.27;
`<openjml>` = unzipped release dir, `<cp>` = output of
`mvn dependency:build-classpath -Dmdep.outputFile=... -DincludeScope=compile`):

```bash
# ESC — the --method list is the verified scope; it is mirrored in ESC_METHODS in the workflow
<openjml>/openjml --esc --progress --timeout 300 --spec-math=bigint \
  --class-path "<cp>" --specs-path src/main/jml \
  --method "<ESC_METHODS from the workflow>" \
  src/main/java/net/ladenthin/streambuffer/StreamBuffer.java

# RAC — compile instrumented classes (Java math both sides), then run the suite against them.
# The suite MUST fork OpenJML's own JVM (it carries the org.jmlspecs bigint runtime class that
# the bundled JDK specs reference); the profile does this via -Dopenjml.jdk.java.
<openjml>/openjml --rac --code-math=java --spec-math=java --class-path "<cp>" \
  --specs-path src/main/jml -d target/rac-classes \
  src/main/java/net/ladenthin/streambuffer/StreamBuffer.java
mvn -P jml-rac -Dopenjml.home=<openjml> -Dopenjml.jdk.java=<openjml>/jdk/bin/java test
```

**Rules that keep this sound — read before touching `StreamBuffer.java` or the specs:**

- Specs live ONLY in `src/main/jml/net/ladenthin/streambuffer/StreamBuffer.jml`. A `.jml` file
  **replaces** all class-level JML in the `.java` (which therefore stays JML-free), and OpenJML
  errors on any signature mismatch — so every signature change in `StreamBuffer.java` must be
  mirrored there, and the verification workflow catches drift.
- The 15 pure helpers are `static` **because instance-method proof obligations are undecidable
  for Z3 in this class** (the non-static inner stream classes poison the receiver context —
  measured, not theorized). New pure helpers must be static or they cannot join the ESC scope.
- The ESC scope is guarded by an exact proof COUNT in the workflow (`ESC_EXPECTED_PROOFS`);
  adding/removing a method from the scope means updating `ESC_METHODS` + the count together.
- `validateOffsetAndLengthToWrite` and `calculateResultingChunks` are marked `code_java_math`
  in the spec file: both deliberately rely on wrap semantics (overflow-guard idiom; wrap-back
  at the ceiling-division boundary). Everything else is proven overflow-free under safe math.
- The exception-message builder `newInvalidOffsetOrLengthToWriteException` carries an ASSUMED
  (unproven) contract — string concatenation defeats the SMT encoding. Do not inline it back.
- Four class invariants live in the `.jml` (`0 <= availableBytes`, `0 <= positionAtCurrentBufferEntry`,
  `1 <= maxAllocationSize`, `0 <= maxObservedBytes`), checked by RAC. They depend on the **qualified**
  delegating calls in `SBInputStream`/`SBOutputStream` (`StreamBuffer.this.writeSingleByte(b)`): for an
  unqualified call from an inner class, OpenJML RAC (21.0.30 still) checks the callee's invariant on the inner
  object (`NoSuchMethodError` on `SBOutputStream.JML$INV$$<n>()`, OpenJML/OpenJML#1012). Do not drop
  the qualifier. A false invariant fails the suite (negative control 2026-11-11: 14/14 errors).
- RAC contracts reference only `\result`, parameters and **monotone** state: `isClosed()` (stays true),
  `getAvailableBytesExact()` after the close (can only fall), `getTotalBytesWritten()`/`getTotalBytesRead()`
  (only grow). Anything else can change between the method body and the postcondition check under
  concurrency and would fail spuriously. Exception clauses name `Exception` and test `instanceof`, since
  up to 21.0.29 a clause for a narrower type was evaluated with an unguarded cast for every exception
  (OpenJML/OpenJML#1050).
- The read/write contracts sit on the private outer methods (`readSingleByte`, `readIntoArray`, the
  four-argument `writeFromArray`), declared in the `.jml`; every stream call goes through them.
- `//@ nullable_by_default` at the class head is load-bearing for RAC: without it JML's
  non-null-by-default inserts an implicit non-null precondition on every reference parameter, so
  the null-argument tests hit `JmlAssertionError.Precondition` instead of the specified NPE.
  Non-null intent is still enforced where it matters via explicit `requires ... != null`.
- `validateOffsetAndLengthToWrite` uses a manual `if (b == null) throw new NPE(...)` rather than
  `Objects.requireNonNull`: under `nullable_by_default` the bundled `Objects.requireNonNull`
  contract leaves ESC an unprovable ExceptionList goal. Behaviour is identical.
- The stream logic lives in `private` OUTER methods (`availableClamped`, `readSingleByte`,
  `readIntoArray`, `writeSingleByte`, `writeFromArray`); the inner `SBInputStream`/
  `SBOutputStream` are pure delegating shells. Required: OpenJML RAC miscompiles outer-field
  access from inside non-static inner classes (`NoSuchFieldError` at runtime). Do not move field
  access back into the inner classes.
- RAC forks OpenJML's OWN JVM (`-Dopenjml.jdk.java`), because the bundled JDK library specs pull
  in `org.jmlspecs.lang.internal.bigint`, a class present only in OpenJML's patched JDK image.
  The setup action also patches `jdk/release` to add the `JAVA_VERSION` key surefire needs to
  fork that JVM (missing in 21.0.27/21.0.28, present again since 21.0.29; the guarded step is a no-op
  there and stays as a regression guard).
- No bundled OpenJML JDK spec is deleted at install any more (fixups v3). Up to 21.0.28 two were
  broken under RAC and deleted by `.github/actions/setup-openjml`: `ArrayDeque.jml` (undeclared
  `containsNull`, fixed via [OpenJML/OpenJML#1012](https://github.com/OpenJML/OpenJML/issues/1012))
  and `atomic/AtomicLong.jml` (RAC read the private field `value` → `IllegalAccessError`, fixed by
  [OpenJML/Specs#29](https://github.com/OpenJML/Specs/pull/29) +
  [OpenJML/OpenJML#982](https://github.com/OpenJML/OpenJML/pull/982)). Both fixes are in 21.0.29
  and later; the suite passes against the unmodified distribution (383 tests on 21.0.30).
- Under `-Pjml-rac` the stress loops and the jqwik properties run at full size since OpenJML 21.0.30
  (2:36 min locally). Up to 21.0.29 RAC printed a ~10 KB stack trace for every `System.arraycopy`/`clone`
  ([OpenJML/OpenJML#1050](https://github.com/OpenJML/OpenJML/issues/1050)), so they were scaled down;
  a RAC job that suddenly takes hours or writes GBs of log has that defect back.
- RAC classes are class-file 65 and live only under `target/rac-classes` — they never enter the
  shipped jar, so the Java 8 bytecode floor is unaffected.

## Architecture

`StreamBuffer` is a single-class Java library (`net.ladenthin.streambuffer`) that connects an `OutputStream` and `InputStream` through a dynamic FIFO queue — solving the fixed-buffer and cross-thread-deadlock limitations of Java's `PipedInputStream`/`PipedOutputStream`.

### Core Class: `StreamBuffer`

`src/main/java/net/ladenthin/streambuffer/StreamBuffer.java`

- Implements `Closeable`
- Internal FIFO: `Deque<byte[]>` (stores byte array references, not copies)
- Exposes `getInputStream()` → `SBInputStream extends InputStream`
- Exposes `getOutputStream()` → `SBOutputStream extends OutputStream`

### Thread Safety Model

- `bufferLock` object — synchronizes all deque access
- `volatile` fields — `streamClosed`, `safeWrite`, `availableBytes`, `positionAtCurrentBufferEntry`, `maxBufferElements`
- `ReentrantLock waitLock` + `Condition modified` — a reader waits on `modified` until data is written or
  the stream is closed; every write and the close `signalAll()` (bug-hunt finding F278: a semaphore with
  at most one permit woke one of several readers). A waiter never holds `bufferLock`, and every read
  checks `availableBytes` again under `bufferLock` after the wait, so several readers are safe. The
  external `addSignal` semaphores keep the max-1-permit pattern. `AtomicInteger waitingReaders` lets a
  write skip `waitLock` while no reader waits (volatile order: the writer stores `availableBytes` before
  it reads the count, a waiter increments it before it reads `availableBytes`); `waitForAtLeast` returns
  without the lock when enough bytes are buffered or the stream is closed.
- **Data-race freedom** (README "Data-Race Freedom"): every shared field is final, volatile, atomic or
  lock-guarded (the table there), and the vmlens job fails the build on any race it finds, so the
  interleaving-based results hold under the JMM (JLS §17.4.5). `drf/LockDisciplineBytecodeTest` (A17,
  `mvn test`) checks the lock discipline on the bytecode for every path: a plain field needs
  `@GuardedBy`, every access to a `@GuardedBy` field or call of a `@GuardedBy` method its lock, and the
  README table must list every field with its kind. A new field goes into that table; a new
  concurrent scenario goes into `vmlens/StreamBufferSeveralReadersInterleavingTest`.
- Several writers and several readers are supported: each write is atomic, each byte reaches exactly one
  reader in FIFO order, no fairness. `read(b, off, len)` is atomic too: it waits until `len` bytes are
  buffered (or closed) and takes them in one `bufferLock` hold, so readers of a fixed record size get
  whole records (work queue / competing consumers, README). `StreamBufferConcurrentReadersTest` holds
  all of that, including 1429-byte records with CRC32.

### Key Behaviors

- **`positionAtCurrentBufferEntry`** — tracks read offset within the head byte array, enabling partial reads without copying
- **`safeWrite`** (default: `false`) — when `true`, clones input arrays on write to protect against external mutation
- **Buffer trimming** — when `Deque` size exceeds `maxBufferElements` (default: 100), a trim merges the newest entries geometrically (roadmap A14): every entry the caller may still hold (`ownedPrefix` counts the leading entries a trim allocated), and an older own chunk only while it is not longer than what is collected, so each byte is copied O(log n) times and the FIFO keeps O(log n) entries of growing size; if that leaves more than half of `maxBufferElements` entries, it merges everything into chunks of at most `maxAllocationSize`. After any trim no buffered array is reachable from outside (`StreamBufferTrimOwnershipTest`). `shouldTrim()`, `joinsTrimMerge` and `shouldTrimMergeAll` control this
- **`available()`** returns `Integer.MAX_VALUE` when `availableBytes > Integer.MAX_VALUE`, supporting >2GB buffers

### Tests

`src/test/java/net/ladenthin/streambuffer/StreamBufferTest.java` uses JUnit 6 (Jupiter) with `@Nested` / `@DisplayName` grouping. Most tests are parameterized across 3 write variants (`ByteArray`, `Int`, `ByteArrayWithParameter`) defined in `WriteMethod.java` via `@ParameterizedTest` + `@EnumSource(WriteMethod.class)`.

## Javadoc Conventions

See [`../workspace/policies/javadoc-conventions.md`](../workspace/policies/javadoc-conventions.md).

## SpotBugs Suppressions

See [`../workspace/policies/spotbugs-suppressions.md`](../workspace/policies/spotbugs-suppressions.md).

## Spotless Formatting

See [`../workspace/policies/spotless-formatting.md`](../workspace/policies/spotless-formatting.md).
Run `mvn spotless:apply` before every commit that touches `.java` files.

## jqwik Policy

See [`../workspace/policies/jqwik-prompt-injection.md`](../workspace/policies/jqwik-prompt-injection.md).

## CI Test Diagnostics

See [`../workspace/policies/ci-test-diagnostics.md`](../workspace/policies/ci-test-diagnostics.md).

## PIT Mutation Testing

See [`../workspace/policies/pit-mutation-testing.md`](../workspace/policies/pit-mutation-testing.md).
Run PIT with the lifecycle prefix — `mvn test-compile org.pitest:pitest-maven:mutationCoverage`.

## Java 8 bytecode floor — what may ship

This artifact targets **Java 8**, so **every class a consumer's JVM can load must be class-file
major 52 or lower**. `maven.compiler.release` governs only the code *we* compile; a dependency
built for a newer Java lands in the jar untouched and surfaces as `UnsupportedClassVersionError`
on a consumer's JVM. This repo is the least exposed of the four siblings — it has no logger and
its deliverable is the plain library jar, not a fat jar — but it runs the same gate so a future
dependency cannot change that quietly.

**The gate: the `java/verify-bytecode` action of [bernardladenthin/actions](https://github.com/bernardladenthin/actions)** (its `verify-bytecode-version.sh`).
It opens every `.class` in every jar it is given and fails on any whose class-file major version
exceeds `max-major`:

```yaml
- uses: bernardladenthin/actions/java/verify-bytecode@<commit> # v1.x.y
  with:
    max-major: "52"
    paths: |          # jars or directories, one per line
      jars
    allow: |          # optional: '<jar-basename>:<entry-path>' globs to tolerate
```

Paths may be jars or directories (searched recursively for `*.jar`). `module-info.class` and
`META-INF/versions/**` are skipped unconditionally: a classpath JVM never loads either, which is
why the `release 9` `module-info` here is fine. `--allow` is a repeatable glob matched against
`<jar-basename>:<entry-path>` for anything else that must be tolerated (`allow`). Exit codes: 0 clean,
1 violations, **2 nothing to scan** (an empty input is a failure, never a pass). Wired into the
`smoke-jar` job, ahead of the smoke test itself.

## JPMS Module Descriptor

This repo ships a `module-info.java` compiled in a separate `release 9` execution. Javadoc
currently runs in **classpath mode** (javadoc `<source>` resolves to `8`), which is the *only*
thing keeping it clear of the JPMS module-mode javadoc trap that bit BAF. **Before raising the
Java / javadoc source level to ≥ 9, read**
[`../workspace/policies/jpms-module-descriptor.md`](../workspace/policies/jpms-module-descriptor.md).

## Dependency Convergence Pinning

`dependencyConvergence` is enabled (maven-enforcer). This repo has no parent POM, so its
`dependencyManagement` block (pinning `jspecify`/`hamcrest`) is the repo's only convergence
backstop — added because it previously had none. Convention + the `excludedScopes=[test,provided]`
enforcer default gotcha are in
[`../workspace/policies/dependency-convergence-pinning.md`](../workspace/policies/dependency-convergence-pinning.md).

## Release assets

The thin jar, its sources and javadoc jars and the pom are attached to the GitHub `snapshot`
pre-release and to every versioned release with the `.asc` maven-gpg wrote at deploy; no fat jar
exists here. Every publication goes through the one gate of [bernardladenthin/actions](https://github.com/bernardladenthin/actions) (full text: [docs/publication.md](https://github.com/bernardladenthin/actions/blob/main/docs/publication.md)).
`check-snapshot` / `check-tag` run `java/check-release-ref`: a release publishes only from the tag
`v<version>` of a non-SNAPSHOT version, a snapshot only a `-SNAPSHOT` version and never from a tag.
The publish jobs stage and sign the Central files locally (`-DskipUpload=true deploy`) and end in
`java/finalize-publication`, which collects what `.github/release-assets.json` names (Maven modules
are discovered from the POMs), checks it -- exact membership, every signature with `gpg --verify`,
each Central file byte-equal to its GitHub twin -- and freezes it into one package. Only after that
package is uploaded does the job output `assets_complete=true`; a missing file or signature fails
there, and nothing is published. Three pairs of consumers each need only that output, never each
other: `github-snapshot` / `github-release` (`java/publish-github`: the rolling `snapshot`
pre-release is serialized, never lets an older commit or run replace a newer one, prunes only after a
complete upload and starts as a draft; a versioned tag is refused), `central-snapshot` /
`central-release` (`java/publish-central`, no rebuild, no re-signing) and `attest-snapshot` /
`attest-release` (`java/attest-publication`). The jobs themselves stay in this workflow
(environment, permissions, concurrency); `java/check-publication` checks their wiring in every pull
request.

## Shared CI: bernardladenthin/actions (`repository-checks` job)

The CI code the four Java repositories (java-llama.cpp, BitcoinAddressFinder, srcmorph,
streambuffer) share lives once in [bernardladenthin/actions](https://github.com/bernardladenthin/actions): composite actions for single steps (`uses:
bernardladenthin/actions/<common|java>/<action>@<commit> # v1.x.y`), reusable workflows for whole
jobs (CodeQL, Maven dependency submission, REUSE, OSV-Scanner, SonarQube -- the workflow files here
only name the triggers), and templates for the files this repository has to carry itself.
Dependabot moves the pins with every release of that repository. Until 2026-10 the same code was
four byte-identical copies held together by a `.github/shared-files.sha256` manifest per repository.

The `repository-checks` job of `publish.yml` (gating both publish jobs) runs its checks, configured
in **`.github/actions-config.json`**:

- **templates**: every file this repository keeps equal to a template there (community files,
  licenses, `.editorconfig`, `.gitattributes`, `.java-version`, `.mvn/`, Dependabot, the workflow
  callers, `scorecard.yml`, the Claude workflows) still equals it, up to the repository's name and
  the action pins. To change one, change the template in bernardladenthin/actions; `python3 -m
  actionlib.common.templates --write` (with its `lib/` on `PYTHONPATH`) writes it here;
- **release gate**: every job gates both publish jobs unless `.github/release-gate-exemptions.txt`
  names it with a reason;
- **run scripts**: `bash -n` over every bash `run:` script of the workflows and local actions, so a
  broken script (a lost line continuation, say) fails here instead of in the job running it;
- **artifact timeouts**: every `upload-artifact` / `download-artifact` step times out after the
  repository variable `ARTIFACT_TIMEOUT_MINUTES`, else 20 minutes (the workflow's top-level `env`
  reads it; [`../workspace/policies/ci-artifact-timeouts.md`](../workspace/policies/ci-artifact-timeouts.md)),
  instead of GitHub's 360;
- **Dependabot**: every entry of `.github/dependabot.yml` (the template's) runs weekly on
  Saturday and has a group -- minor and patch updates as one pull request per ecosystem, a
  major update as one of its own;
- **Maven versions** (warnings only): a dependency or plugin (incl. the Spotless formatter version)
  used here in another version than in a sibling of the `java-maven` family (each sibling's POMs come
  from its own configuration), and Kotlin Gradle plugins behind the POMs' Kotlin;
- **publication**: the publication jobs are wired as the actions expect, and a dry run of
  `.github/release-assets.json` against the real POMs collects exactly what it promises.

**Dependabot pull requests do not run `publish.yml`**: its `startgate` job, which every other
job needs, is skipped for a pull request Dependabot opens or rebases (`github.actor`). The merge
to `main` runs the pipeline; a push of a person to the branch, or a dispatch on it, runs it too.

The JDK every workflow uses is `.java-version` (setup-java's `java-version-file`), a template of
the `java` set. Why a repository instead of copies:
[`../workspace/crossrepostatus.md`](../workspace/crossrepostatus.md).

## Open TODOs

Open TODOs for this repo live in [`TODO.md`](TODO.md). Cross-repo status
tracking lives in [`../workspace/crossrepostatus.md`](../workspace/crossrepostatus.md).
