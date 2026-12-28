<!--
SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>

SPDX-License-Identifier: Apache-2.0
-->

# Verification: what is shown, by what, under which assumptions

Roadmap A16. Every verification result of this repository has one row in the table below. A row
says what property is shown, by which tool, how far the result reaches (bounded or unbounded; a
model, an abstraction, or the code itself), what it assumes, and which job checks it. The READMEs
name the row of each of their claims as `[V<n>]`. `VerificationAssumptionsTest` (in `mvn test`)
fails when a README names a row that does not exist or a row is named nowhere.

The sections after the table list what every row takes for granted (the trusted base), what a
caller must do for the results to apply (the caller contracts), and what no row covers.

## The results

| Id | Property | Tool | Scope | Assumes | CI job (workflow) |
|---|---|---|---|---|---|
| V1 | The 17 static methods of the sequential core (2 validators, 15 pure helpers) meet their full functional contracts | OpenJML 21.0.30 ESC, proved with Z3 and again with cvc5 | the code, every input that meets the methods' JML preconditions (unbounded) | the JML semantics of OpenJML; five preconditions are assumed, not proved, at their call sites, all in instance methods outside the ESC scope: `decideTrimExecution`'s bound on `availableBytes` in `shouldTrim()` (leaving it needs about 4 EiB buffered, `StreamBuffer.jml`), those of `calculateResultingChunks` and `shouldTrimMergeAll` in `trim()`, of `clampToMaxInt` in `available()` and of `decrementAvailableBytesBudget` on the read paths (RAC checks them in the test runs, V2); three of the 15 helpers (`shouldSkipTrimDueToInvalidMaxBufferElements`, `...SmallBuffer`, `...SufficientBuffer`) are called only from the tests, `decideTrimExecution` has their comparisons inline; `code_java_math` where the code relies on wrap-around (2 methods); one assumed contract (`newInvalidOffsetOrLengthToWriteException`); the bundled JDK specs | `openjml-esc` (formal-verification) |
| V2 | Every JML contract (class invariants, the read/write guarantees, the statistics) holds at runtime during the test suite | OpenJML 21.0.30 RAC | the code, the executions of the test suite under `-Pjml-rac` (without the Lincheck, ArchUnit and vmlens tests, the stress loops and jqwik tries scaled down; `pom.xml`) | contracts reference only monotone state, so they hold under concurrency; a violation on a background thread fails its test (`UncaughtExceptionsExtension`, since 2026-11-25; before, such a thread died silently); RAC's runtime classes | `openjml-rac` (formal-verification) |
| V3 | The lock discipline: every access to a `@GuardedBy` field and every call of a `@GuardedBy` method holds its lock on every path; no field is plain without `@GuardedBy`; the README's field table lists every field with its kind | ASM 9.9.1 data flow over the bytecode (`drf/LockDisciplineBytecodeTest`); Error Prone's `GuardedBy` check on the source at compile time | the code's class files, every execution | the class files tested are those shipped (same build); a lock is the object's own field the monitor operand was loaded from on every path; a guarded reference read under the lock is not used after it is released, and no guarded method is called through a supertype (neither is checked) | `test`, `build` (publish) |
| V4 | No data race in the scenarios run (happens-before of the JMM) | vmlens 1.2.28 | the code, the scenarios and their interleavings (one stops at vmlens' limit) | the JDK classes behave as specified | `vmlens` (publish) |
| V5 | Data-race freedom implies sequentially consistent executions, so the interleaving-based results (V6, V7, V8, V4) hold under the Java memory model | the theorem of JLS §17.4.5, machine-checked by Aspinall & Ševčík (TPHOLs 2007) and Lochbihler (TOPLAS 2014) | every execution of a correctly synchronized program | V3 for the lock-guarded fields, the total order of synchronization actions (JLS §17.4.4) for the volatile and atomic ones | none (an argument from V3 and V4) |
| V6 | No deadlock, no lost wake-up, no uncaught exception, and the bytes each reader gets, in the 7 harnesses (a writer and a reader, a racing close, two readers, two record readers, a wait next to a reader, a wait next to a 2-byte write, a trim signal writing back) | Java PathFinder (jpf-core `c517709`, an `AtomicLong` model patch) | the code's bytecode under JPF, every interleaving of the harnesses (bounded) | JPF's models of the JDK classes; the `AtomicLong` patch | `jpf-interleavings` (formal-verification) |
| V7 | The non-blocking subset (`write`, `available`, `close`, `isClosed`) is linearizable; the trim keeps it so | Lincheck 4.0 | the code, the scenarios Lincheck generates | Lincheck's model of the JVM | `test` (publish) |
| V8 | The concurrent outcomes of the jcstress tests are among the allowed ones | jcstress 0.16 | the code on the JVM and hardware it runs on (x86, arm64) | the hardware and JIT of the runner | `test` (quick), `jcstress-default`, `arm64-jcstress-benchmark` (formal-verification) |
| V9 | No virtual thread is pinned inside `StreamBuffer` | JFR `jdk.VirtualThreadPinned` | the code, 64 virtual readers and 4 writers | JDK 24+ (on 21-23 a report only) | `test` (publish), `virtual-threads-jdk21` (formal-verification) |
| V10 | The protocol model (`StreamBuffer.tla`) is safe (`NoEmptyTake`, `Fifo`, `AvailLinearizable`, `RecordsWhole`, `WaitEnoughOrClosed`, `NoWriteAfterEof`, `EofOnlyWhenClosedAndEmpty`) and live (every call returns), also with spurious wake-ups and with threads that call forever; the older code fails with its defects | TLC 2026.12.27 (`check.sh`) | the detailed model, up to 3 readers and a few bytes (bounded) | weak fairness per thread (no lock fairness); finitely many spurious wake-ups for liveness; liveness with a closer (`ASSUME NC >= 1`: every fair run closes the stream); one writer and one closer, two in the `Writers2*`/`Closers2*` models; no trim. The state count of every clean model is part of its expected outcome, and mutants show that `Fifo`, `ReaderOrder` and `AllReadersFinish` can fail (`check.sh`); `NoWriteAfterEof` holds by construction (the write tests `closed` under the lock the close sets it under), its red-before evidence is JPF's `WriteClose` (V6) | `tla-model` (formal-verification) |
| V11 | The safety invariants of the three counter abstractions are inductive, and the detailed model refines them in its bounded configurations | Apalache 0.63.0 and TLC 2026.12.27 (`inductive.sh`) | the abstractions, fixed thread counts with any bytes, sizes, requests, calls and budget of spurious wake-ups | the abstractions' slice of the protocol (README of `src/test/tla`) | `tla-model` (formal-verification) |
| V12 | The safety invariants of the three counter abstractions hold for any number of threads (`StreamBufferCounters.tla` with one writer and one closer, the other two with any numbers of writers and closers) | TLAPS, tlapm `b02ff33` (`proof.sh`) | the abstractions, unbounded | the abstractions build in the current code where their slice does not vary it | `tlaps-proofs` (formal-verification) |
| V13 | The detailed model refines `StreamBufferWait.tla` for any set of readers and any numbers of writers and closers, so the abstraction's safety (its `SafeInv`, under the mapping) carries over; not the detailed model's byte-level `Fifo`, `ReaderOrder` and `RecordsWhole`, and the mapped `RecordsAligned` is about the ghost `toff`, whose meaning (`Len(taken) % ReadLen`) TLC checks (V10). TLC shows that the code before F278 does not refine it (`RefineWaitNoReCheck2`) | TLAPS (`RefineWaitProof.tla`) | the detailed model, any number of readers, writers and closers | the current code's configuration; the refinement is of the specifications without fairness | `tlaps-proofs` (formal-verification) |
| V14 | With a closer, every call of `StreamBufferWait.tla` returns and all finish, for any number of threads | TLAPS (`StreamBufferWaitLiveProof.tla`) | the abstraction, unbounded | weak fairness of `Next`; finitely many spurious wake-ups | `tlaps-proofs` (formal-verification) |
| V15 | With a closer, every call returns although threads call forever, for any number of threads | TLAPS (`StreamBufferWaitForeverLiveProof.tla`) | the abstraction, unbounded | fairness by role (`FairRole`; that it follows from fairness per thread is argued and TLC-checked in bounded models, V10); a finite stream; finitely many spurious wake-ups | `tlaps-proofs` (formal-verification) |
| V16 | The "max 1 permit" release of the external signals (F280) keeps at most one permit and loses no signal | TLC 2026.12.27 (bounded) and TLAPS (any number of signalers) | the model `StreamBufferSignal.tla` | the model of `releaseMaxOnePermit` matches the code (changed together) | `tla-model`, `tlaps-proofs` (formal-verification) |
| V17 | Recorded runs of the code are runs of the model; models of older code, a mutated model, corrupted runs and the runs of a class whose write never signals are rejected | TLC 2026.12.27 (`trace.sh`, `trace-controls.sh`) over the instrumented class (A6) | the code's runs that were recorded (990 locally, 51 in CI, 18 of them with two or three writers or two closers) | the instrumentation logs every access to shared state in order; the trace lock serializes the traced accesses; the writer's and closer's signal is a model step only at the code's lines of it (`SignalAt`, since 2026-11-25: before, a class without the write's signal was accepted in 48 of 51 traces); a budget of 3 spurious wake-ups per trace, under which a lost signal could pass as a spurious wake-up (the class control runs with 0, V19 with none) | `tla-model` (formal-verification) |
| V18 | The functional behaviour of the API (reads, writes, trim, signals, statistics), with mutation testing at 100 % | JUnit 6, jqwik 1.9.3 properties, PIT | the code, the tests | -- | `test`, `report` (PIT) (publish) |
| V19 | Every interleaving of the code that JPF explores, in small scenarios, is a run of the model: the automaton of all their event sequences is accepted word by word by the trace acceptance of A6, without spurious wake-ups (`Spurious = 0`) | JPF (jpf-core `c517709` in CI, `e61e396` for the larger scenarios) with a graph export over the A6-instrumented class; `graphmin.py`; TLC 2026.12.27 in CI, 2026.12.24 for the larger scenarios (`TraceGraph.tla`); `GraphCheck.java` (a subset construction; `graphcheck.py` its reference); `check-graph.sh` | the code's bytecode, every interleaving of 13 scenarios (one writer and one closer, one or two readers of `read()`, records or `waitForAtLeast`, one or two bytes; bounded) | JPF's scheduling points (each shared access and synchronization, one per logged access) and its models of the JDK classes; sequential consistency, which V3/V5 make sufficient; the two Python tools | `jpf-interleavings` (formal-verification), the smallest scenario; the larger ones on a rented machine |

## The runs: which revision a result is for

Every job of `formal-verification.yml` writes a manifest when its checks pass
(`src/test/verification/manifest.sh`) and uploads it as the artifact `manifest-<job>`: the commit
(`GITHUB_SHA`) and run it checked, the rows it covers, the tools with their version and SHA-256,
and its counts (proofs of ESC with each solver, the tests under RAC, the states of each JPF
harness, the TLC models passed, including the two runs of the mutant, the traces accepted and the
controls passed, the Apalache checks, the TLAPS modules and obligations, the jcstress results).
The rows checked by jobs of `publish.yml` (V3, V4, V7, V8 in its quick mode, V9, V18) are tied to
the Publish run of the same commit. ESC and RAC (V1, V2) run on every push to `main` and every pull
request; the other formal jobs
weekly and on dispatch (`arm64-jcstress-benchmark` on dispatch only), so their latest result is the
manifest of the latest scheduled run, not necessarily of the latest commit. A15 (a release gate,
`TODO.md`) would tie each release to its own run.

## The trusted base

What every row takes for granted:

- **The JVM and its JIT, and javac.** The rows on the code (V1-V4, V6-V9, V17-V19) check the source or the
  bytecode javac produced; that the JVM runs that bytecode as the JLS says is assumed.
- **The JDK classes** the buffer builds on: `ReentrantLock`, `Condition` and the AQS behind them,
  `Semaphore`, `ArrayDeque`, `CopyOnWriteArrayList`, `AtomicInteger`, `AtomicLong`. The TLA+ models
  (V10-V16) assume their documented behaviour (a lock is exclusive, `await` releases it,
  `signalAll` wakes every waiter, a spurious wake-up may happen).
- **The tools themselves**, pinned by version, commit or SHA-256 in `formal-verification.yml`: OpenJML
  with Z3 and cvc5, TLC, Apalache, tlapm with its backends (Zenon, Isabelle, the SMT solvers; pinned
  by commit, the SHA-256 of the tarball built from it is recorded in the manifest), JPF.

## The caller contracts

What a caller must do for the results to apply:

- **A written array** is kept without a copy while `safeWrite` is off: changing it afterwards races
  with the readers (README, "Safe Write").
- **The external signals** (`addSignal`, the trim signals) are semaphores with at most one permit
  each; a caller's own `release()` breaks that bound, and an override of `release()` that throws is
  handled but not modelled beyond the throw (README, "Signal/Slot Notifications"; V16).
- **The trim signals** run inside the trim, under `bufferLock`; a signal that writes back to the
  buffer is allowed (JPF `TrimReentrancy`, V6), one that blocks on another thread holding the lock is
  not.

## What no row covers

- `waitForAtLeast` with a timeout (`awaitNanos`) and interrupts: in no model, not traced; only the
  unit tests and jcstress run them.
- The trace acceptance (V17, V19) checks the locks one way: a writer or closer must find
  `bufferLock` and `waitLock` free, but a reader's release in the model may come before the code's;
  a breach of mutual exclusion shows only through the values it changes (V4 covers the races).
- jcstress `Mode.Termination` (V8) checks that the calls return, not what they return.
- Every interleaving (V19) of the 12 scenarios beyond `S1A` was checked 2026-11-24 with the trace
  model before `SignalAt` (which accepts more runs); their run with the current one is open
  (`TODO.md`, A18).
- Trim in the TLA+ models: it keeps the bytes, their order and `availableBytes`, which is why the
  models leave it out; JPF (V6), vmlens (V4) and the tests (V18) cover it.
- Several writers and closers in V19 (one writer, one closer); V10 checks two of each, V13 any
  number, V17 runs with up to three writers and two closers.
- Every interleaving (V19) beyond its 13 scenarios: three readers, two writers or closers, more than
  two bytes are not tried (`src/test/tla/README.md`, A18; the largest, S3N, has 617.9 million JPF
  states).
- Liveness of the detailed model for any number of readers (bounded only, V10), and the instance
  methods' functional contracts beyond runtime checking (V2).
- Infinitely many spurious wake-ups without progress: liveness assumes finitely many (V10, V14,
  V15).

The open work on these is in `TODO.md` ("Open verification items").
