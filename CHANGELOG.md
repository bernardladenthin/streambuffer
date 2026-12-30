# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed
- **A class whose write never signals passed the trace checks (found by a vacuity audit).** The
  trace acceptance (`TraceStreamBuffer.tla`, used by A6 and A18) let the model take a writer's
  signal before any line of it, and every scenario has a closer, whose signal woke the waiting
  reader later. So a `StreamBuffer` whose write never calls `signalModification()` (a lost
  wake-up on an open stream) was accepted: 48 of 51 of its traces. The code was right; the check
  could not see this defect. `SignalAt` takes the read of `waitingReaders` and the signal only at
  the code's `waitersGet` and `signalAll` lines, and the class control `no-write-signal`
  (`TraceMutants`) must be rejected in A6 (`trace-controls.sh`: 48/48) and A18 (`check-graph.sh`).
  The 51 traces of the code are accepted as before. At full size (2026-11-25 to 27): A6 accepts
  1,530 of 1,530 traces of the code and rejects every class trace with a committed write; A18
  accepts all 13 scenarios and rejects the class control in each (S3N's: 164.6 million JPF
  states). `check-graph.sh` runs the class control on its own (`class`) or the other controls
  without it (`controls-noclass`).
- **The formal checks notice a check that got weaker.** `proof.sh` requires each module's exact
  obligation count (a weakened theorem proves fewer) and fails on an omitted proof; `check.sh`
  requires the distinct states of every clean model, fails on a `.cfg` no script runs, and runs
  mutants that must violate `Fifo`, `ReaderOrder` and `AllReadersFinish`; `inductive.sh` checks
  that the code before F278 does not refine `StreamBufferWait.tla`; the JPF gate requires
  `constraints=0` (JPF prints "no errors detected" after a search the heap cut short too) and at
  least each harness's states. A background thread that dies on an uncaught throwable fails its
  test (`UncaughtExceptionsExtension`; under `-Pjml-rac` a contract violation there passed
  silently). `VERIFICATION-ASSUMPTIONS.md` (V1, V2, V10, V13, V17) and the README no longer
  claim more than is checked.
- **The two reads of the wait are two steps in the TLA+ models (found by A18).** The fast path
  of `waitForAtLeast` and the loop of `awaitAtLeast` read `availableBytes` and then
  `streamClosed`; the models read both in one step, so a write and a close between the two reads
  had no run in the model. The graph check of A18 found such runs of the code (`S6A`: a waiter
  that sees too few, then a write and the close, then reads closed and the byte again). The code
  was right, the model coarser than it. `StreamBuffer.tla`, `StreamBufferWait.tla`,
  `StreamBufferRecords.tla` and `StreamBufferCounters.tla` now take the second read as a step of
  its own (`fastclosed`, `waitclosed`). The measures of the liveness proofs rank the new stages:
  in `StreamBufferWaitLive.tla` a failed re-check now ranks above `start` (12 rank layers,
  `LSum12` in `StreamBufferCountLemmas.tla`), in `StreamBufferWaitForeverLive.tla` the second read
  of the fast path ranks a write that came between the reads. TLC (`check.sh`), Apalache
  (`inductive.sh`), the traces and their controls, and every TLAPS proof hold for the repaired
  models.
- **The finally block of the wait is a step of its own in the TLA+ models (found by A18).** The
  models lowered `waitingReaders` with the return of `awaitAtLeast`; the code lowers it in the
  finally block after. A writer that reads the count 1 in between signals, and the reader that
  parked after is woken by that signal; the model had skipped the signal (the trace acceptance
  allowed a lower count) and accepted the run only with a spurious wake-up (`S6A`, a word of 40
  events). The code was right. `StreamBuffer.tla` and `StreamBufferCounters.tla` take the finally
  block as a step (`ReaderWaitExit`), `TraceStreamBuffer.tla` checks the count exactly, and the
  refinements map a thread in it to where it goes next (`MapPc`, `MapWl`). The word is a
  regression trace (`TraceSignalBeforeExit` in `check.sh`). TLAPS: `StreamBufferCountersProof.tla`
  349 and `RefineWaitProof.tla` 3,345 obligations; `check.sh`, `inductive.sh`, the traces and
  their controls hold.
- **The A18 products run without spurious wake-ups** (`PRODUCT_SPURIOUS`, default 0): JPF's
  `await()` returns only after a signal, and with a budget a missing signal of the code could
  pass as a spurious wake-up; a word accepted without one is accepted with any budget. The
  products are about a quarter the size. Each product's TLC has a temporary directory of its
  own: two started in the same second read each other's half-written `/tmp/TLC.tla`.
- **A18 rejects a graph that is not a whole search** (found by the review of the branch): a
  JPF search cut short by a search constraint (the heap below `search.min_free`), which still
  ends with the trailer and "no errors detected", fails; `graphmin.py` compares the trailer's
  edge count with the edges it read (lines lost to a full disk), and `GraphExport` writes no
  trailer after a failed write. `REUSE_GRAPH` takes only a graph of the same arguments and
  instrumented classes, the `graphmin.py` cache is keyed by the graph's sha256, and the JPF
  configuration sets the yield break by the key jpf-core reads (`cg.break_yield`). The 13
  scenarios of 2026-11-24 pass these checks as they stand: no search constraint, and every
  graph's edge count equal to JPF's transitions.

### Added
- **CI refuses escape hatches in the proofs.** `common/check-proof-escapes` of bernardladenthin/actions
  runs in `repository-checks` over the TLA+ modules and the JML contract: a construct that makes the
  checker accept what it did not prove (`OMITTED`, `AXIOM`, `assume`, `skipesc` ...) fails the build
  unless it is exempted with a reason. Today: 29 files, 0 escapes, no exemption.
- **Several writers and closers in the detailed TLA+ model (roadmap A6 follow-up).**
  `StreamBuffer.tla` has `NW` writers and `NC` closers, each with its own steps and weak fairness;
  the writers share the bytes in commit order, a writer that finds none left stops. Every earlier
  model has one of each and checks as before (the same outcome, and the same state count where it
  checks clean). New models of the current code with two writers, two closers or both, for
  `read()`, records, `waitForAtLeast` and threads that call forever, all clean, and two probes
  that show the writers and the closers interleave; TLC checks the refinements with two of each.
  `RefineWaitProof.tla` proves the refinement of `StreamBufferWait.tla` for any numbers of
  readers, writers and closers (3,345 obligations with the repairs above). Trace validation records runs with two or three
  writers and two closers: `TraceScenario` renumbers the bytes of a run by the order the writes
  commit, as the model numbers them (51 traces in CI, all accepted, the controls reject as before).
- **Every interleaving of the code is a run of the model, for small scenarios (roadmap A18).**
  Java PathFinder explores the A6-instrumented class with state matching (a tracer for JPF that
  logs each access in an atomic block behind one scheduling point, and keeps only state the path
  determines); a
  listener writes the state graph with the logged events at its edges; `graphmin.py` reduces it
  to the minimal automaton of the event sequences (104,712 JPF states to 373 in the smallest
  scenario); `TraceGraph.tla`, the product with A6's trace acceptance (`TraceStreamBuffer.tla` as
  it is), and `graphcheck.py`, a subset construction over TLC's dump of it, show that every word
  is a run of the model, exactly (no false alarm from the model's choices). `check-graph.sh` runs
  the chain per scenario with three negative controls: a model whose writer never signals, a
  corrupted byte or count, a class whose reads do not lower the count. Accepted: one write with a
  `read()` reader and with a record reader, each with the close after the writes or at any point,
  and a `waitForAtLeast(2)` caller after one 2-byte write (close after) and after two 1-byte
  writes (close at any point) (README of `src/test/tla`). With the final model and no
  spurious wake-ups, 13 scenarios are accepted with every control rejected (2026-11-24), up
  to two readers (`read()`, records, `waitForAtLeast`) and two bytes; the largest, S3N, from
  617,868,299 JPF states (an automaton of 85,450 states, a product of 100,225,198).
  `GraphCheck.java` does the subset check in at most about 70 bytes a product state
  (`graphcheck.py` is its reference) and TLC's dump goes through zstd. CI: the
  `jpf-interleavings` job runs the smallest scenario with its controls.
- **Verification assumptions and run manifests (roadmap A16).** `VERIFICATION-ASSUMPTIONS.md`
  lists every verification result as a row (`V1` to `V18`: property, tool, scope, assumptions, CI
  job), the trusted base, the caller contracts and what no result covers; the READMEs name the row
  of each claim, and `VerificationAssumptionsTest` fails on a reference to no row or a row named
  nowhere. Every job of `formal-verification.yml` writes a manifest (commit, run, tool versions
  and SHA-256, its counts) as the artifact `manifest-<job>`.
- **The lock discipline checked on the bytecode (roadmap A17).** `LockDisciplineBytecodeTest`
  (in `mvn test`) reads `StreamBuffer`'s class files with ASM and checks, for every method and every
  path, that each access to a `@GuardedBy` field and each call of a `@GuardedBy` method holds its
  lock, and that no field is plain without `@GuardedBy`; the README's field table is checked
  against reflection. So data-race freedom by the lock discipline holds for every execution, not
  only for vmlens' scenarios. The table lacked `ownedPrefix` (A14); added. Negative controls on
  mutated class files.
- **Spurious wake-ups in the TLA+ models.** `Condition.await()` may return without a signal; the
  models now have that step, `SpuriousWake(r)`: a parked thread is woken as by a signal, within a
  ghost budget that starts at the constant `Spurious` (any natural number) and is not under
  fairness:
  - **TLC:** the detailed model with up to two spurious wake-ups checks clean (2 and 3 `read()`
    readers, records, `waitForAtLeast`, and the forever abstraction), and a probe shows the step
    happens. The existing configurations run with `Spurious = 0`, their state counts unchanged.
    Negative control in `check.sh`: a mutant that skips the test of the wait loop after a wake-up
    is clean next to a lone `waitForAtLeast(2)` without spurious wake-ups and returns short on an
    open buffer with them;
  - **TLAPS** for any number of threads and any budget: the safety of `StreamBufferWait.tla` (617
    obligations), its liveness (the budget in `Pot`, 956), the forever liveness (the budget in the
    measure, 1,378), and the refinement of `StreamBuffer.tla` (a spurious wake-up is one of the
    abstraction, 2,729); Apalache (`inductive.sh`) with the budget symbolic, and TLC refinement
    checks with spurious wake-ups;
  - **trace validation (A6):** a parked reader may wake spuriously within a budget of 3; a
    spurious wake-up written into a recorded trace is accepted with the budget and rejected
    without.
- **Liveness with threads that call forever (A13 follow-up).** With a finite stream and a closer,
  every call of every thread returns although threads call forever, with fair scheduling only (weak
  fairness per thread, writer and closer) and no lock fairness:
  - **TLC:** `StreamBufferWaitForever.tla` (the calls abstraction with a ghost refill of the call
    budget) and `StreamBufferForever.tla` (the detailed model, a thread calls again when done), with
    negative controls: fairness for the system as a whole only, no closer, and a probe that forever
    runs exist;
  - **TLAPS** (`StreamBufferWaitForeverLiveProof.tla`, 1,322 obligations, and
    `StreamBufferWaitForeverEnabled.tla`, 633): for any number of threads, writers and closers,
    under weak fairness by role (r itself, the lock holders, a signaler, a closer), which follows
    from the fairness per thread (TLC checks the implication in bounded models);
  - **an endless writer and no close:** TLC finds a reader that starves even with every thread
    step strongly fair, since the bytes go to whoever commits first; a fair lock would not help.
- **Trace validation of the TLA+ model (roadmap A6).** Recorded runs of the code are checked
  against `StreamBuffer.tla` with TLC (the approach of Cirstea, Kuppe, Merz et al. 2024):
  - **Recording:** a test-side class loader (`net.ladenthin.streambuffer.trace`, ASM) rewrites the
    bytecode of `StreamBuffer` so that every access to shared state is logged in the order it
    happens; the source and the shipped jar are untouched.
  - **Matching:** `TraceStreamBuffer.tla` extends the model unchanged and accepts a run if the
    model's steps can be placed among its accesses so that every value read and written, every
    lock holder and every call's result agree (the model is coarser than the code in three places,
    README).
  - **Results:** 990 recorded runs of 11 scenarios (up to 3 readers, records across writes,
    `waitForAtLeast` next to readers) are all accepted.
  - **Negative controls (`trace-controls.sh`):** models of older code with fewer behaviours
    (`read(b, off, len)` before #212, the semaphore wait and the missing re-check before F278), a
    model whose writer never signals, and runs with a changed returned byte are rejected.
  - **CI:** the `tla-model` job records 3 runs per scenario and runs both scripts.
- **Unbounded safety and liveness of the protocol (roadmap A13).** Counter abstractions of
  `read()` (`StreamBufferCounters.tla`), of fixed-size records with `read(b, off, len)`
  (`StreamBufferRecords.tla`, any chunking of the writes, several writers and closers) and of the
  calls of the reading side (`StreamBufferWait.tla`: every thread any number of calls, each a
  `read(b, off, len)` of its own size or a `waitForAtLeast` of its own request, several writers and
  closers) have inductive invariants containing the safety properties:
  - **Safety properties:** no empty take, a linearizable count, no write after the end, the end only
    from a closed and empty buffer; whole aligned records up to the close; every read whole, fewer
    bytes only from a closed buffer; `waitForAtLeast(M)` short only for a closed buffer.
  - **Apalache v0.63.0** (pinned by SHA-256, `inductive.sh`) checks them for fixed thread counts
    (up to 12 for `read()`) with the bytes, the read sizes, the requests and the budget of calls
    symbolic.
  - **TLAPS proofs** (`proof.sh`: 216, 488 and 577 obligations) show them for any number of
    threads, writers and closers.
  - **Liveness** (`StreamBufferWaitLive.tla`): with at least one closer, every behaviour in which
    the system does not halt while a step is possible (weak fairness of the whole, none per thread
    or lock) ends with every call returned and every thread, writer and closer done, for any
    numbers of them and any finite programs. TLAPS proves it (363 + 628 + 919 obligations): a
    natural number goes down with every step, and a step is possible until all are done; Apalache
    checks the same parts for 2 and 3 threads.
  - **An Apalache soundness bug, worked around:** Apalache 0.63.0 asserts the bounds of a
    skolemized `\E c \in a..b` globally, so a range that is empty in some state silently cuts every
    execution through it. The abstractions use ranges that are never empty, and `inductive.sh`
    rejects any other, and any constant init without a writer or a closer (`1..NW`, `1..NC`
    behind an operator).
  - **Older code:** each older version reaches a violation of the property itself in a bounded
    search from the initial state: the empty take without the F278 re-check, a torn record with
    the two-phase read before #212, a short `waitForAtLeast` result before this release's fix.
  - **Link to the code:** TLAPS proves that the detailed `StreamBuffer.tla` with the current code
    refines `StreamBufferWait.tla` for any number of readers (`RefineWaitProof.tla`, 2,656
    obligations), so the unbounded safety holds for the detailed model (not the liveness: the
    refinement is of the specifications without fairness); TLC checks the
    refinement of each abstraction in the bounded configurations (2 and 3 readers). The
    abstractions build in the count lowered once per read, so F279 stays shown by the bounded model
    only. For the proof, `StreamBuffer.tla` defines `Flat` as a recursive function (tlapm cannot
    parse a RECURSIVE operator) and keeps the ghost `toff` (`Len(taken) % ReadLen`, checked by TLC).
  - **CI:** the scheduled `tla-model` job runs Apalache and the refinements, the scheduled
    `tlaps-proofs` job the TLAPS proofs, with tlapm built from a pinned commit (no tagged 1.6
    release exists; the rolling 1.6.0-pre asset is replaced with every tlapm commit).
- **A TLA+ model of the wait/wake-up/close protocol (roadmap A5).** `src/test/tla/StreamBuffer.tla`,
  checked with TLC (v1.7.4, pinned by SHA-256) in the scheduled job `tla-model`. The code since F278
  checks clean with 1, 2 and 3 readers, safety and liveness (every reader returns). The code before it
  fails as it did: with two readers TLC finds the empty take (`NoSuchElementException`), and with the
  re-check alone a deadlock after the close; without the re-check the condition fails too. A
  mutation without the waiting-reader count deadlocks, so the model checks that optimization. The
  model also covers `read(b, off, len)` of several bytes and the count a lock-free reader sees:
  with 2-byte records the current code checks clean, the two-phase read before #212 yields the
  torn record `<<1, 3>>`, and lowering the count per entry as before F279 shows a count from the
  middle of a read (`AvailLinearizable`). Writes of several bytes (one FIFO entry each), a `read()`
  reader next to a record reader, and `waitForAtLeast` called directly are modeled too: the current
  code checks clean, the code before F278 deadlocks with a waiter next to a reader, and a model
  (`WaitSnapshot2`) found that `waitForAtLeast` could return fewer than requested on an open buffer
  (fixed, see Fixed).
- **ESC proves every obligation twice, with Z3 and with cvc5.** The formal-verification job runs the
  same 15 ESC proofs a second time with cvc5 1.3.2 (bundled with OpenJML) and requires the same
  count, so no proof rests on a single solver (the nonlinear ceiling division included). A falsified
  contract is rejected by both. Yices2, also bundled, fails every obligation with `ERROR` here.
- **jcstress and the contended benchmark on arm64 (roadmap A7).** ARM reorders memory accesses far
  more than x86 (TSO), so a missing happens-before shows up there first. Measured on the GCC Compile
  Farm (cfarm424, Neoverse-N1, JDK 21.0.13, 2026-11-11): jcstress default mode **342/342 passed**; the
  benchmark ran under a shared load (errors of ±26–89 ms, a report only). The dispatch-only job
  `arm64-jcstress-benchmark` repeats both on GitHub's `ubuntu-24.04-arm` runner.
- **Several readers in every concurrency tool (roadmap A3).** vmlens:
  `StreamBufferSeveralReadersInterleavingTest` (two readers and a close, two record readers, a trim
  with a trim start signal, `safeWrite` with a concurrent single-byte write). jcstress:
  `TwoReadersCloseRace`, `TwoReadersTwoWritesRace` (`Mode.Termination`, the one actor starts the
  second reader) and `RecordReadersRace` (torn records forbidden). Lincheck: reads included, one at a
  time and only what is buffered (`nonParallelGroup`), and `StreamBufferTrimLincheckTest` with
  `maxBufferElements` 2. JPF: `WaitAndRead.jpf` (a `waitForAtLeast(2)` caller next to a reader) and
  `TrimReentrancy.jpf` (a trim start signal writing from inside the trim). Against the code before
  F278 (`b3c309e`) the several-reader checks are red: jcstress STALE for both two-reader races and an
  exception in `RecordReadersRace`, JPF a deadlock in `WaitAndRead.jpf` after 9,009 states.
- **Data-race freedom as a stated argument (roadmap A4).** README "Data-Race Freedom": JLS §17.4.5,
  a table of every shared field (final, volatile, atomic or lock-guarded) and why the `byte[]`
  contents are safe; the vmlens job, which fails the build on any data race, is the gate. The limits
  are stated: the executed scenarios; the JDK classes and the JVM are trusted.
- **Virtual threads (roadmap A7).** `StreamBufferVirtualThreadsTest` (64 virtual readers, 4 virtual
  writers of 1429-byte records, also with trim and a slow trim signal) runs in the default build.
  The scheduled job `virtual-threads-jdk21` runs it on JDK 21 under JFR and reports
  `jdk.VirtualThreadPinned` events inside `StreamBuffer` (locally 2026-11-11: none; a probe with a
  sleep inside `synchronized` produced two, so the recording works). `StreamBufferContendedBenchmark`
  (JMH): platform vs virtual threads, 1 or 4 writers and readers, a report and the baseline for A8.
- **`waitForAtLeast(long bytes, long timeout, TimeUnit unit)`:** waits at most the given time and
  returns the available bytes, fewer on timeout or close (`isClosed()` tells which); a timeout of
  zero or less does not wait. Cancellation by deadline instead of only by interrupt
  (`Condition.awaitNanos` on the wait condition of F278). JML contract, the static boundary
  `hasTimeLeft` in the ESC scope (15 proofs).
- **API compatibility gate.** `mvn verify` runs japicmp 0.27.0 against the last release on Maven
  Central (`japicmp.baseline.version`, 1.2.0) and fails when the version step is too small for the
  change under semantic versioning (a binary-incompatible change needs a new major version). Its
  first run found the four methods under "Removed", hence 2.0.0.
- **Class invariants and stronger contracts under OpenJML RAC.** Four class invariants
  (`0 <= availableBytes`, `0 <= positionAtCurrentBufferEntry`, `1 <= maxAllocationSize`,
  `0 <= maxObservedBytes`) now run, after the stream adapters' delegating calls were qualified
  (`StreamBuffer.this.writeSingleByte(b)`) to work around OpenJML/OpenJML#1012. New contracts on
  the read and write paths, `waitForAtLeast`, `waitForAnyData` and `close()`: a short read or the end
  of the stream only on a closed and then empty buffer, a write fails only on a closed buffer,
  every read and write is counted, `close()` leaves the buffer closed. They only use monotone state,
  so they hold under concurrency. A falsified copy of each failed the RAC run (negative controls).

### Changed
- **Downloads accept only HTTPS, on redirects too**: the `curl` calls of `setup-openjml`,
  `formal-verification.yml`, `src/test/tla/build-tools.sh` and `src/test/remote/setup.sh` run with
  `--proto '=https'` (SonarCloud `githubactions:S6506`).
- **Formal verification: TLA+ tools 2026.12.27.014309 (tlaplus `52a6ba2`, was v1.7.4 of 2024), built from
  the pinned commit** by `src/test/tla/build-tools.sh` (about 15 s): upstream replaces the jar of its 1.8.0
  release with every commit, so that file cannot be pinned by SHA-256. v1.7.4 can report success for a
  violated liveness property (tlaplus issue 1523, fixed 2026-11-27: its own test model passed in 2 of 3
  runs with v1.7.4 and fails every time now), and `check.sh`'s liveness results rested on it; they hold
  with the new version, with the same number of states in every model. TLC names the violated property now, which `check.sh`
  requires, and runs with `-noGenerateSpecTE`, since it would write a trace spec next to the models for
  every expected violation (`trace.sh` took those for traces).
- **Formal verification: tlapm `b02ff33` (2026-12-24, was `ff40755`) with OCaml 5.5.2 (was 5.2.1), and jpf-core
  `c517709` (was `e61e396`).** JPF explores exactly the states it did. The TLAPS proofs prove the same theorems
  and needed changes: tlapm's Z3 went from 4.8.9 to 5.4.1, for which a few large steps are split into small ones;
  the step from `A => B` to `ENABLED A => ENABLED B` uses `ENABLEDrules`; the steps for `PTL` declare
  `NEW n, n \in Nat` instead of `NEW n \in Nat` (tlapm's soundness fixes of 2026-12-01); and the refinement proof is
  in five modules, since tlapm needed over 8 GB of memory for it in one. `proof.sh` reports a tlapm that was
  killed and goes on with the next module, instead of ending without a word. (The proofs were adapted with
  `342a744`; the two commits after it change tlapm's own tests only.)
- **Formal verification: OpenJML 21.0.30 (from 21.0.29), and RAC runs the tests at full size.** The release
  fixes OpenJML/OpenJML#1050, whose stack trace per `System.arraycopy` made the unscaled suite take hours and
  write 21 GB of log. The stress loops and the jqwik properties had been cut down under `-Pjml-rac` for that
  reason; the cut is gone (up to 400 times more iterations), and the suite takes 2:36 min there. ESC proves the
  same 17 of 17 methods with Z3 and with cvc5.
- **maven-enforcer-plugin 3.8.0 (from 3.7.0)**, in step with the sibling repositories. It needs Maven 3.9.0, which the
  build requires already.
- **japicmp-maven-plugin 1.1.0, awaitility 4.4.1 (test scope), pitest-maven 1.31.1, maven-source-plugin
  3.5.0, git-commit-id-maven-plugin 10.1.1 and `codecov/codecov-action` v7.2.0**, the shared build tooling in
  step with the sibling repositories.
  japicmp 1.0.0 brought a redesigned HTML report (`target/japicmp/`); the compatibility gate and its
  configuration are unchanged.
- **spotless-maven-plugin 3.12.0, `ossf/scorecard-action` v2.6.0, `github/codeql-action` v4.39.4 and
  `anthropics/claude-code-action` v1.0.286**, in step with the sibling repositories.
- **`anthropics/claude-code-action` v1.0.278**, in step with the sibling repositories.
- **`actions/setup-java` 6.3.0 and `anthropics/claude-code-action` v1.0.276**, in step with the sibling
  repositories.
- **TLA+ model: weak fairness for the readers.** `StreamBuffer.tla` assumed strong fairness for
  the readers (fair locks, which the JDK does not promise); every model of the current code checks
  with weak fairness, so `Fairness` is weak now.
- **Trim merges geometrically instead of copying the whole buffer every time** (TODO roadmap A14).
  A trim now merges the newest entries: every array the caller may still hold, and an older chunk
  of its own only while it is not longer than what is collected, so each byte is copied O(log n)
  times and the FIFO keeps a few chunks of growing size instead of one array; if that leaves more
  than half of `maxBufferElements` entries, it merges everything as before. Measured on dedicated
  cores (Vultr, EPYC Milan, JDK 25): `StreamBufferContendedBenchmark` at the default threshold
  went from 32-47 ms to 3.3-4.8 ms per 11 MiB transfer (9-13x); the old trim recopied the backlog
  on every trim and took 82-89 % of the CPU. After a trim no buffered array is reachable from
  outside, as before: a trim copies every caller array (`StreamBufferTrimOwnershipTest`, which
  fails if a trim keeps one). Two new static helpers, `joinsTrimMerge` and `shouldTrimMergeAll`,
  join the ESC scope (17 proofs, Z3 and cvc5).
- **jcstress runs in quick mode in pull requests** (`jcstress.mode` in `pom.xml`). With the
  several-reader races the default mode planned 864 runs instead of 482 and about doubled the
  Publish pipeline's Test job to 80-90 minutes. The default mode runs in the scheduled job
  `jcstress-default` (x86) and in `arm64-jcstress-benchmark`.
- **vmlens runs without the JaCoCo agent** (`jacoco.skip` in the `vmlens` profile). JaCoCo writes its
  coverage probes into one unsynchronized `boolean[]` per class, so two threads running the same
  method raced on it and vmlens reported 13 data races in the several-reader scenarios that were not
  in `StreamBuffer`; without the agent there are none.
- **The JPF job runs six harnesses** and has a new sibling, `virtual-threads-jdk21` (both scheduled
  or dispatched only). The pom gets `streambuffer.test.jvmArgs`, extra arguments for the forked test
  JVM (`-DargLine` does not reach the fork, JaCoCo owns that property).
- **`read(b, off, len)` takes its bytes in one step.** It still waits until all `len` bytes are
  buffered (or the buffer is closed), but now takes nothing before that and then all of them under
  one lock hold; before, it took the first byte, released the lock and waited for the rest. The bytes
  of one call are therefore contiguous in the stream, also with several readers: readers of a fixed
  record size each get whole records, so the buffer works as a work queue with competing consumers
  (README "Fixed-Size Records with Several Readers"). For a single reader the results are the same,
  except that an interrupted read no longer loses the byte it had taken.
- **An interrupted read throws `java.io.InterruptedIOException`** instead of a plain `IOException`
  wrapping the `InterruptedException`: the cause is still the `InterruptedException` and the
  thread's interrupt flag is still set again; `bytesTransferred` is 0, since a read takes no byte
  before its wait is over. A subtype of `IOException`, so callers that catch `IOException` are
  unaffected. The JML spec now names it in `signals_only`.
- **Documentation:** the `.jml` header no longer names a Checker Framework Lock Checker profile
  (there is none; the Lock Checker is deferred) and cites DOI 10.1145/3594729 under its real title, de
  Boer et al., "Formal Specification and Verification of JDK's Identity Hash Map Implementation".
- - **Dependabot: one grouped pull request per ecosystem a week, on Saturday.**
  `.github/dependabot.yml` is the template of bernardladenthin/actions v1.2.1: every minor and
  patch update of Maven, and of the GitHub Actions, comes in one pull request (a major update
  stays a pull request of its own), on Saturday, so a week of updates is one merge and one run of
  the pipeline on `main`. `common/check-dependabot` in `repository-checks` holds the file to that
  rule, and every action and reusable workflow of bernardladenthin/actions is pinned at v1.2.1.
- **bernardladenthin/actions v1.2.7.** The Claude review of a pull request and the answer to an `@claude` mention are
  its actions `common/claude-review` and `common/claude-assistant`: `claude-code-review.yml` and `claude.yml` only call
  them, and the model (Claude Haiku 5.5 now) is set in one place for every repository.
- **bernardladenthin/actions v1.2.5.** Its reusable CodeQL workflow runs `github/codeql-action` v4.39.7, which
  fixes GHSA-r4rr-x8p7-qv2x (tokens given to `codeql-action/init` could leak; none are given here), and its
  OSV-Scanner, Gradle and release actions are current.
- **bernardladenthin/actions v1.2.4.** Every action and reusable workflow of it is pinned at v1.2.4
  (from v1.2.3). Its `.gitattributes` template checks batch files (`*.bat`, `*.cmd`) out with CRLF, because
  cmd.exe can miss a label in a file with LF line ends; this repository has none today.
- **bernardladenthin/actions v1.2.3.** Every action and reusable workflow of it is pinned at v1.2.3
  (from v1.2.2), a release of newer pins only: actions/setup-java v6.3.0 in its composite actions,
  github/codeql-action v4.39.4 and google/osv-scanner-action v2.7.1 in its reusable workflows, and
  Gradle 9.9.2 as the default of `java/verify-signing-key-gradle`.
- **bernardladenthin/actions v1.2.2.** The snapshot publication no longer deletes the `snapshot` tag
  when GitHub refuses the workflow token the move (a 403 after a change to a workflow file): the
  tag stays where it is, the run warns with the command that moves it, and the pre-release is
  updated all the same. Before, the fallback deleted the tag, could not create it again, and left
  the pre-release a draft (java-llama.cpp, Publish run 42708115919).
- **CI: every artifact upload and download step times out**, after the minutes of the repository
  variable `ARTIFACT_TIMEOUT_MINUTES`, else 20 (9 steps in `publish.yml` and
  `formal-verification.yml`). In a Publish run of java-llama.cpp an `upload-artifact` step hung
  for hours after a build of a minute and a half, with GitHub's 360-minute default the only limit;
  the longest transfer measured over two complete runs of that pipeline took 18 s. The workflow's
  top-level `env` reads the variable with the default, each step says `timeout-minutes: ${{
  fromJSON(env.ARTIFACT_TIMEOUT_MINUTES) }}`, and `common/check-artifact-timeouts` of
  bernardladenthin/actions v1.2.0 holds that layout in `repository-checks`.
- **CI: a pull request Dependabot opens or rebases does not run the Publish pipeline.** Its
  `startgate` job, which every other job needs, is skipped for it (`github.actor`), so every job
  of the run is skipped. Such a run got none of the repository's secrets and Dependabot rebases
  its pull requests on every change of `main`. The merge to `main` runs the pipeline; a push of a
  person to the branch, or a dispatch on it, runs it too.
- **bernardladenthin/actions v1.2.0** (from v1.1.1) for every action and reusable workflow it
  pins.
- **exec-maven-plugin 3.7.0 and `anthropics/claude-code-action` v1.0.271**, in step with the sibling
  repositories. exec-maven-plugin 3.7.0 needs Maven 3.9.0, so maven-enforcer requires Maven 3.9.0
  instead of 3.6.3 to build.
- **Build plugins and Actions, in step with the sibling repositories:** Error Prone 2.52.0, Checker
  Framework 4.4.0, spotless-maven-plugin 3.11.0, pitest-maven 1.30.2, `actions/setup-java` 6.2.0,
  `github/codeql-action/upload-sarif` 4.39.3 and `anthropics/claude-code-action` v1.0.269.
  `bernardladenthin/actions` is pinned at v1.1.1: its actions and reusable workflows run
  `actions/setup-java` 6.2.0, `github/codeql-action` 4.39.3, `gradle/actions/setup-gradle` 6.4.1 and
  `softprops/action-gh-release` 3.0.4, and `verify-signing-key-gradle` signs with Gradle 9.9.0 by
  default.
- **Build plugins:** jacoco-maven-plugin 0.8.16, palantir-java-format 2.103.0 (no formatting change)
  and `anthropics/claude-code-action` v1.0.264, the same pins as the three sibling repositories.
- **The GPG signing-key preflight runs only when something is published.** The two jobs
  `verify-signing-key` and `verify-signing-key-gradle` ran on every trigger: red on every pull request,
  because the `maven-central` environment admits only `main` and `v*` tags, and on a push to `main`
  they sat out the environment's wait timer for a run that publishes nothing. They run now on a
  `publish_to_central` dispatch only, still at the start of the run, and both publish jobs need them
  (no longer an exemption of the release gate).
- **`bernardladenthin/actions` pinned at v1.1.0.** v1.1.0 adds `java/audit-publication`, an audit of a
  published release from the outside (not used here yet); nothing changes for the actions in use.
  v1.0.3 before it made the snapshot publication survive
  GitHub: the Central snapshot transfer lists the jobs of older runs 50 per page and repeats GitHub
  reads on a server error, and a refused move of the `snapshot` tag deletes and re-creates it (both
  failed in java-llama.cpp's first snapshot dispatch on v1.0.1). v1.0.2 before it carried a
  documentation change only:
  the license collector's `python3 -c` guard must use single-quoted Python string literals, because
  `exec-maven-plugin` drops a double quote out of an argument on Windows. This repository does not use
  that construct, so nothing changes here; the pin moves so all four repositories stay on the same tag.
- **The shared CI code moved to [bernardladenthin/actions](https://github.com/bernardladenthin/actions).**
  The build-check library, the publication gate and its consumers, the signing-key checks and the
  shared scripts and workflows are actions and reusable workflows there, pinned by commit; the
  `shared-files` job and `.github/shared-files.sha256` are replaced by the `repository-checks` job,
  configured in `.github/actions-config.json`: the files this repository must carry are compared with
  the templates there, and the publication wiring and a dry run of the release asset contract are
  checked in every pull request.
- **Releases and snapshots are published through one local gate.** The publish jobs stage and sign
  everything, `publication.py prepare` checks the exact file set, every signature and the version
  against the tag (`v<version>`, no `-SNAPSHOT`; `check-tag` / `check-snapshot` check it first), and
  freezes the result; the GitHub release, the Maven Central transfer and the provenance attestation
  are independent jobs on that frozen package, so a Central outage no longer hides the GitHub files and
  nothing is attached before the gate has passed. Builds run on JDK 25 (`.java-version`); the
  published bytecode target is unchanged. Every published jar carries `LICENSE` and `THIRD_PARTY.md`
  under `META-INF/third-party/`.

### Added
- OpenSSF Best Practices badge added to README (project 12861).
- `CONTRIBUTING.md` with build instructions, test policy, and PR workflow.
- `SECURITY.md` with vulnerability reporting process and response SLA.
- `CODE_OF_CONDUCT.md` based on the Contributor Covenant 2.0.
- `docs/RELEASE.md` describing the Maven Central release process (moved out of `CHANGELOG.md`).
- Initial `CHANGELOG.md`, retroactively populated from git tags v1.0.0–v1.2.0 and GitHub release notes.
- Cancellable pipeline start-gate via a `startgate` GitHub Environment with configurable wait timer.

### Changed
- Formal verification: the last bundled-spec workaround is gone. OpenJML 21.0.29 also ships the RAC fix
  for `ArrayDeque.jml` (OpenJML/OpenJML#1012), so the setup action no longer deletes any bundled spec
  (fixups v3); RAC 285/285 against the unmodified 21.0.29 distribution. The class-invariant blocker is
  narrowed down: RAC miscompiles an unqualified call from an inner-class method to an outer instance
  method (`writeSingleByte(b)` in `SBOutputStream`), see TODO.md.
- **Documented: `read(byte[], off, len)` waits for all `len` bytes** (or for `close()`), a deliberate
  deviation from the `InputStream` contract that has been the design since the first version but was
  stated nowhere. The Javadoc of `getInputStream()` and the README ("Full `InputStream`/`OutputStream`
  Compatibility", "Deadlock Behavior → Read") now say so, with the `waitForAnyData()` + `available()`
  pattern for request/response protocols; the README's `maxAllocationSize` default reads
  `Integer.MAX_VALUE - 8`, as the code has it.
- Build tooling: spotbugs-maven-plugin 4.10.4.1 -> 4.10.5.0 (SpotBugs 4.10.5, the first release that reads
  JSpecify; nothing to report here), in step with the sibling repositories.
- Build and test tooling bumped in step with the sibling repositories: Spotless 3.10.4 and Checker
  Framework 4.3.1. The shared `check-versions.py` now also compares the Kotlin Gradle plugins of a
  repository with its POMs' Kotlin (nothing to compare here) and reads java-llama.cpp's
  `examples/server/pom.xml`.
- **CI prints the runner's CPU** at the top of `test`, `vmlens` and the three formal-verification jobs
  (`.github/print-host-info.sh`, a shared file of the four repositories): Z3's proof times and the
  Lincheck and jcstress runs depend on it.
- Formal verification: OpenJML 21.0.29 (from 21.0.28). ESC 14/14 (1.7 s locally: SMT commands are now
  pipelined) and RAC 285/285 unchanged. The `AtomicLong.jml` workaround is gone -- the upstream fix
  (OpenJML/Specs#29) shipped in 21.0.29 -- while `ArrayDeque.jml` was still deleted at install. Class
  invariants still break RAC (now `NoSuchMethodError` on the inner stream classes), so they stay out.
- Build tooling bumped in step with the sibling repositories: `anthropics/claude-code-action` v1.0.258 and
  `github/codeql-action` v4.39.1. maven-clean-plugin 3.5.0, maven-resources-plugin 3.5.0,
  maven-install-plugin 3.2.0, maven-deploy-plugin 3.2.0 and maven-dependency-plugin 3.11.0 are now declared:
  no POM named them, so their versions came from whichever Maven ran the build. Maven 3.9 runs clean 3.2.0,
  resources 3.3.1, install and deploy 3.1.x and dependency 3.7.0; the Ubuntu runners' Maven 3.10.0 already
  matches, except that it leaves the dependency plugin to the newest release. Resource output is
  byte-identical under resources 3.3.1 and 3.5.0.
- Build tooling: Gradle 9.8.2 in the shared `verify-signing-key-gradle` job, in step with the sibling
  repositories.
- Formal verification: OpenJML 21.0.28 (from 21.0.27; default solver z3 5.1.0). ESC 14/14 and RAC
  285/285 unchanged; the bundled-spec workarounds stay (the upstream fixes are not in 21.0.28).
- **CI: shared files and the release gate are checked.** The files kept byte-identical with the sibling
  repositories are listed with their SHA-256 in `.github/shared-files.sha256`; a new `shared-files` job
  fails on a copy changed here alone and warns on a sibling's differing copy. The same job runs the
  shared build-check library's tests and `check-release-gate.py`: every job must gate both publish
  jobs unless `.github/release-gate-exemptions.txt` says why (`vmlens` now gates). The crash-log step
  and the signing-key preflight are shared scripts (`print-crash-logs.sh`, `verify-signing-key.sh`)
  instead of copies pasted into the workflow.
- **Workflow jobs kept identical across the repositories are checked too**: a
  `.github/shared-files.sha256` entry `.github/workflows/publish.yml#<job>` hashes one job (`startgate`,
  `shared-files`, `verify-signing-key`, `check-snapshot`, `check-tag`, and where present
  `verify-signing-key-gradle`, `github-snapshot`, `github-release`).
- **More shared files, and files identical up to the repository name**: a shared-files entry ending
  in `?repo` is hashed with the repository's name replaced by `{repo}`. Added: `.editorconfig`,
  `.gitattributes` (now with `*.gguf binary` everywhere), `FUNDING.yml`, `CODEOWNERS`, the license texts,
  `SUPPORT.md`, `ISSUE_TEMPLATE/config.yml` and further files listed in `.github/shared-files.sha256`;
  the signing self-test now runs on Gradle 9.8.0 in all four repositories.
- **The JDK is named once, in `.java-version`**: every workflow reads it through setup-java's
  `java-version-file` (the `JAVA_VERSION` env and the literal `21`s are gone); `.java-version` and
  `codeql.yml` are now byte-identical in all four sibling repositories and in the shared-files manifest.
  The one-JDK `test` matrix became a plain job on `.java-version` (check name `Test`, crash artifact
  `crash-dumps`); the JPF job still pins 11 + 21 explicitly, since jpf-core needs JDK 11.
- **CI files are licensed `MIT OR Apache-2.0`**: every `.github` file carrying only the owner's
  copyright now has the same license header in all four sibling repositories, so the shared ones are
  byte-identical. `claude.yml`, `claude-code-review.yml`, `scorecard.yml`, `reuse.yml`,
  `osv-scanner.yml`, `dependabot.yml` and `CODE_OF_CONDUCT.md` joined the shared-files manifest;
  `osv-scanner.yml` now grants `contents: read` instead of `read-all` (as java-llama.cpp already did).
- **Workflow run scripts are parsed in the `shared-files` job**: `check-run-scripts.py` runs `bash -n`
  over every `run:` script of the workflows and composite actions that runs in bash (shell decided as
  the runner does), so a broken script fails within minutes instead of in the job that runs it.
- **Maven versions are compared with the sibling repositories**: `check-versions.py` (in the
  `shared-files` job) warns where a dependency or plugin -- incl. annotation-processor paths and the
  Spotless formatter version -- is used in another version than in a sibling's default branch.
- Build and test tooling bumped to latest stable in step with the sibling repos: spotless 3.10.2 → 3.10.3,
  palantir-java-format 2.98.0 → 2.99.0, NullAway 0.14.1 → 0.14.2, archunit-junit5 1.5.0 → 1.5.1.
- Build plugins bumped to latest stable: `com.diffplug.spotless:spotless-maven-plugin` 3.9.0 → 3.10.0,
  `com.github.spotbugs:spotbugs-maven-plugin` 4.10.3.0 → 4.10.4.0 (restores parity with the
  cross-repo tool-version matrix).
- CI actions bumped to latest: `actions/setup-java` v5 → v6, `github/codeql-action/*` v4.37.7 →
  v4.37.8, `google/osv-scanner-action` reusable workflows v2.5.0 → v2.5.1.
- CI `publish.yml`: added `check-snapshot`/`check-tag` gate jobs to fix release routing.
- CI `publish.yml`: `softprops/action-gh-release` bumped from v2 to v3.
- CI `publish.yml`: `org.codehaus.mojo:exec-maven-plugin` bumped to 3.6.3.
- Release Process prompt template moved from `CHANGELOG.md` to `docs/RELEASE.md`.
- `maxAllocationSize` defaults to `Integer.MAX_VALUE - 8` (was `Integer.MAX_VALUE`);
  `setMaxAllocationSize` clamps larger values to it.
- **Tests that could pass without checking anything are tightened.** The jqwik properties
  (`StreamBufferProperties`) now run in every build: their class name matched none of Surefire's
  default include patterns, so they ran nowhere; under `-Pjml-rac` they use 100 tries instead of 1000.
  The concurrent `safeWrite` test records every failure of its background threads and checks the byte
  count, since `Waiter.resume()` never rethrows and a reader that died early left it green. A test
  whose wrapping output stream threw before it reached the buffer is removed (its message was the
  test's own). A new test pins that `close()` waits for a write on another thread, the half of the
  write/close fix the existing single-threaded test does not see. The close-during-trim tests describe
  the current `trim()`, which copies straight from the FIFO, instead of a read phase and a write-back
  through the streams.
- **Formal verification: a third JPF harness** (`WriteClose.jpf`) model-checks writer, closer and
  reader in three threads, i.e. the order of write and close, which the existing harness cannot see.
  Under RAC the two stress loops of `StreamBufferTest` are scaled down (`streambuffer.test.rac`):
  RAC prints a stack trace for every `System.arraycopy`/`clone` (OpenJML/OpenJML#1050), and unscaled
  the job ran into its timeout with every contract holding.

### Removed
- **Breaking: four public methods, so the next release is 2.0.0** (the API gate, japicmp against
  1.2.0, reports them as binary-incompatible). Removed in June 2026 without a CHANGELOG entry;
  each has a direct replacement:
  - `getBufferSize()` → `getBufferElementCount()` (same value: the number of `byte[]` entries, not
    bytes; the old name read like a byte count).
  - `blockDataAvailable()` → `waitForAnyData()` (returns the available byte count instead of
    `void`; the old method was deprecated and pointed to a private one).
  - `correctOffsetAndLengthToRead(byte[], int, int)` → `validateOffsetAndLengthToRead(byte[], int, int)`.
  - `correctOffsetAndLengthToWrite(byte[], int, int)` → `validateOffsetAndLengthToWrite(byte[], int, int)`.

### Fixed
- **External signals keep their "max 1 permit" (bug-hunt finding F280).** A semaphore registered
  with `addSignal` could get two permits when two threads wrote (or wrote and closed) at the same
  time: both saw no permit and both released. The check and a claim of the semaphore are now one
  step under a short internal lock; the `release()` itself runs outside it, and a signal that finds
  the claim is noted and released again by the claimant if the permit is gone by then, so no signal
  is lost. The same holds for the trim start and end signals. Deterministic tests, a TLC model of
  the old release, of a plain skip (loses a signal) and of the new one, and a TLAPS proof that a
  semaphore never holds more than one permit and no signal is lost, for any number of signalers.
- **`waitForAtLeast` could return fewer bytes than asked for on an open buffer.** Its waiting
  branch checked `availableBytes` against the request and then read it a second time for the
  result; a reader next to it could take bytes in between, and the call returned, say, 1 for
  `waitForAtLeast(2)` while the stream was open, against its own JML postcondition
  (`\result < bytes ==> isClosed()`). Both waiting branches (untimed and timed) now return the count
  they checked, as the fast path already did; fewer than requested comes back only for a closed
  stream (or, for the timed variant, when the time ran out). Found by the TLA+ model
  (`WaitSnapshot2`, now the counterexample for the old code; `WaitChecked2` checks the fix) and
  confirmed on the bytecode by the new JPF harness `WaitSnapshot.jpf`.
- **`available()` could see a count between two FIFO entries during `read(b, off, len)`** (bug-hunt
  finding F279). The read copied all its bytes under the lock but lowered `availableBytes` (and
  counted `totalBytesRead`) per entry, so the lock-free readers of those counters (`available()`,
  `getAvailableBytesExact()`, `getTotalBytesRead()`, the fast path of `waitForAtLeast`) could see a
  value no sequential execution has. Found by the Lincheck test once it included reads; the counters
  now change once per read.
- **CI: the JPF job failed on every run after the first** with "cannot find gov.nasa.jpf.JPF": its
  cache held only `jpf-core/build`, and on a cache hit the clone with `jpf.properties` was skipped. It
  now caches the whole jpf-core checkout (without `.git`) under a new key.
- **Several readers on one stream (bug-hunt finding F278).** The buffer was correct for one reader
  only. A write or `close()` woke at most one waiting reader (the internal semaphore held at most one
  permit), so with two readers parked in `read()`, two writes left one of them blocked while a byte
  was buffered, and a `close()` left one blocked forever. A reader also checked the buffered count
  outside the lock and then took the first entry under it without checking again, so when another
  reader had taken the bytes meanwhile, `read()` threw `NoSuchElementException`. Now every write and
  the close wake all waiting readers (a `Condition` of a separate `ReentrantLock`, which also does not
  pin a virtual thread's carrier), and a reader checks the count again under the lock and waits again
  if the bytes are gone. A write
  takes that lock only while a reader waits, and a read with enough buffered bytes does not take it. Each byte
  reaches exactly one reader, in FIFO order; readers are not served fairly. Several writers were
  already safe: each write is atomic. Regression tests in `StreamBufferConcurrentReadersTest` (red
  before the fix) and a third JPF harness, `TwoReaders.jpf`.
- **`safeWrite` could be bypassed by a concurrent `write(int)`.** A single-byte write set an
  instance-wide flag that told an array write running on another thread not to clone its array, so
  with `setSafeWrite(true)` the caller's array could land in the buffer by reference and later changes
  to it reached the reader. The flag is gone; whether to clone is a parameter of the private write path.
- **A concurrent `trim()` no longer lets a reader see a half-emptied buffer.** `trim()` drained the
  buffer through its own input stream and wrote the bytes back, so the buffered count fell to 0 and rose
  again while `read()` and `waitForAtLeast` read it without the lock: a reader could get fewer bytes
  than requested, or end of stream, on an open stream. `trim()` now copies the entries straight from the
  FIFO into blocks of at most `maxAllocationSize` and leaves the count unchanged.
- **A `trim()` whose allocation fails no longer loses buffered bytes.** The consolidation allocated its
  blocks one at a time, each after the entries of the previous block had already been polled from the
  FIFO, so an `OutOfMemoryError` on a later block left the buffer with those entries gone while the
  byte count still included them: a reader then failed or read the wrong bytes. Every block is now
  allocated before the FIFO is touched, so the error propagates out of the write with the buffer
  exactly as that write left it, and the next write trims again. The allocation goes through one
  package-private seam (`allocateTrimChunk`), which is how the test provokes the failure.
- **A `write` racing `close()` from another thread can no longer land after the close.** The closed
  check ran before the lock was taken and `close()` set the flag without it, so a writer that had passed
  the check could append after a reader had seen "closed, 0 bytes" and reported end of stream. The check
  now runs under `bufferLock` and `close()` sets the flag under the same lock: a write is either fully
  buffered before the close or fails with "Stream closed"; `close()` waits for a write or `trim()` in
  progress on another thread.
- **CI: the GitHub `snapshot` pre-release holds exactly the current build, and the release assets
  include the pom.** `gh release upload --clobber` replaces same-named assets and never removes any
  other, so the `snapshot` release accumulated: the 1.2.0-SNAPSHOT jar and javadoc jar (unsigned, from before the
  signature check existed) and three SpotBugs plugin jars (`fb-contrib-7.6.4.jar`, `fb-contrib-7.7.4.jar`,
  `findsecbugs-plugin-1.14.0.jar`) an old collect step uploaded from `target/spotbugs/` in 2026-05, 5 of its
  11 assets. `github-snapshot` now deletes every asset
  the run did not upload, after the upload and each printed by name; it refuses an empty upload,
  treats an asset that is already gone as removed and fails only after trying every deletion (asset
  by asset on purpose: the job's first form deleted and recreated the release, and failed in every
  burst of main pushes in May 2026); versioned releases are never pruned, and the next snapshot run
  clears the backlog by itself. The collect steps copy
  `<artifactId>-<version>.pom` + `.pom.asc` as well (Central had them, the release did not), and
  the signature check counts every attachable type (`*.jar`, `*.aar`, `*.pom`) instead of jars
  alone. Shared job text with the two sibling repositories (`shared-files.sha256`), the convention
  in `workspace/policies/fat-jar-release-assets.md`.
- **CI: snapshot deploy fails with HTTP 401 on Maven 3.10 (seen in java-llama.cpp).** The runners moved to Maven 3.10, which
  sends a `<server>`'s credentials only to the origins declared for it; for the id `central` that is
  `https://repo.maven.apache.org`, so the upload to `central.sonatype.com/repository/maven-snapshots/`
  goes out without credentials ("Not using credentials of server 'central'"). Every `deploy` step now
  passes `-Dmaven.repository.credentialScope=id`, Maven's own switch back to id-only matching, until a
  setup-java release can write `<repositoryOrigins>` (`mvn-server-repository-origins`, merged upstream
  but not yet released).
- **Statistics count the I/O of a trim start signal.** A write or read made from a trim start
  signal's `release()` on the trim thread changed the buffered count but was left out of
  `getTotalBytesWritten()`, `getMaxObservedBytes()` and `getTotalBytesRead()`, contrary to their
  Javadoc and to `written == read + available`. The guards dated from when `trim()` read and wrote
  through the streams itself; it copies straight from the FIFO now, so every counted byte is user
  I/O. `isTrimRunning` still prevents a nested trim.
- `trim()` with more than 2 GB buffered no longer allocates `new byte[Integer.MAX_VALUE]`, which the
  JVM always rejects ("Requested array size exceeds VM limit"). Allocations are capped at
  `Integer.MAX_VALUE - 8`, the JDK's `SOFT_MAX_ARRAY_LENGTH`.

## [1.2.0] - 2026-05-11

### Added
- Statistics tracking: `getTotalBytesWritten()`, `getTotalBytesRead()`, `getMaxObservedBytes()` — user I/O only, excluding internal trim operations.
- Configurable trim allocation size via `setMaxAllocationSize(long)` / `getMaxAllocationSize()`; trim may produce multiple smaller chunks when `availableBytes > maxAllocationSize`.
- Trim observer signals: `addTrimStartSignal(Semaphore)`, `removeTrimStartSignal(Semaphore)`, `addTrimEndSignal(Semaphore)`, `removeTrimEndSignal(Semaphore)`.
- `isTrimRunning()` volatile flag reflecting active trim execution.
- `decideTrimExecution` pure function with comprehensive table-driven tests.
- `getBufferElementCount()` synchronized method (preferred over legacy `getBufferSize()`).
- JMH throughput benchmark (`StreamBufferThroughputBenchmark`) replacing the prior ad-hoc memory test.
- CI: JARs are now attached to GitHub Releases on tag push.
- CI: GitHub Packages snapshot pre-release updated on every push to `main`.
- CI: unified `publish.yml` with Sonatype Central Portal publishing (replaced OSSRH).
- CI: CodeQL workflow with `security-and-quality` query suite.
- CI: Coveralls and Codecov coverage reporting.
- CI: PIT mutation testing in the report job (100% mutation coverage threshold).
- Claude Code review workflow (`claude-code-review.yml`).
- Dependabot configuration for Maven and GitHub Actions dependencies.

### Changed
- Testing framework migrated from JUnit 4 (`DataProviderRunner`) to JUnit 5 (JUnit Jupiter) with `@Nested` and `@DisplayName` grouping.
- Internal semaphore (`signalModification`) now registered via the public `addSignal` mechanism.
- Listener/callback pattern replaced by signal/slot via external `Semaphore` objects.
- `read()` conditional replaced with `Math.min` to eliminate equivalent mutation.
- All Javadoc comments updated to use HTML entities for operators and Unicode symbols.
- Distribution management migrated from OSSRH to Sonatype Central Publisher Portal.
- GH Actions bumped to latest: `checkout@v6`, `setup-java@v5`, `upload-artifact@v7`, `download-artifact@v8`, `codecov-action@v6`, `codeql-action@v4`.
- Maven plugins updated: JaCoCo 0.8.14, PIT 1.23.0, and others to latest stable.

### Fixed
- Race condition between `trim()` write-back and `close()` — `releaseTrimStartSignals()` moved inside `try-finally`.
- `read(byte[], int, int)` over-read on closed stream — six edge-case tests added.
- Coveralls authentication switched from deprecated token to `GITHUB_TOKEN`.
- JaCoCo re-enabled and JMH run in in-process mode (`-f 0`) to fix CI flakiness.
- CodeQL action bumped from v3 to v4 with explicit workflow permissions.

## [1.1.0] - 2015-02-03

### Added
- `setMaxBufferElements(int)` and `setSafeWrite(boolean)` runtime setters allowing reconfiguration after construction (commit `87cdff1`).

### Changed
- Maven plugins updated to current versions (commit `1fb046f`).
- README and test improvements (commits `3409a44`, `9c467f1`, `d8a8b9e`, `7fe9577`).

## [1.0.1] - 2014-10-31

### Added
- `blockDataAvailable()` method (commit `7a780d5`).

### Changed
- Repository moved to GitHub; version bumped to 1.0.1 (commit `5e3203c`).

## [1.0.0] - 2014-09-17

### Added
- Initial public release of `net.ladenthin:streambuffer` (commit `64e8739`). Project inception year 2014 (per `pom.xml` `<inceptionYear>`).

[Unreleased]: https://github.com/bernardladenthin/streambuffer/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/bernardladenthin/streambuffer/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/bernardladenthin/streambuffer/compare/v1.0.1...v1.1.0
[1.0.1]: https://github.com/bernardladenthin/streambuffer/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/bernardladenthin/streambuffer/releases/tag/v1.0.0
