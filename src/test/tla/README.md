<!--
SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>

SPDX-License-Identifier: Apache-2.0
-->

# TLA+ model of the wait/wake-up/close protocol

`StreamBuffer.tla` models how `StreamBuffer` threads write, close, wait for data and read it, and
TLC checks it over every interleaving of a small configuration (TODO roadmap A5). Where the JPF
harnesses run the real bytecode for one fixed scenario, the model states the protocol on its own and
checks safety **and liveness** (every reader eventually returns) for each configuration. It is not
part of the Maven build and never touches the shipped jar.

## What is modeled

- **Threads:** `NW` writers of `Bytes` bytes together in writes of `ChunkLen` bytes (the last one
  shorter), `NC` closers, and the threads in `Readers`. The writers share the bytes: each write
  takes the next ones, so the bytes are numbered in the order the writes commit; a writer that
  finds none left stops. The models have one writer and one closer unless they say otherwise
  ("Several writers and closers"). A reader reads until a call returns -1: `read()` if it is in
  `ByteReaders`, `read(b, 0, ReadLen)` otherwise. A thread in `WaitCallers` calls
  `waitForAtLeast(ReadLen)` once instead and keeps what it returns.
- **State:** the FIFO as a sequence of entries, one per write (`buf`), with the read position in the
  head entry (`pos`, `positionAtCurrentBufferEntry`); `availableBytes` as its own variable (`avail`,
  the count every lock-free reader sees), the bytes written and committed, `streamClosed`, and the
  waiting machinery.
- **Atomicity:** one step is one atomic action; each lock-free volatile read or write is a step of
  its own, and both locks are variables (`bl` for `bufferLock`, `wl` for `waitLock`). A copy under
  `bufferLock` takes one step per FIFO entry (at most the rest of the head entry, one turn of the
  copy loop of `readIntoArray`), so a lock-free reader of `avail` can watch it; a
  writer's signal cannot come between a reader's increment of `waitingReaders` and its check under
  `waitLock`.
- **Code versions**, chosen by constants; the current code is `Protocol = "condition"`,
  `ReCheck`, `AtomicRead`, `CountOnce`, `CheckedReturn`:
  - `Protocol` — `"condition"`: the wait since bug-hunt finding F278 (a `Condition` on `waitLock`
    with `signalAll`, the `waitingReaders` count that lets a write skip the lock while nobody waits);
    `"semaphore"`: the wait before it (a `Semaphore` released only while it has no permit).
  - `ReCheck` — the re-check of `availableBytes` under `bufferLock` before taking bytes (since F278;
    F278 had both causes at once, `ReCheck` separates them).
  - `AtomicRead` — `read(b, off, len)` waits for all `len` bytes and takes them in one lock hold
    (since #212); without it the read took the first byte, released the lock and waited for the rest.
  - `CountOnce` — `availableBytes` lowered once per read after the copy (since F279), not per entry.
  - `CheckedReturn` — `waitForAtLeast`'s waiting branch returns the count it checked (since
    2026-11-12); without it, it read `availableBytes` again for the result.
- **Fairness:** weak for every thread: a thread that can go on all the time eventually does (the
  scheduler runs a runnable thread). No lock fairness: a thread that keeps finding a lock taken may
  never get it, as the JDK's monitor and `ReentrantLock(false)` allow. Until 2026-11-13 the readers
  had strong fairness (fair locks); every model of the current code checks with weak fairness too
  (see "Liveness with threads that call forever").

## Properties

| Property | Kind | Meaning |
|---|---|---|
| `TypeOK` | invariant | every variable in its domain |
| `NoEmptyTake` | invariant | no reader takes from an empty FIFO (`NoSuchElementException`, F278) |
| `Fifo` | invariant | `written = taken \o InFlight \o buf`: nothing lost, nothing twice |
| `AvailLinearizable` | invariant | `availableBytes` is `written − committed`, or that minus the whole read in flight: a lock-free reader sees the count before or after a read, never from the middle of it (F279) |
| `ReaderOrder` | invariant | each reader gets the bytes in the order they were written |
| `RecordsWhole` | invariant | each read returns consecutive bytes, as many as it asked for, fewer only from a closed buffer; with readers of one size, a whole aligned record (#212) |
| `WaitEnoughOrClosed` | invariant | `waitForAtLeast(n)` returns fewer than `n` only for a closed buffer (its JML postcondition) |
| `NoWriteAfterEof` | invariant | no write returns normally after a reader reported the end (F149) |
| `EofOnlyWhenClosedAndEmpty` | invariant | only a closed buffer reports the end, and it stays empty |
| `AllReadersFinish` | liveness | every read and every `waitForAtLeast` call returns, from every wait (no lost wake-up, F278) |
| `EveryCallReturns` | liveness | `StreamBufferForever.tla`: with every thread calling again forever, every call returns |

## Models and results

`check.sh` runs every model and compares it with its **expected** outcome [V10]: the 16 models below
(last run 2026-11-13, TLC v1.7.4, about 90 s), the 8 of "Spurious wake-ups" and its mutant, the 18
of "Liveness with threads that call forever", the 3 of the external signals (F280), the 9 of
"Several writers and closers" and the regression trace `TraceSignalBeforeExit` (A18), 55 in all; 933 s on 16 cores (2026-11-14, next to a tlapm run). The 45 before the last 9 took 361 s on 32
cores (2026-11-13, next to the other checks), 594 s on 4 cores with 32 of them before.
Writes are single bytes unless the row says otherwise:

| Model | Code | Reads | Threads | Expected and found |
|---|---|---|---|---|
| `Condition1` | since F278 | `read()` | 1 | no error, 570 states |
| `Condition2` | since F278 | `read()` | 2 | no error, 11,239 states |
| `Condition3` | since F278 | `read()` | 3 | no error, 199,810 states |
| `Records2` | since F279 | `read(b, 0, 2)`, 4 bytes | 2 | no error, 21,657 states |
| `Semaphore1` | before F278 | `read()` | 1 | no error (one reader was always fine) |
| `Semaphore2` | before F278 | `read()` | 2 | `NoEmptyTake` violated: both readers saw the byte, the second found the FIFO empty under the lock |
| `SemaphoreReCheck2` | semaphore, but with the re-check | `read()` | 2 | deadlock: both readers wait for a permit, the close releases one, the other reader waits forever |
| `ConditionNoReCheck2` | condition, without the re-check | `read()` | 2 | `NoEmptyTake` violated: the re-check is needed with the condition too |
| `RecordsTwoPhase2` | two-phase read, before #212 | `read(b, 0, 2)` | 2 | `RecordsWhole` violated: a reader got `<<1, 3>>`, the same torn record vmlens found |
| `RecordsCountPerEntry2` | count per entry, before F279 | `read(b, 0, 2)` | 2 | `AvailLinearizable` violated: the count dropped by one in the middle of a read |
| `Chunks2` | since F279 | `read(b, 0, 2)`; writes of 3 and 1 bytes | 2 | no error, 14,263 states: records span two entries and end inside one |
| `Mixed2` | since F279 | `read()` and `read(b, 0, 2)`; writes of 2 and 1 bytes | 2 | no error, 12,749 states |
| `WaitAndRead2` | since F279 | `waitForAtLeast(2)` and `read()`; 1 byte | 2 | no error, 1,796 states (the JPF `WaitAndRead` scenario, liveness included) |
| `SemaphoreWaitAndRead2` | before F278 | `waitForAtLeast(2)` and `read()`; 1 byte | 2 | deadlock: the wait took the only permit, the reader waits forever (F278) |
| `WaitSnapshot2` | before `CheckedReturn` | `waitForAtLeast(2)` and `read()`; one 2-byte write | 2 | `WaitEnoughOrClosed` violated: the wait saw 2 bytes under `waitLock`, the reader took one, the wait returned 1 on an open buffer |
| `WaitChecked2` | current | the same | 2 | no error, 2,432 states |

`WaitSnapshot2` found a real defect (2026-11-11): the waiting branch of `waitForAtLeast` read
`availableBytes` a second time for its result, after the loop condition had seen enough bytes, so
`waitForAtLeast(2)` could return 1 on an open buffer, against its own JML postcondition. The JPF
harness `WaitSnapshot.jpf` confirmed it on the bytecode (`src/test/jpf/README.md`); since the fix
(`CheckedReturn`) the call returns the checked count, as its fast path did.

A mutation check on 2026-11-11 (not committed): with `waitingReaders` never counted, every signal is
skipped and TLC reports a deadlock in `Condition2`, `Records2`, `Chunks2`, `Mixed2` and
`WaitAndRead2`, so the model does check the skip of the wait lock that the count allows. Probe
invariants that must fail (not committed) confirm the new models reach their cases: a partly read
head entry, a copy across two entries, completed reads of both sizes, `waitForAtLeast` parked and
returning through the waiting branch. Moving the FIFO from bytes to entries left the state counts of
the clean single-byte models unchanged.

### Spurious wake-ups

`Condition.await()` may return without a signal (its Javadoc allows it); the code tests again in
its loop. The model has the step: `SpuriousWake(r)` turns a parked reader into a woken one, as a
signal would, and uses one of a ghost budget `spurious`, which starts at the constant `Spurious`.

- **A budget, not an unbounded step.** Safety for every `Spurious` covers every run, since a finite
  prefix has finitely many wake-ups. Liveness assumes finitely many: wake-ups that come forever
  without progress are no defect of the code.
- **Not under fairness.** The step is not part of `ReaderStep`, so the fairness per thread never
  forces it; a forced wake-up would hide a lost one in the liveness checks. The one exception is
  harmless: `StreamBufferWaitLive.tla` assumes weak fairness of all of `Next`, which now includes
  the step, but its proof shows a protocol step enabled in every state before all are done
  (`EnabledLive`, from the witness actions alone), so no lost wake-up can hide behind a forced one.
- **Every other step keeps the budget** (`WriterStep`, `CloserStep`, `ReaderStep`), so the
  fairness conditions and their `ENABLED` are as before.
- The models above run with `Spurious = 0`, and their state counts are unchanged. These run with 2:

| Model | Reads | Threads | Expected and found |
|---|---|---|---|
| `SpuriousCondition2` | `read()` | 2 | no error, 34,736 states |
| `SpuriousCondition3` | `read()` | 3 | no error, 627,231 states |
| `SpuriousMixed2` | `read()` and `read(b, 0, 2)` | 2 | no error, 39,248 states |
| `SpuriousWaitAndRead2` | `waitForAtLeast(2)` and `read()`; 1 byte | 2 | no error, 5,673 states |
| `SpuriousWaitChecked2` | the same; one 2-byte write | 2 | no error, 7,673 states |
| `SpuriousReached2` | as `SpuriousCondition2`, probe `NoSpuriousWake` | 2 | violated: a spurious wake-up happens |
| `WaitAlone1` | `waitForAtLeast(2)` alone; one 2-byte write | 1 | no error, 105 states |
| `SpuriousWaitAlone1` | the same with the budget | 1 | no error, 263 states |

**The negative control** (`check.sh`, on a copy of the model): a mutant whose woken thread skips
the test of its loop (`ReaderWaitLock` goes to `wret` instead of `test`). Next to a lone
`waitForAtLeast(2)` every signal wakes it to enough bytes or a closed buffer. So the mutant checks
clean in `WaitAlone1` and violates `WaitEnoughOrClosed` in `SpuriousWaitAlone1`: it returns 0 on an
open buffer. The step reaches what the test is for. Next to a `read()` reader the mutant fails
without spurious wake-ups too (a signal wakes the waiter, the reader takes a byte before its test),
so that configuration would not tell the two apart.

The abstraction `StreamBufferWait.tla` has the same step and budget, and so do its proofs (below):
`Pot` and the measure of the forever proof count the budget, which pays for the rank a wake-up
gives the thread. The trace validation lets a parked reader wake spuriously within a budget
(below).

### Several writers and closers

`NW` writers and `NC` closers (A6 follow-up, 2026-11-14), each with its own steps and weak fairness.
The writers share the bytes `1..Bytes`: a write takes the next `ChunkLen` of them under `bufferLock`,
so `written` is the order of the commits and `Fifo`, `ReaderOrder` and `RecordsWhole` keep their
meaning; a writer that finds none left stops, as in the abstractions. Every model above has `NW = 1`
and `NC = 1`, with the same outcome and, where it checks clean, the same state count as before (a
model that finds a violation stops at a count that depends on the order of TLC's workers). The
current code with two:

| Model | Reads | Threads | Writers, closers | Expected and found |
|---|---|---|---|---|
| `Writers2Condition2` | `read()`; 2 bytes | 2 | 2, 1 | no error, 57,755 states |
| `Closers2Condition2` | `read()`; 2 bytes | 2 | 1, 2 | no error, 48,127 states |
| `Writers2Records2` | `read(b, 0, 2)`; 4 bytes (a record of the bytes of two writers) | 2 | 2, 1 | no error, 102,307 states |
| `Writers2Mixed2` | `read()` and `read(b, 0, 2)`; writes of 2 and 1 bytes | 2 | 2, 2 | no error, 289,109 states |
| `Writers2WaitChecked2` | `waitForAtLeast(2)` and `read(b, 0, 2)`; one 2-byte write | 2 | 2, 2 | no error, 52,412 states |
| `Writers2WaitAndRead2` | `waitForAtLeast(2)` and `read()`; 1 byte | 2 | 2, 1 | no error, 8,282 states |
| `ForeverWriters2Mixed2` | as `Writers2Mixed2`, every thread calling again forever (`EveryCallReturns`) | 2 | 2, 2 | no error, 402,669 states |
| `Writers2Reached2` | as `Writers2Condition2`, probe `NoTwoWritersSignalling` | 2 | 2, 1 | violated: two writers signal at once |
| `Closers2Reached2` | as `Closers2Condition2`, probe `NoTwoClosersSignalling` | 2 | 1, 2 | violated: two closers signal at once |

The probes show that the writers and the closers do interleave in the `Condition2` constants, so
those clean results are not vacuous; `Writers2WaitAndRead2` and `Writers2WaitChecked2` commit one
write only (the second writer finds no bytes left or the stream closed). The models of older code keep one writer and one closer: their defects need no second
one. TLC checks the refinement of `StreamBufferWait.tla` and `StreamBufferRecords.tla` with two
writers and two closers too (`inductive.sh`), and `RefineWaitProof.tla` proves it for any numbers
(below).

## Unbounded safety: inductive invariants (roadmap A13)

TLC checks fixed constants, up to 3 readers and a few bytes. Counter abstractions with inductive
invariants remove those bounds. The most general one, `StreamBufferWait.tla`, has every thread make
any number of calls, each a `read(b, 0, K[r])` or a `waitForAtLeast(M[r])`, next to any numbers of
writers and closers; its liveness is proved too.

- **Apalache v0.63.0** (`inductive.sh`) [V11]: fixed thread counts, with bytes, read sizes, requests and
  the budget of calls symbolic.
- **TLAPS** (`proof.sh`) [V12]: any number of threads, writers and closers.
- **TLC refinement checks** tie each abstraction to the detailed model; for `StreamBufferWait.tla`
  a TLAPS proof does so for any number of readers, writers and closers (`RefineWaitProof.tla`, in
  `proof.sh`) [V13].

**What this does and does not show.** The unbounded results hold for the abstractions, and the
safety results carry over to `StreamBuffer.tla` with the current code: `RefineWaitProof.tla` proves
with TLAPS that it refines `StreamBufferWait.tla` for **any** set of readers and any numbers of
writers and closers (see "The refinement" below). The liveness does not carry over: the refinement is of the specifications without
fairness, and weak fairness of the abstraction's `Next` does not follow from the detailed model's
fairness by this proof, so the detailed model's liveness rests on TLC's bounded checks. For
`StreamBufferCounters.tla` and `StreamBufferRecords.tla` the link is TLC's refinement check of the
bounded configurations (2 and 3 readers, up to 4 bytes); `StreamBufferWait.tla` covers what they
check about the current code, except the alignment of records, which it states only while every
read size is the record size.

The abstractions build in the current code where the slice does not vary it: the count lowered once
per read (F279), and the re-check everywhere but in the `read()` abstraction. `AvailLinearizable` is
therefore true by construction there, and the F279 defect is only shown by the bounded model
`RecordsCountPerEntry2`.

| Abstraction | Slice | Apalache (fixed N) | TLAPS (any N) | Refinement (TLC) | Older code reaches a violation |
|---|---|---|---|---|---|
| `StreamBufferCounters.tla` | `read()`, single-byte writes | N = 2, 3, 4, 8, 12; any bytes (`IndInv`) | `SafeInv`, 375 obligations | `Condition2`, `Condition3` | the empty take without the re-check (F278), 10 steps |
| `StreamBufferRecords.tla` | `read(b, 0, K)`, several writers and closers, any chunking | 2, 3, 4 readers with 2 writers and 2 closers, 2 readers with 3 and 3; any K and bytes (`SafeModInv`) | `SafeInv`, any readers, writers and closers, 572 obligations | `Records2`, `Chunks2` | a torn record with the two-phase read (#212), 6 steps |
| `StreamBufferWait.tla` | every thread any number of calls, each `read(b, 0, K[r])` (`K[r] = 1` is `read()`) or `waitForAtLeast(M[r])`; several writers and closers, any chunking | 2, 3, 4 threads with 2 writers and 2 closers, 2 threads with 3 and 3; any read sizes, requests, bytes and calls (`SafeModInv`) | `SafeInv`, any threads, writers and closers, with spurious wake-ups, 709 obligations | TLAPS for any number of readers, writers and closers (`RefineWaitProof.tla` and its four parts, 3,360 obligations, spurious wake-ups included); TLC in all seven configurations of the current code (`Condition2`, `Condition3`, `Records2`, `Chunks2`, `Mixed2`, `WaitAndRead2`, `WaitChecked2`), two with spurious wake-ups (`SpuriousWaitChecked2`, `SpuriousMixed2`) and two with two writers and two closers (`Writers2Mixed2`, `Writers2WaitChecked2`) | `waitForAtLeast(M[r]) < M[r]` on an open buffer before `CheckedReturn`, 11 steps |
| `StreamBufferWaitForeverLive.tla` | liveness with threads that call forever: with a closer, every call returns | TLC (`WaitForever*`, below) | `SpecRole => EveryCallReturns`, any threads, writers and closers, any budget of spurious wake-ups: 657 + 1,585 obligations | as `StreamBufferWait.tla` | with an endless writer and no close a reader starves, also with fair locks |
| `StreamBufferWaitLive.tla` | liveness of `StreamBufferWait.tla`: with a closer, every call returns and all finish | 2 threads with 2 writers and 1 closer, 3 with 2 and 2: `LiveInv` inductive, `Pot` goes down with every step, a step until all are done | `FairSpec => <>AllDone`, any threads, writers and closers, any budget of spurious wake-ups: 704 + 627 + 1,211 obligations | as `StreamBufferWait.tla` | without `ClosedNoPark` a state of `SafeInv` has no step |

**The abstractions.** The writer writes the bytes 1, 2, ... in order, and the FIFO hands them out
in order, so the byte sequences reduce to counts:
- `w` written, `t` committed, `hold[r]` copied in the current hold of `bufferLock`;
- for records (and the record readers next to the waiters), also `left[r]` (bytes still to copy)
  and the ghost `off`.

The records and wait abstractions have NW writers sharing the budget of `Bytes` bytes; a writer
that finds it used up is done. They have NC closers: `close()` sets `streamClosed` under
`bufferLock` and signals, and a second close does the same again. With `K = 1` the records
abstraction is the `read()` protocol, so `read()` with several writers and closers is covered
there; `StreamBufferCounters.tla` keeps one writer and one closer (its mapping,
`RefineCounters.tla`, assumes `NW = NC = 1`).

In `StreamBufferWait.tla` the threads are a constant set `Threads`, each with a read size `K[r]`
and a request `M[r]` of its own. A thread chooses, for every call anew, a read or a wait
(`op[r]`); when a call returns it makes the next one or stops. The threads share a budget of
`Calls0` further calls, which goes down by at least one per call (by any amount at a stop), so
every finite program fits: a reader that reads until -1 needs at most one call per byte and one
more. The refinement maps the budget to the bytes not yet taken plus one per thread not done.

Two simplifications, both weaker than the detailed model, so they over-approximate it:
- **Chunks:** a write puts 1 to the remaining bytes into one entry, and a copy step takes 1 to the
  bytes still to copy. This covers every chunking, and trim, which only merges entries.
- **Signals:** without a parked reader a signal does nothing and needs no lock, since the code
  skips it then. The records and wait abstractions have no `waitingReaders` count at all.

The bounded TLC models above show that each older code version fails.

**The invariants.** `SafeInv` is the safety properties plus what makes them inductive, each part
a named conjunct:
- **Safety properties:** `NoEmptyTake`, `AvailLinearizable`, `NoWriteAfterEof`,
  `EofOnlyWhenClosedAndEmpty`; `RecordsAligned` for records, `WaitEnoughOrClosed` for
  `waitForAtLeast` (what a thread's last wait returned), and in `StreamBufferWait.tla` also
  `WholeRead` (a read takes `K[r]` bytes, fewer only from a closed buffer).
- **Calls:** a wait never takes `bufferLock`, a read never returns through the waiting branch
  (`OpStates`).
- **Closers:** the buffer is closed once some closer has passed its close (`CloserInv`).
- **`bufferLock`:** held exactly by the thread deciding, copying or finishing.
- **Bytes in flight:** they are buffered (`BufNonNeg`), and a copy has the bytes it still copies.
- **Waiting:** `waitLock` and `parked` match the thread states.
- **End of stream:** a reader that sees it saw the buffer closed and empty, and no write follows a
  close.
- **Records:** `WholeRead` (each read takes a whole record, fewer only from a closed buffer) and
  `hold + left <= K`.

`IndInv` (in `read()`) adds the `waitingReaders` count. That count only decides whether a signal is
skipped, which is liveness, so `SafeInv` is inductive without it. That is the form the TLAPS proofs
use.

For records, `RecordsAligned` says that up to the close every commit is a whole record. It is stated
on the ghost `off` (the committed count modulo K), which advances linearly: `off + hold`, less K once
a record is full. The provers do not handle `%` with a symbolic divisor. That `off = t % K` is
checked by Apalache (`SafeModInv`, N up to 4) and by the refinement: the detailed model keeps the
same ghost (`toff`, advanced the same way, `off <- toff`), and its `TypeOK` says
`toff = Len(taken) % ReadLen`, which TLC checks in every model; not by TLAPS. In `StreamBufferWait.tla` the ghost counts modulo `RecLen`, and `RecordsAligned`
speaks only when every read size is `RecLen` (`Uniform`); `off = t % RecLen` holds while every read
size is at most `RecLen`, as in the detailed model (`RecLen <- ReadLen`).

**An Apalache pitfall: ranges that can be empty.** Apalache 0.63.0 rewrites a skolemizable
`\E c \in a..b : P` to a fresh constant `c` and asserts `a <= c` and `c <= b` as **global** facts
(`QuantRule.skolemExistsInRange`), not as part of the formula. When the range depends on the state
and is empty in some state, every execution through that state becomes unsatisfiable, even one that
takes another action there. The search then misses violations, and an inductive step skips
pre-states. With `\E c \in 1..(Bytes - w)` the step never saw `w = Bytes`. With
`\E k \in 1..left[r]` it never saw a state where no reader copies, since some thread then had to
have `left[r] >= 1`. The abstractions therefore use ranges that are never empty and filter inside:
`\E c \in 1..Bytes : c <= Bytes - w /\ ...` and `\E k \in 0..left[r] : k >= 1 /\ ...` (equivalent,
since `w` and `left[r]` are naturals), and `\E n \in 0..calls` for the budget. `inductive.sh` fails
on any other existential over a range. A range behind an operator is not safe either: with `NC = 0`
(`Closers == 1..NC` empty) the deadlock check `NoDeadlock` reported no error, although states with
every thread parked satisfy its init (a check of `FALSE` finds them). Negating
`\A c \in Closers : ...` in `AllDone` gives an existential over that empty range, the likely cause.
`inductive.sh` therefore also fails on a constant init without a writer or a closer. The
known-issues page of Apalache lists non-constant ranges as an encoding that fails with an error;
this path fails silently. Reported with a 15-line reproduction as
[apalache#3503](https://github.com/apalache-mc/apalache/issues/3503) (TODO.md, A13).

**Negative controls.** Each older code version reaches a violation of the **safety property
itself** in a bounded Apalache search from `Init`, with the symbolic constants left free. The steps
are in the table above. In the TLAPS proofs, assuming the older code makes obligations fail: without
the re-check, `Safety'` and `BufLock'` in `ReaderDecide`; with the two-phase read, `WholeRead'` and
`CurZero'`; without `CheckedReturn`, `OpStates'` in `ThreadTest` (the last two checked again
2026-11-12, with several closers and the calls abstraction). Those failures are in helper
conjuncts that encode the fix, which is why the bounded searches are the evidence. A wrong mapping
makes a refinement check fail (`avail + 1`, or `eof` left unmapped).

**Liveness** (`StreamBufferWaitLive.tla`, proof `StreamBufferWaitLiveProof.tla`). The theorem
`Liveness == FairSpec => <>AllDone` [V14]: with at least one closer and finitely many threads, every
behaviour of `StreamBufferWait.tla` with weak fairness of `Next` ends with every call returned and
every thread, writer and closer done. Weak fairness of `Next` as a whole only says that the system
does not halt while a step is possible; it assumes no fairness per thread or lock. The argument:
- **`Pot` goes down with every step.** `Pot` is a natural number: the bytes to write and to commit,
  the bytes buffered, the calls left, the spurious wake-ups still to come (10 each), and a rank
  per thread (at most 12), writer and closer. Each loop of the protocol is paid for: a wake-up by
  the signal that caused it or by the budget of spurious wake-ups (the rank of the woken thread
  rises from 1 to 7), a failed re-check under `bufferLock` by the commit that took the bytes, the
  next call by the budget of calls. The thread part is
  the sum of 12 layers, layer k the number of threads of rank at least k, so the proof needs no sum
  over the threads, only cardinalities (`StreamBufferCountLemmas.tla`).
- **A step is possible until all are done** (`StreamBufferWaitEnabled.tla`). A lock holder can always
  go on, and no thread is parked once a closer is done (`ClosedNoPark`): that closer woke every
  parked thread after the close, and a thread that checks after the close does not park. For each
  kind of step a deterministic witness action shows `ENABLED <<Next>>_vars` (`ENABLEDrules`).
- **An induction over `Pot`** (WF1 and `NatInduction`, as in tlapm's `SimpleEventuallyInt`).

Apalache checks the same parts for fixed thread counts (`inductive.sh`). Its negative controls: a
potential that pays a call with too little, or leaves out the buffered bytes, does not go down
(checked once, 2026-11-12); without `ClosedNoPark`, a state of `SafeInv` with a closer done and
the threads parked has no step (in `inductive.sh`).

**The refinement** (`RefineWaitProof.tla`). Every step of `StreamBuffer.tla` keeps a detailed
invariant `DInv` and is a step of `StreamBufferWait.tla` under the mapping of `RefineWait.tla`, or
a stuttering step; with `Init` mapped to `Init`, `Spec => W!CSpec` for any finite set of readers
and any numbers of writers and closers (writer i is the abstraction's writer i, closer c its closer
c; 3,360 obligations, tlapm, 2026-12-24, with the finally block of the wait as a step of its own).
The proof is in five modules, `RefineWaitBase.tla` (definitions and shared lemmas),
`RefineWaitWriters.tla`, `RefineWaitReadersA.tla`, `RefineWaitReadersB.tla` (a lemma per step) and
`RefineWaitProof.tla`: tlapm keeps memory for every obligation of the module it proves, and since
`342a744` it was killed at over 8 GB with all of them in one; the largest part takes 5.1 GB.
The abstraction's own invariant holds in the mapped state (the instantiated `StepSafe`) and gives
what the detailed one lacks, such as a copying reader having its bytes buffered. `DInv` needs no
sum over the FIFO: the writers write the bytes 1, 2, ... in commit order, so it describes each entry by
its first byte and its length: the next entry starts where one ends, the last ends at `nextByte`,
and the head starts, past `pos`, with the byte after those committed and in flight.
`waitingReaders` is the number of threads between the increment and the finally block of the wait
(`WaitPcs`, the threads in the finally block included), so a
skipped signal (`waitingReaders = 0`) has nobody to wake; that is what maps `sigread` to `siglock`.
A writer at `write` may find the bytes all taken by the others; it stops then, and so does the
abstraction's writer, since the abstraction's `w` is `Len(written)`.
Two changes to `StreamBuffer.tla` make the proof possible, both without new states: `Flat` is a
recursive function instead of a RECURSIVE operator, which tlapm cannot parse, and the ghost `toff`
replaces `Len(taken) % ReadLen` in the mapping, since tlapm proves nothing about `%` with a symbolic
divisor (not even `(a + R) % R = a % R`). Negative control (2026-11-12, again 2026-11-14 with several writers and closers): with `LEMMA Bad == FALSE`
added, exactly that obligation fails, so the assumptions are consistent; a wrong mapping (`avail + 1`)
makes TLC's refinement check fail.

**Found on the way** (2026-11-12, not committed): Apalache's counterexamples to induction named the
missing conjuncts. These were `Buffered >= 0`, that a reader in `reread` saw the stream closed, and
for records the bound `hold + left <= K`. The record proof needed an explicit `PICK` of the copy's
byte count. The negative control of `waitForAtLeast` next to record readers stayed clean in
Apalache at every length while TLC found the violation; narrowing it down led to the range pitfall
above. With the ranges made non-empty, the torn record is found in 6 steps instead of 8.

**Limits of A13:**
- **Liveness of the detailed model** for any number of readers is not shown; the proof is about
  the abstraction (above), TLC checks the detailed model's liveness in its bounded configurations.
  The abstraction has no finally step of the wait, so that a signaller waiting for the
  `waitLock` of a thread in its finally block goes on is TLC's alone (V10).
- **Liveness with threads that call forever** is in its own section below: with a finite stream
  and a closer every call returns without lock fairness; with an endless writer a reader can
  starve.
- **Inherited from `StreamBuffer.tla`:**
  - Until 2026-11 a reader's read of `availableBytes` and then of `streamClosed` (the fast path of
    `waitForAtLeast` and the loop of `awaitAtLeast`) was one step, where Java reads them one after
    the other. The A18 graph check found it (`S6A`, below): a write and a close between the two
    reads give runs of the code the model did not have. Both reads are steps of their own since
    (`fastclosed`, `waitclosed`, in the detailed model and in the three abstractions).
  - Until 2026-11 the finally block of `awaitAtLeast` (`waitingReaders.decrementAndGet()`,
    `waitLock.unlock()`) was one step with the return: the model lowered the count where the code
    still counts the thread. A18 found a word (`S6A`) the model accepted only with a spurious
    wake-up: a writer reads the count 1 between a waiter's check and its finally block, and its
    signal wakes a reader that parked after; the model had the signal skipped (the trace
    acceptance allowed a lower count) and woke the reader spuriously. The finally block is a step
    of its own since (`ReaderWaitExit`, the pcs `wexit`, `wexitlock`, `wexitret0`; in
    `StreamBufferCounters.tla` too, which counts `waitingReaders`), the trace acceptance checks
    the count exactly, and the word is accepted without a spurious wake-up
    (`TraceSignalBeforeExit`, `check.sh`). `StreamBufferWait.tla` and `StreamBufferRecords.tla`,
    which have no count, see a thread in the finally block where it goes next and `waitLock` free
    (`MapPc`, `MapWl` in `RefineWait.tla`, `RefineRecords.tla`, `RefineWaitProof.tla`).
  - Spurious wake-ups of `await` are modelled with a finite budget ("Spurious wake-ups" above):
    safety holds for any budget, liveness assumes finitely many.
- **The refinement proof is for the current code** (`Protocol = "condition"` and the four fixes on),
  the configuration the abstractions model; the older code is shown failing by the bounded models.
- **The proofs** run every step as `OBVIOUS` under one large `USE DEF`, with `--stretch 3`. On a
  slower machine an obligation may time out. The obligation counts drift with prover versions.
- **tlapm 1.6.0-pre quirks** the liveness proof works around: its SMT backend proves linear
  arithmetic over cardinalities only when each term has a type fact of its own, and fails when
  unrelated facts are added (`BY ONLY` with the type facts, or a split into halves of 5 layers);
  it finds no witness for `ENABLED` of an action with an `IF` on the formula level (one witness
  action per branch); and expanding `ENABLED` in a context that extends `StreamBufferWaitLive.tla`
  crashes it (an assertion in `e_substitutive.ml`), so `StreamBufferWaitEnabled.tla` extends only
  the safety proof. Since tlapm `342a744` the step from `A => B` to `ENABLED A => ENABLED B` needs
  `ENABLEDrules` (`ENABLEDaxioms` until then), and tlapm refuses it when the proof of `A => B`
  cites a lemma about actions: each such step starts with `SUFFICES ASSUME A PROVE B`.
  And under a bounded declaration (`ASSUME NEW n \in Nat`) it takes no step as valid in every state,
  so `PTL` misses its premises (upstream's soundness fixes of 2026-12-01): the temporal steps declare
  `NEW n, n \in Nat`.
- **CI:** tlapm has no tagged 1.6 release, and the rolling 1.6.0-pre asset is replaced with every
  tlapm commit, so a checksum pin would break. The scheduled job `tlaps-proofs` therefore builds tlapm
  from the pinned commit `7f1d135` (2026-12-29; it differs from `342a744`, with which the numbers
  here were measured, in tlapm's own tests and in one case of its expression printer that ended
  tlapm before (tlapm#396); OCaml 5.5.2, the version tlapm's own CI builds it with; opam, dune, `make release`, which also runs tlapm's own release
  checks) and caches the tarball. Measured on 4 cores (2026-11-12, the job's steps replayed as a
  user without the cache): build about 10 min including the Isabelle download, `proof.sh` 622-1042 s
  in five runs for the three safety proofs, all obligations proved. With the liveness proof
  (2026-11-12, 4 cores, the other cores busy with `inductive.sh`): `proof.sh` 1098 s, all six
  modules proved; `inductive.sh` about 20 min, which is why `tla-model` has 60 min now. With the
  refinement proof: `proof.sh` 2114 s, all seven modules proved. With the forever liveness proof
  (2026-11-13, 4 cores of a local machine): 2866 s, all nine modules (the F280 signal proof, added after, takes seconds), so `tlaps-proofs` has
  120 min. tlapm can
  leave backend provers running after it ends, which slowed the next module into timeouts, so
  `proof.sh` runs each tlapm in a process group of its own and kills it afterwards; the ENABLED
  steps run with `--stretch 12`. The 1.6.0-pre asset of that commit had SHA-256
  `69f4850885ec9bbdb99c2e0947d945d2defccc0a26aef2d66ee73500188a37a7`. The times above are those
  of `ff40755` (2026-11-10, Z3 4.8.9), the pin until 2026-12-24. `342a744` brings Z3 5.4.1, which
  needs glibc 2.39 (Ubuntu 24.04), and found no proof for a few large steps within the time limit;
  they are split into smaller ones with the types of the terms first.

## Liveness with threads that call forever (A13 follow-up)

The liveness of A13 needs finite programs: every thread makes finitely many calls. The open
question was a thread that calls forever. The guess was that the others then progress only with
fair locks, which the JDK does not promise. That guess was wrong in both directions:

- **A finite stream with a closer.** Every call of every thread returns, although threads call
  forever. That needs fair scheduling only: weak fairness per thread, writer and closer. It needs no
  lock fairness. TLC checks it in bounded models of the abstraction and of the detailed model, and
  TLAPS proves it for the abstraction, for any number of threads, writers and closers, under the
  fairness by role, which follows from that (see "Limits" below).
- **An endless writer and no close.** A reader can starve even when every thread step is strongly
  fair. The starving reader gets `bufferLock` every round and finds the bytes gone: the other
  reader committed them first. The bytes go to whoever commits first, so a fair lock would not
  help. Nothing in the contract promises otherwise; it supports several readers without fairness
  (F278).
- **The detailed model** needs weak fairness for its readers only. Its `Fairness` has been weak
  since 2026-11-13 (it was strong before); every model of the current code checks with it.

**Calls forever, without changing the models.** `StreamBufferWaitForever.tla` extends
`StreamBufferWait.tla` with a ghost step `Refill`, which tops up the budget of calls whenever it is
used up. Every run in which threads call forever is a run of it, with a `Refill` whenever the budget is
used up.
It also has runs in which threads stop, which only adds behaviours: what holds for all its fair
runs holds for the forever runs. So the safety, refinement and liveness proofs of
`StreamBufferWait.tla` stay as they are. `StreamBufferForever.tla` does the same for the detailed
model: a thread that is done calls again (`Restart`), so a reader reads again after -1 and a
`waitForAtLeast` caller waits again. The property `EveryCallReturns`: each thread returns again and
again, or it stopped. A failed re-check under `bufferLock` goes back to `start` too, but is no
return.

**The endless writer.** A ghost step `Shift` lowers `w` and `t` together. The code sees only
their difference (`availableBytes` and the buffered bytes), so with `Shift` the writer writes
forever in a finite state space, with its backlog bounded by `Bytes` (a subset of its runs, enough
for a counterexample).

**Models** (`check.sh`, 2026-11-13, TLC v1.7.4, the sizes CI runs):

| Model | Module | Threads | Expected and found |
|---|---|---|---|
| `WaitForever2` | `StreamBufferWaitForever` | `read()`, `read(b, 0, 2)` and `waitForAtLeast(2)` calls, 3 bytes, 1 writer, 1 closer | every call returns, 364,866 states |
| `WaitForever3` | same | 3 threads, 1 byte | every call returns, 838,813 states |
| `WaitForever2W2` | same | 2 threads, 2 bytes, 2 writers, 1 closer | every call returns, 588,720 states |
| `WaitForeverSpurious2` | same | as `WaitForever2`, up to two spurious wake-ups | every call returns, 1,103,018 states |
| `WaitForeverNextOnly2` | same | as `WaitForever2`, fairness for `Next` only | violated: thread 2 is never scheduled again while thread 1 calls forever |
| `WaitForeverNoClose2` | same | as `WaitForever2`, no closer | violated: the record reader waits forever for its second byte |
| `WaitForeverRuns2` | same | as `WaitForever2`, probe `AllStop` | violated: fair runs in which the threads call forever exist |
| `WaitForeverStarve2` | same | 2 threads, each call a `read()` or a `waitForAtLeast(2)`, an endless writer, no close, every thread step strongly fair | violated: the starvation lasso above (the starving thread's call is a `read()`) |
| `WaitForeverMeasure2` | `StreamBufferWaitForeverLive` | as `WaitForever2` | the step property of the proof's measure, and fairness per thread implies fairness by role |
| `WaitForeverMeasureSpurious2` | same | as `WaitForeverSpurious2` | the step property of the measure (a wake-up lowers it by its budget); without the budget in the measure it is violated (checked by hand, not committed). `FairRole` stays in `WaitForeverMeasure2`: a spurious wake-up takes no lock and is no step of a role |
| `WaitForeverRole2` | same | as `WaitForever2`, fairness by role | every call returns |
| `ForeverWaitAndRead2`, `ForeverWaitChecked2`, `ForeverMixed2`, `ForeverRecords2`, `ForeverChunks2`, `ForeverCondition3` | `StreamBufferForever` | the models of the current code, every thread calling again forever | every call returns; 3,038 to 294,862 states |
| `ForeverNextOnlyWaitAndRead2` | same | fairness for `Next` only | violated |

Locally, larger models check as well: 3 threads with 2 bytes (5,377,658 states, 13 min) and 2
writers with 2 closers and 3 bytes (6,138,012 states, 11 min).

**The proof for any number of threads** (`StreamBufferWaitForeverLiveProof.tla`, in `proof.sh`).
The theorem `ForeverLiveness == SpecRole => EveryCallReturns` [V15], with at least one closer and
finitely many threads, writers and closers.

- **Fairness by role** (`FairRole`, `StreamBufferWaitForeverLive.tla`). Weak fairness for the
  thread r itself, for the holder of `bufferLock`, for the holder of `waitLock`, for a signaling
  writer or closer, and for a closing closer. Each follows from the weak fairness per thread of
  `FairProc`: a holder stays the holder while its step is possible (only its own step releases
  the lock), and a closer at `close` or a signaler at `siglock` stays enabled while the lock it
  needs is free. TLC checks `FairProc => FairRole` in `WaitForeverMeasure2`; the proof assumes
  `FairRole`, because tlapm cannot derive it for a symbolic set of threads.
- **A measure per thread r**, a natural number. Every step but a return of r keeps it or lowers it,
  and a step that keeps it moves neither r nor a lock holder nor a writer or closer. Its parts, each
  weighted to pay for the largest rise of the parts below it:
  1. what writers, closers and commits still have to do, and the spurious wake-ups still to come
     (each pays for the rank the waking gives);
  2. the bytes a copy can still take;
  3. the threads at `bufferLock` whose re-check fails (stale since a commit);
  4. a stage per thread, the same on the cycles of returns that take no lock (a fast-path return,
     -1, the closed branch), lower with every lock taken; a wait that will not park ranks above one
     that will;
  5. r's position in its call.
- **In every state in which r has not stopped, some fair step lowers the measure:** r's own step;
  the holder of the lock r waits for; for a parked r, a signaler while `waitLock` is free, else the
  holder of `waitLock`, else a closer at `close` or the holder of `bufferLock`. A closer is at
  `close` there, since a parked thread means no closer is done (`ClosedNoPark`).
- **The measure is bounded by a constant**, so one induction over it (WF1 for each case,
  `NatInduction`) gives the property from every state.

Obligations: `StreamBufferWaitForeverEnabled.tla` 657 (the role actions are enabled where the
proof needs them), `StreamBufferWaitForeverLiveProof.tla` 1,585 (with the two reads of the
wait as steps of their own; tlapm `342a744`, 2026-12-24). Negative controls (2026-11-13,
not committed); each makes exactly the obligation fail that it should:

- a lemma `FALSE` added: only that one fails, so no backend derives `FALSE` from the
  assumptions;
- the weight of the first part too small (20 · threads + 1 instead of 30 · threads + 10, changed
  everywhere the proof names it): the arithmetic that pays for the rise of the lower parts fails;
- the stage of `decide` raised to that of `lock`, in the definition and the lemmas that restate
  it: the step that takes `bufferLock` no longer lowers the measure;
- the fairness of the closing closer removed: the fairness the proof unpacks is missing.

Before the proof, TLC checked the measure on the bounded models (`MeasureSteps`), and three
mutations of it fail there: a stage that does not drop when `bufferLock` is taken, the measure
without the buffered bytes, and without the stale lock holders.

**tlapm 1.6.0-pre quirks** the proof works around:
- a lemma cannot be instantiated at a term inside ENABLED (`ENABLED <<ThreadStep(x)>>_vars` at
  `r`, every backend fails): the operator `EnR(x)` is expanded only where it is used;
- expanding ENABLED in a context with the temporal definitions of the liveness modules crashes
  tlapm (an assertion in `e_substitutive.ml`): the role actions are in a module of their own,
  `StreamBufferWaitForeverRoles.tla`.

Both are still there in `342a744` (2026-12-24, on minimal modules).

**Limits.**
- The proof is about the abstraction. As for A13, liveness does not carry over by the refinement;
  the detailed model's forever liveness rests on TLC's bounded models.
- `FairRole` is the proof's assumption; that it follows from fairness per thread is argued above
  and checked by TLC in bounded models.
- A finite stream with a closer. With an endless writer, per-call liveness fails (above).
- Finitely many spurious wake-ups of `await` (any budget; see "Spurious wake-ups").

## The "max 1 permit" of the external signals (bug-hunt finding F280)

`addSignal`, `addTrimStartSignal` and `addTrimEndSignal` register semaphores that the buffer
releases only while they have no permit [V16]. `StreamBufferSignal.tla` models the release of one such
semaphore (they are independent):
- any number of signalers: every write, close or trim, on its own thread or nested in another one's
  `release()`, signals after its change;
- a `release()` may throw;
- the observer acquires at any time and then looks at the buffer.

Two properties. `MaxOne`: never more than one permit, the documented contract. `NoLostSignal`: once
no signaler is busy, a change the observer has not seen since its last acquire has a permit waiting
for it (after a release that threw, a signal may be lost, as before F280). Three versions of the
code, by the constant `Mode`:

| Model | Mode | Code | Expected and found |
|---|---|---|---|
| `SignalNone2` | `none` | before F280: check for no permit, then release | `MaxOne` violated: two signalers both see no permit and both release (the race an external review reported) |
| `SignalSkip2` | `skip` | the first fix: check and claim in one step under `signalLock`, release outside it; a signaler that finds the claim skips | `NoLostSignal` violated: the claimant released, the observer took the permit and waits again, a second change finds the claim and skips, the claim is dropped, no permit (CodeRabbit found it in review, before the merge) |
| `SignalReplay3` | `replay` | since: a signaler that finds the claim notes its signal; the claimant releases again after its release if the note is there and the permit is gone | no error, 70 states, with the inductive invariant `Inv` |

`StreamBufferSignalProof.tla` proves `Spec => [](MaxOne /\ NoLostSignal)` for Mode `replay` with
TLAPS, for any number of signalers (28 obligations). Its inductive invariant: at most one signaler
between its claim and dropping it, the claim set exactly then, no permit while it releases, a note
only with a claim, and a change the observer has not seen has a permit, or during a release the
note or the release still to come. Negative control (2026-11-13): with Mode `skip` assumed, exactly
the steps Check and Clear fail. Not modeled: a semaphore registered with two buffers, or released
by its observer (outside the contract, see `addSignal`).

## Trace validation: recorded runs of the code (roadmap A6)

The model is written by hand from the code. Trace validation checks the other direction on real
runs: every recorded run of the code must be a behaviour of `StreamBuffer.tla` [V17] (the approach of
Cirstea, Kuppe, Merz et al., "Validating Traces of Distributed Programs Against TLA+
Specifications", 2024). It checks only the runs it sees, so it is not a proof; it shows that the
model does what the code does in those runs, including the waits, wake-ups and lock holds.

**Recording, without touching the code.** `net.ladenthin.streambuffer.trace` (test code) loads
`StreamBuffer` through `TracingClassLoader`, which rewrites its bytecode with ASM (the class file in
`target/classes` and the shipped jar stay as they are). Every access to the state the model has
calls `TraceRecorder`:

- the reads and writes of `availableBytes` and `streamClosed`;
- `waitingReaders.get`, `incrementAndGet` and `decrementAndGet`;
- the monitor enter and exit of `bufferLock`;
- `waitLock.lock` and `unlock`, `modified.await` (before and after) and `signalAll`.

A non-blocking access runs and is logged under one global lock, so the log order is the order of
the accesses. A blocking one is logged right after it returns, a release right before it, which
keeps the order of everything that depends on the lock. `TraceScenario` runs the model's
scenarios on real threads:

- writers of the bytes 1, 2, ... in writes of `ChunkLen` bytes (one writer `w`, or several `w1`,
  `w2`, ..., the k-th write by writer k mod their number), and closers (`c`, or `c1`, ...) that
  close at a random point of the run. The model numbers the bytes in the order the writes commit,
  the code's writers choose theirs before they write, so `TraceScenario` renumbers the bytes of a
  run by the order of the commits (a write's store to `availableBytes` under `bufferLock`); with
  one writer that changes nothing (`TraceScenarioTest`). With several writers a write's result
  line has the bytes all writers have written up to its commit, a lower bound of the model's
  `Len(written)` at the line, since another writer may commit in between;
- readers of `read()` or `read(b, 0, ReadLen)` until -1, and `waitForAtLeast(ReadLen)` callers;
- `maxBufferElements` above the number of writes, since trim is not modeled;
- seeded random yields before the accesses, to vary the interleavings.

It adds the results of the calls to the log (the bytes a read returned, -1, the count of the wait,
a failed write). `TraceGenerator` writes each run as a TLA+ module, `Trace_<scenario>_<seed>.tla`,
with its configuration. A module rather than ndjson, because `ndJsonDeserialize` needs the
CommunityModules jar as a second pinned dependency.

**Matching** (`TraceStreamBuffer.tla`, which extends the model unchanged). The model is coarser
than the code in two places, so a thread's model steps are not tied to single lines:

- the finally block of the wait (`waitingReaders.decrementAndGet()`, `waitLock.unlock()`) is one
  step (`ReaderWaitExit`);
- a `read()` or record reader's closed branch of the wait reads `streamClosed` and the count
  again in one step (`ReaderWaitClosed`).

Before a line of thread `t`, `t` may take up to `K` = 6 model steps; then the line must agree with
the model's state:

- **Values:** every value read or written, `waitingReaders` too (exactly, since the finally block
  of the wait is a step of its own).
- **Locks:** who holds `bufferLock` and `waitLock`.
- **The thread's position:** after the fast path, after the closed check, parked, past the
  decrement.
- **Results:** what its calls returned.
- **The signal:** a writer's or closer's read of `waitingReaders` and its signal are model steps
  only right before its `waitersGet` and `signalAll` lines (`SignalAt`). Before 2026-11-25 the
  model could signal where the code had no line of it; the closer's signal then woke the reader
  later, and a class whose write never signals passed (48 of 51 traces). The class control
  `no-write-signal` (`TraceMutants`) now has every trace with a committed write rejected.

Other threads move only at their own lines. A trace is accepted if some placement consumes every
line. The verdict is the inverted invariant `TraceNotDone`, which TLC violates exactly then (it was
chosen because TLC 1.7.4 has no `POSTCONDITION`, and it stops at the first acceptance). Deadlock checking is off, as the paper says. A rejected trace
prints the first line no placement could consume.

**Results** (2026-11-13, local, TLC 1.7.4, `trace.sh`, assertions on in the traced class):

| | |
|---|---|
| traces | 990, all accepted: 11 scenarios x 30 seeds x 3 yield rates (0, 32, 128 per 256 accesses) |
| scenarios | the seven of `check.sh` (2 and 3 `read()` readers, records of 2 bytes from writes of 1 and 3, `read()` next to a record reader, `waitForAtLeast` next to a reader, also next to a 2-byte write), plus 3 `read()` readers of 8 bytes, 3 record readers of writes of 3 bytes, two waiters next to a reader, a waiter next to a reader of 3-byte records |
| several writers and closers (2026-11-14, CI-sized: 3 seeds, yields 32) | 18 traces, all accepted: two writers or two closers next to 2 `read()` readers, two writers next to 2 record readers, two writers and two closers next to `read()` and a record reader and next to `waitForAtLeast` and a record reader, three writers of 3-byte writes and two closers next to 3 record readers |
| size | 81,998 lines, 82 per trace on average, up to 284; TLC up to 50,683 distinct states per trace (2,254 on average) |
| time | about 2.3 s per trace with one TLC worker; the 990 in 10 min, 9 in parallel on 16 cores |

**Negative controls** (`trace-controls.sh`, also in CI; in CI the two scripts take about 5 min). A validation that accepts everything shows
nothing, so these must reject:

| control | rejected (one CI-sized run: 51 traces, 3 seeds, a budget of 3 spurious wake-ups, 2026-11-24, the model with the finally block of the wait as a step and the exact count; the counts vary with the interleavings) |
|---|---|
| older code with fewer behaviours: `AtomicRead = FALSE` (before #212, the `Records*` traces) | 4 of 6 |
| the semaphore wait (before F278) | 27 of 51 |
| no re-check under `bufferLock` (`ReCheck = FALSE`, before F278, the `Bytes*` traces) | 9 of 9 |
| a mutated model whose writer never signals (without spurious wake-ups, which could stand in for the signal) | 15 of 51 |
| a spurious wake-up written into a trace (unpark, the test, park right after a reader's park with `availableBytes` 0 and the stream open, before any other thread's line): accepted with the budget, rejected with `Spurious = 0` | 3 of 3 |
| every trace with a completed read, its first returned byte changed by one | 49 of 49 |

**A full run with `SignalAt`** (2026-11-25, a rented 32-core machine, `cd758c0`: the 17 scenarios
of `TraceGenerator` x 30 seeds at each yield rate 0, 32, 128; the scripts' counts at yields 0 / 32 /
128):

| | |
|---|---|
| traces of the code (`trace.sh`) | 510 / 510 / 510 accepted (1,530 in all) |
| a class whose write never signals (`no-write-signal`), traces with a committed write | 496 of 496 / 498 of 498 / 489 of 489 rejected |
| first returned byte changed by one | 498 of 498 / 490 of 490 / 493 of 493 rejected |
| a model whose writer never signals | 122 / 159 / 153 of 510 rejected |
| the semaphore wait | 228 / 267 / 249 of 510 rejected |
| `ReCheck = FALSE` | 58 / 70 / 77 of 90 rejected |
| `AtomicRead = FALSE` | 27 / 30 / 31 of 60 rejected |
| a spurious wake-up written into a trace | 3 of 3 / 3 of 3 / 3 of 3 (accepted with the budget, rejected without) |

The traces a wrong model accepts are those that never reach the difference, e.g. no thread
waited, so the semaphore and the missing signal never mattered. Two older versions accept every
trace, and rightly so. Before F279 (`CountOnce = FALSE`) and without `CheckedReturn`, the model
allows *more* behaviours than the current code: a count from the middle of a read, a second read of
the count. Trace validation checks that the code's runs are runs of the model; that the model's
runs have the properties is what model checking (`check.sh`) and the proofs show.

**Limits.**

- Only the runs it sees, of the scenarios above. The global trace lock serializes the traced
  accesses, which changes the timing; the yields vary it again.
- Not traced: the FIFO itself and `positionAtCurrentBufferEntry`, which only the holder of
  `bufferLock` touches. The bytes every read returns are checked against the model's FIFO
  instead.
- A spurious wake-up of `await()` is in the model within the trace's budget (`Spurious = 3`, set by
  `TraceGenerator`). An accepted trace therefore no longer shows whether one happened in the
  recorded run; that a written one is accepted only with a budget is the control above. Every
  trace of `TraceGenerator` is also accepted with `Spurious = 0` (51 of 51, 2026-11-24), and A18's
  products check without a budget (`PRODUCT_SPURIOUS`, default 0, of `check-graph.sh`): with one,
  a missing signal of the code could pass as a spurious wake-up.
- The lines name a method and its n-th access of a kind (`waitForAtLeast.getAvail#0`). A change of
  those methods needs the mapping in `TraceStreamBuffer.tla` changed with it (`TraceRecorderTest`
  fails first, with the fixed list of a single-threaded run).

## Every interleaving of the code is a run of the model (roadmap A18)

Trace validation checks the runs it sees. For small scenarios this checks **every** interleaving
of the real bytecode [V19]. Java PathFinder enumerates them, and the model accepts every one, as
the same trace acceptance as A6 and without a sampling step.

1. **JPF over the instrumented class.** `TracedClassDump` writes the class files A6's
   `TracingClassLoader` produces, and JPF runs them in `JpfTraceHarness` (`src/test/jpf/trace/`),
   with A6's threads and harness events. Under JPF the tracer (`src/test/jpf/trace/.../
   TraceRecorder.java`) logs each access in an atomic block, behind one `Thread.yield()`, which is
   the access's scheduling point. It keeps only state the path determines (each thread's
   number of calls), so JPF matches states. A6's
   tracer used a global lock, which gave the lock's states and two scheduling points per access,
   and the graph did not finish.
2. **The state graph.** A JPF listener (`GraphExport`) writes the graph JPF explores. Each
   transition is labelled with the events the tracer reported during it.
3. **The minimal automaton.** `graphmin.py` removes the edges without an event, determinizes and
   minimizes. Only the language of the event sequences matters, and it is small: in the smallest
   scenario 104,712 JPF states become 373; the automata checked have 188 to 85,450 states.
4. **The product.** `TraceGraph.tla` extends `TraceStreamBuffer.tla` and uses its `StepOf` and
   `Obs` as they are. An edge of the automaton is chosen, the thread of its event takes up to K
   steps of the model, and the event must agree with the model's state. TLC dumps the product's
   state graph.
5. **The subset check.** `GraphCheck.java` (its reference `graphcheck.py`; both tested by
   `graphcheck-test.sh`) follows each word of the automaton. For each word it
   keeps the set of the product's states that consume it. If that set is ever empty, the word is a
   counterexample. The check is exact: the model's choices (how many silent steps, which ones) are
   existential, so a single product state that cannot go on is no counterexample. Checking that
   instead raised false alarms on accepted traces.

`check-graph.sh` runs the chain for one scenario, and with `controls` also checks that it fails
where it must:

- **a model whose writer never signals**, with `Spurious = 0`, which could otherwise stand in for
  the signal;
- **a corrupted returned byte**, or for a scenario without reads, the count `waitForAtLeast`
  returned;
- **a class whose reads do not lower the count** (`TracedClassDump ... no-decrement`, on both read
  paths; skipped where nothing reads);
- **a class whose write never signals** (`TracedClassDump ... no-write-signal`; a JPF run of its
  own over the scenario, so `controls-noclass` runs the others without it and `class` runs only
  it, for a long scenario beside the rest).

**Results** (2026-11-25 to 2026-11-27, `cd758c0`: the model with `SignalAt`, both reads of the
wait and its finally block steps of their own, the products without spurious wake-ups; a rented
32-core machine; the scenarios' JPF graphs of 2026-11-24, of the same instrumented class, the class
controls' JPF anew; all at once, the twelve small scenarios with every control in 6.5 h, S3N's
product and controls in 19.5 h, S3N's class control in 38.4 h; "close after" means the closer
closes once the writer is done, "any" means at any point; the controls are those above):

| Scenario | JPF states | Minimal automaton | Product states | Every word a run of the model | Controls |
|---|---|---|---|---|---|
| `S1A`: one 1-byte write, a `read()` reader, close after | 104,712 | 373 | 11,546 | yes | 4 of 4 rejected |
| `S1N`: the same, close any | 617,544 | 1,451 | 52,805 | yes | 4 of 4 rejected |
| `S2N`: two 1-byte writes, a `read()` reader, close any | 2,368,384 | 3,790 | 192,262 | yes | 4 of 4 rejected |
| `S3A`: two 1-byte writes, two `read()` readers, close after | 97,263,920 | 17,319 | 3,385,600 | yes | 4 of 4 rejected |
| `S3N`: the same, close any | 617,868,299 | 85,450 | 24,032,839 | yes | 4 of 4 rejected |
| `S4A`: one 2-byte write, a record reader of 2, close after | 102,132 | 373 | 11,546 | yes | 4 of 4 rejected |
| `S4N`: the same, close any | 601,656 | 1,451 | 52,805 | yes | 4 of 4 rejected |
| `S5N`: two 1-byte writes, a record reader of 2, close any | 1,794,264 | 2,674 | 126,258 | yes | 4 of 4 rejected |
| `S6A`: one 2-byte write, a `read()` reader and a `waitForAtLeast(2)` caller, close after | 15,081,689 | 5,102 | 494,298 | yes | 4 of 4 rejected |
| `S6N`: the same, close any | 96,051,027 | 20,392 | 2,312,431 | yes | 4 of 4 rejected |
| `S7A`: one 2-byte write, a `waitForAtLeast(2)` caller, close after | 41,211 | 188 | 2,481 | yes | 3 of 3 rejected (no `no-decrement`: nothing reads) |
| `S7N`: two 1-byte writes, a `waitForAtLeast(2)` caller, close any | 1,036,384 | 1,555 | 39,395 | yes | 3 of 3 rejected (no `no-decrement`: nothing reads) |
| `S8A`: two 1-byte writes, a `read()` reader and a record reader of 2, close after | 76,675,897 | 11,237 | 1,776,088 | yes | 4 of 4 rejected |

The products are smaller than with the model before `SignalAt` (S3N: 100,225,198 states on
2026-11-24), which let a writer or closer signal at any point. The class control `no-write-signal`
in each scenario (its JPF states, minimal automaton and product; JPF's time):

| Scenario | JPF states | Minimal automaton | Product states | JPF |
|---|---|---|---|---|
| `S1A` | 48,218 | 312 | 3,018 | 36 s |
| `S1N` | 199,467 | 869 | 24,823 | 129 s |
| `S2N` | 654,712 | 2,340 | 24,823 | 373 s |
| `S3A` | 38,337,017 | 13,341 | 94,824 | 6.3 h |
| `S3N` | 164,562,877 | 46,610 | 1,446,500 | 37.3 h |
| `S4A` | 47,600 | 312 | 3,018 | 36 s |
| `S4N` | 196,611 | 869 | 24,823 | 130 s |
| `S5N` | 611,202 | 1,644 | 21,115 | 336 s |
| `S6A` | 6,433,532 | 4,262 | 58,672 | 58 min |
| `S6N` | 25,547,556 | 11,356 | 888,116 | 3.6 h |
| `S7A` | 30,233 | 179 | 1,336 | 25 s |
| `S7N` | 418,051 | 1,113 | 13,996 | 224 s |
| `S8A` | 30,092,642 | 8,775 | 47,237 | 4.0 h |

Every one was rejected: some word of the class is no run of the model.

What the runs cost: S3N, the largest, took JPF 5 d 15 h (2026-11-16 to 22; a 70.6 GB graph),
`graphmin.py` 4.7 h at up to 35 GB, TLC 1.5 h for the product with `SignalAt` (64 GB heap) and
each control's TLC about as long; its class control JPF 37.3 h (a graph of about 17 GB, JPF's heap below
5 GB). The next largest (S3A, S6N, S8A, graphs of 7 to 10 GB) took under an hour each after JPF.
When the twelve ran at once on 2026-11-24, two products started in the same second read each
other's half-written `/tmp/TLC.tla` and one control had no result; each TLC run has a temporary
directory of its own since, and that scenario was run again.

**Beyond these scenarios:** three readers, two writers or two closers, and more than two bytes
have not been tried; S3N's JPF graph is near what one machine holds today.

**CI:** the `jpf-interleavings` job runs `S1A` with its controls, about 3 minutes. The larger
scenarios run on a rented machine.

**What it rests on:**
- JPF and its models of the JDK classes. Its interleavings are those of its scheduling points,
  each shared access and synchronization; they are sequentially consistent, which the data-race
  freedom of the code (README, "Data-Race Freedom") makes sufficient.
- The tracer adds one scheduling point per logged access.
- Two small tools, `graphmin.py` (partition refinement) and `GraphCheck.java` (the subset
  construction, with `graphcheck.py` as its reference).
- The check is about the sequences of events, every prefix of a run (the end states play no
  role). A deadlock or an uncaught exception on some interleaving is JPF's own finding: the
  scenario's run must end with "no errors detected", or `check-graph.sh` fails, since JPF stops
  at its first error and the graph would be incomplete.

The controls show that the chain finds defects. They do not show that the tools are free of
errors.

## Limits

- **Not in the model:** read sizes other than 1 and `ReadLen`, `waitForAtLeast` with a timeout,
  interrupts, the external `addSignal` semaphores, and trim's merging of the entries (it keeps the
  bytes, their order and `availableBytes`; it only changes how many copy steps a read takes, which
  matters to the count per entry before F279 alone). JPF, vmlens, jcstress and Lincheck cover
  trim; the timed wait and interrupts only the unit tests and jcstress.
- **Sequential consistency.** TLC explores interleavings of atomic steps. That this matches the Java
  memory model rests on the data-race-freedom argument in the README ("Data-Race Freedom").
- **Model vs. code.** The model is written by hand from the code. Trace validation (above, roadmap
  A6) checks recorded runs against it, which is evidence, not a proof that they agree. The inductive invariants above (roadmap A13)
  remove the bounds on readers, bytes and record size for three slices of the protocol, for
  abstractions that TLC ties to this model in its bounded configurations.

## Run it

```bash
bash src/test/tla/build-tools.sh "$PWD/tla2tools.jar"   # from the pinned commit, about 15 s, JDK 11+
bash src/test/tla/check.sh "$PWD/tla2tools.jar"

# A6: record traces of the instrumented code (3 runs per scenario, yields 32/256), check them
mvn test-compile dependency:build-classpath -Dmdep.includeScope=test -Dmdep.outputFile=target/test-classpath.txt
java -cp "target/test-classes:target/classes:$(cat target/test-classpath.txt)" \
  net.ladenthin.streambuffer.trace.TraceGenerator target/traces 3 32   # ';' instead of ':' on Windows
bash src/test/tla/trace.sh "$PWD/tla2tools.jar" target/traces
bash src/test/tla/trace-controls.sh "$PWD/tla2tools.jar" target/traces

# A13: Apalache (needs JDK 17+)
curl -fLo apalache.tgz https://github.com/apalache-mc/apalache/releases/download/v0.63.0/apalache-0.63.0.tgz
sha256sum apalache.tgz   # a756e96af249bf33cd7629667a49472cb26ac8227c48583da139b414834d59df
mkdir apalache && tar xzf apalache.tgz -C apalache --strip-components=1
bash src/test/tla/inductive.sh "$PWD/tla2tools.jar" "$PWD/apalache/bin/apalache-mc"

# A13, any number of readers: TLAPS (Linux). The rolling asset follows tlapm main; CI builds the
# pinned commit instead (the tlaps-proofs job of formal-verification.yml)
curl -fLo tlapm.tgz https://github.com/tlaplus/tlapm/releases/download/1.6.0-pre/tlapm-1.6.0-pre-x86_64-linux-gnu.tar.gz
mkdir tlapm && tar xzf tlapm.tgz -C tlapm --strip-components=1
bash src/test/tla/proof.sh "$PWD/tlapm/bin/tlapm"
```

One model by hand, with its error trace: `java -cp tla2tools.jar tlc2.TLC -config Semaphore2.cfg
StreamBuffer.tla` from this directory. CI: the `tla-model` job (`check.sh`, `inductive.sh`) and the
`tlaps-proofs` job (`proof.sh`) of `formal-verification.yml`, both scheduled or dispatched.

Runs too long for CI (the A18 scenarios beyond the smallest, all proofs at once, every model): on
a rented machine with the scripts of [`src/test/remote/`](../remote/README.md), which pack the
payload, install the pinned tools, run without a time limit and say what to watch.
