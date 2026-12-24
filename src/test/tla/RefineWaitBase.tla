\* SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
\*
\* SPDX-License-Identifier: Apache-2.0

---------------------------- MODULE RefineWaitBase -----------------------------
(***************************************************************************)
(* The definitions, the detailed invariant DInv and the shared lemmas.     *)
(* One part of the refinement proof, see RefineWaitProof.tla. The proof is in*)
(* five modules because tlapm keeps memory for every obligation of the module*)
(* it proves (over 8 GB for all of them in one, tlapm 342a744).            *)
(***************************************************************************)
EXTENDS RefineWait, SequenceTheorems, StreamBufferCountLemmas, TLAPS

WP == INSTANCE StreamBufferWaitProof WITH
        Threads <- Readers, None <- None, NW <- NW, NC <- NC, Bytes <- Bytes,
        K <- [r \in Readers |-> LenOf(r)], M <- [r \in Readers |-> ReadLen], RecLen <- ReadLen,
        Calls0 <- Bytes + Cardinality(Readers),
        CheckedReturn <- CheckedReturn, Spurious <- Spurious,
        w <- Len(written), t <- Len(taken), avail <- avail, closed <- closed,
        wpc <- [i \in Writers |-> MapSig(wpc[i])], cpc <- [c \in Closers |-> MapSig(cpc[c])],
        rpc <- [r \in Readers |-> MapPc(rpc[r])],
        op <- [r \in Readers |-> IF r \in WaitCallers THEN "wait" ELSE "read"],
        calls <- (Bytes - Len(taken)) + Cardinality({r \in Readers : MapPc(rpc[r]) # "done"}),
        hold <- [r \in Readers |-> Len(hold[r])],
        left <- left,
        off <- toff,
        wres <- wres, wclosed <- wclosed,
        eofAt <- eofAt,
        parked <- parked,
        wl <- MapWl, bl <- bl,
        spurious <- spurious

\* the configuration of the current code; a finite set of readers, none of them None
ASSUME Current == Protocol = "condition" /\ ReCheck = TRUE /\ AtomicRead = TRUE
                  /\ CountOnce = TRUE /\ CheckedReturn = TRUE
ASSUME Extra == Bytes >= 1 /\ IsFiniteSet(Readers) /\ None \notin Readers

LEMMA CA == WP!ConstAssump
  BY SBAssump, Extra, Current, FS_CardinalityType DEF WP!ConstAssump, LenOf, MapWl, WaitExits

-----------------------------------------------------------------------------
(* The detailed invariant *)
InLen == IF bl \in Readers THEN Len(hold[bl]) ELSE 0
\* the threads waitingReaders counts: from the increment to the finally block of the wait
WaitPcs == {"test", "waitclosed", "parked", "woken", "wret"} \cup WaitExits
WSet == {r \in Readers : rpc[r] \in WaitPcs}
\* the threads the abstraction does not see done (a thread in the finally block of a wait that
\* returns is done there)
NotDone == {r \in Readers : MapPc(rpc[r]) # "done"}

\* the types, in parts that the actions change one by one
WStates == {"write", "sigread", "siglock", "done", "failed"}
CStates == {"close", "sigread", "siglock", "done"}
DTBuf == /\ buf \in Seq(Seq(Int)) /\ \A j \in 1..Len(buf) : buf[j] # <<>>
         /\ pos \in Nat /\ (buf # <<>> => pos < Len(Head(buf))) /\ (buf = <<>> => pos = 0)
DTSeq == written \in Seq(Int) /\ taken \in Seq(Int) /\ toff \in Nat
DTSca == /\ avail \in Nat /\ closed \in BOOLEAN /\ nextByte \in Nat /\ eofAt \in Int /\ waiters \in Nat
         /\ wpc \in [Writers -> WStates] /\ cpc \in [Closers -> CStates]
DTThr == /\ rpc \in [Readers -> ReaderStates \ {"acquire"}]
         /\ want \in [Readers -> Int] /\ left \in [Readers -> Nat]
         /\ hold \in [Readers -> Seq(Int)] /\ cur = [r \in Readers |-> <<>>]
         /\ wres \in [Readers -> Int] /\ wclosed \in [Readers -> BOOLEAN]
         /\ parked \subseteq Readers /\ wl \in Readers \cup {None} /\ bl \in Readers \cup {None}
DType == DTBuf /\ DTSeq /\ DTSca /\ DTThr
\* the writers have written the bytes 1 .. nextByte - 1 (a writer at "write" may find none left)
DWriter == Len(written) = nextByte - 1 /\ nextByte >= 1 /\ nextByte <= Bytes + 1
\* the FIFO: each entry continues the one before, the last ends at nextByte, and the head starts,
\* past pos, with the byte after those committed and in flight
DBuf ==
    /\ \A j \in 1..(Len(buf) - 1) : buf[j + 1][1] = buf[j][1] + Len(buf[j])
    /\ buf # <<>> => buf[Len(buf)][1] + Len(buf[Len(buf)]) = nextByte
    /\ buf # <<>> => Head(buf)[1] + pos = Len(taken) + InLen + 1
    /\ buf = <<>> => Len(taken) + InLen = nextByte - 1
\* waitingReaders counts the threads between the increment and the finally block of the wait
DWait == waiters = Cardinality(WSet)
\* only the holder of bufferLock holds bytes
DHold == \A r \in Readers : r # bl => hold[r] = <<>>
\* the wait waits for the size of the call (AtomicRead)
DWant == \A r \in Readers : rpc[r] # "start" => want[r] = LenOf(r)

DInv == DType /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
Inv == DInv /\ WP!SafeInv

LEMMA FinReaders == IsFiniteSet(Readers) /\ Cardinality(Readers) \in Nat
  BY Extra, FS_CardinalityType

LEMMA FinSub == ASSUME NEW S, S \subseteq Readers PROVE IsFiniteSet(S) /\ Cardinality(S) \in Nat
                /\ Cardinality(S) <= Cardinality(Readers)
  BY FinReaders, FS_Subset, FS_CardinalityType

-----------------------------------------------------------------------------
LEMMA InitD == Init => DInv
  <1> SUFFICES ASSUME Init PROVE DInv
    OBVIOUS
  <1>1 WSet = {}
    BY DEF Init, WSet, MapPc, WaitPcs, WaitExits
  <1>2 DWait
    BY <1>1, FS_EmptySet DEF Init, DWait, MapPc, WaitPcs, WaitExits
  <1> QED
    BY <1>2, SBAssump, Extra DEF Init, DInv, DType, DTBuf, DTSeq, DTSca, DTThr, DWriter, DBuf, DHold, DWant, InLen, ReaderStates, None, WStates, CStates

LEMMA InitW == Init => WP!Init
  <1> SUFFICES ASSUME Init PROVE WP!Init
    OBVIOUS
  <1>1 NotDone = Readers
    BY DEF Init, NotDone, MapPc, WaitPcs, WaitExits
  <1>2 Len(taken) = 0 /\ Len(written) = 0
    BY DEF Init
  <1>3 [r \in Readers |-> IF r \in WaitCallers THEN "wait" ELSE "read"] \in [Readers -> WP!Ops]
    BY DEF WP!Ops, MapWl, WaitExits
  <1>4 /\ [i \in Writers |-> MapSig(wpc[i])] = [i \in WP!Writers |-> "write"]
       /\ [c \in Closers |-> MapSig(cpc[c])] = [c \in WP!Closers |-> "close"]
    BY DEF Init, MapSig, WP!Writers, WP!Closers, Writers, Closers, MapWl, WaitExits
  <1>5 {x \in Readers : MapPc(rpc[x]) # "done"} = Readers /\ MapWl = None
    BY DEF Init, MapPc, MapWl
  <1>6 [x \in Readers |-> MapPc(rpc[x])] = [x \in Readers |-> "start"]
    BY DEF Init, MapPc
  <1>7 (Bytes - Len(taken)) + Cardinality({x \in Readers : MapPc(rpc[x]) # "done"}) = Bytes + Cardinality(Readers)
    BY <1>2, <1>5, FinReaders, SBAssump
  <1> QED
    BY <1>1, <1>2, <1>3, <1>4, <1>5, <1>6, <1>7, SBAssump, Extra DEF Init, WP!Init

-----------------------------------------------------------------------------
(* Helpers *)

\* the mapped variables
MRpc == [x \in Readers |-> MapPc(rpc[x])]
MHold == [x \in Readers |-> Len(hold[x])]
MOp == [x \in Readers |-> IF x \in WaitCallers THEN "wait" ELSE "read"]
MWpc == [i \in Writers |-> MapSig(wpc[i])]
MCpc == [c \in Closers |-> MapSig(cpc[c])]
MCalls == (Bytes - Len(taken)) + Cardinality(NotDone)
MBuffered == Len(written) - Len(taken) - (IF bl = None THEN 0 ELSE MHold[bl])

LEMMA FrDTBuf == ASSUME DTBuf, buf' = buf, pos' = pos PROVE DTBuf'
  BY DEF DTBuf

LEMMA FrDTSeq == ASSUME DTSeq, written' = written, taken' = taken, toff' = toff PROVE DTSeq'
  BY DEF DTSeq

LEMMA FrDTSca == ASSUME DTSca, avail' = avail, closed' = closed, nextByte' = nextByte, eofAt' = eofAt, waiters' = waiters, wpc' = wpc, cpc' = cpc PROVE DTSca'
  BY DEF DTSca

LEMMA FrDTThr == ASSUME DTThr, rpc' = rpc, want' = want, left' = left, hold' = hold, cur' = cur, wres' = wres, wclosed' = wclosed, parked' = parked, wl' = wl, bl' = bl PROVE DTThr'
  BY DEF DTThr

LEMMA FrDWriter == ASSUME DWriter, written' = written, nextByte' = nextByte PROVE DWriter'
  BY DEF DWriter

LEMMA FrDBuf == ASSUME DBuf, buf' = buf, pos' = pos, taken' = taken, nextByte' = nextByte, hold' = hold, bl' = bl PROVE DBuf'
  BY DEF DBuf, InLen

LEMMA FrDWait == ASSUME DWait, waiters' = waiters, rpc' = rpc PROVE DWait'
  BY DEF DWait, WSet, MapPc, WaitPcs, WaitExits

LEMMA FrDHold == ASSUME DHold, hold' = hold, bl' = bl PROVE DHold'
  BY DEF DHold

LEMMA FrDWant == ASSUME DWant, rpc' = rpc, want' = want PROVE DWant'
  BY DEF DWant

LEMMA MOpConst == MOp' = MOp
  BY DEF MOp

LEMMA EmptyLen == ASSUME NEW s \in Seq(Int) PROVE (s = <<>>) <=> (Len(s) = 0)
  BY EmptySeq, LenProperties

\* the mapped states after one writer or closer changes its state
LEMMA WExcept == ASSUME wpc \in [Writers -> WStates], NEW i \in Writers, NEW s, wpc' = [wpc EXCEPT ![i] = s]
                 PROVE MWpc' = [MWpc EXCEPT ![i] = MapSig(s)] /\ MWpc[i] = MapSig(wpc[i])
  BY DEF MWpc
LEMMA CExcept == ASSUME cpc \in [Closers -> CStates], NEW k \in Closers, NEW s, cpc' = [cpc EXCEPT ![k] = s]
                 PROVE MCpc' = [MCpc EXCEPT ![k] = MapSig(s)] /\ MCpc[k] = MapSig(cpc[k])
  BY DEF MCpc
\* a state the map does not tell from the one before: the mapped states stay
LEMMA WSame == ASSUME wpc \in [Writers -> WStates], NEW i \in Writers, NEW s, wpc' = [wpc EXCEPT ![i] = s],
                      MapSig(s) = MapSig(wpc[i])
               PROVE MWpc' = MWpc
  BY DEF MWpc
LEMMA CSame == ASSUME cpc \in [Closers -> CStates], NEW k \in Closers, NEW s, cpc' = [cpc EXCEPT ![k] = s],
                      MapSig(s) = MapSig(cpc[k])
               PROVE MCpc' = MCpc
  BY DEF MCpc

\* the size a thread waits for, in both models
LEMMA WantSame == ASSUME NEW r \in Readers PROVE WP!Want(r) = LenOf(r) /\ WantNow(r) = LenOf(r) /\ LenOf(r) \in Nat
                                             /\ LenOf(r) >= 1 /\ LenOf(r) <= ReadLen
  BY SBAssump, Current DEF WP!Want, WantNow, LenOf, MOp, MapWl, WaitExits

\* the chunk of a write
LEMMA ChunkFacts ==
  ASSUME nextByte \in Nat, nextByte >= 1, nextByte <= Bytes
  PROVE /\ Min(ChunkLen, Bytes - nextByte + 1) \in 1..Bytes
        /\ Min(ChunkLen, Bytes - nextByte + 1) <= Bytes - nextByte + 1
        /\ Chunk \in Seq(Int) /\ Len(Chunk) = Min(ChunkLen, Bytes - nextByte + 1)
        /\ Chunk # <<>> /\ Chunk[1] = nextByte
  <1> DEFINE m == Min(ChunkLen, Bytes - nextByte + 1)
  <1>1 m \in 1..Bytes /\ m <= Bytes - nextByte + 1
    BY SBAssump DEF Min
  <1>2 Chunk = [i \in 1..m |-> nextByte + i - 1]
    BY DEF Chunk
  <1>3 Chunk \in Seq(Int)
    <2>1 \A i \in 1..m : nextByte + i - 1 \in Int
      BY <1>1
    <2> QED
      BY <1>1, <1>2, <2>1, IsASeq
  <1>4 Len(Chunk) = m
    <2>1 DOMAIN Chunk = 1..m
      BY <1>2
    <2>2 DOMAIN Chunk = 1..Len(Chunk) /\ Len(Chunk) \in Nat
      BY <1>3, LenProperties
    <2> QED
      BY <1>1, <2>1, <2>2
  <1>5 Chunk # <<>> /\ Chunk[1] = nextByte
    BY <1>1, <1>3, <1>4, <1>2, EmptyLen
  <1> QED
    BY <1>1, <1>3, <1>4, <1>5

\* the mapped thread states after one thread changes its state
LEMMA MapGo ==
  ASSUME rpc \in [Readers -> ReaderStates], NEW r \in Readers, NEW s, rpc' = [rpc EXCEPT ![r] = s]
  PROVE MRpc' = [MRpc EXCEPT ![r] = MapPc(s)]
  BY DEF MRpc

\* the mapped waitLock: a thread in the finally block of a wait holds it, and the abstraction sees
\* it free; it stays as long as only a thread changes state that neither enters nor leaves the
\* finally block, and waitLock stays
LEMMA MapWlGo ==
  ASSUME rpc \in [Readers -> ReaderStates], wl \in Readers \cup {None}, NEW r \in Readers, NEW s,
         rpc' = [rpc EXCEPT ![r] = s], wl' = wl, (rpc[r] \in WaitExits) <=> (s \in WaitExits)
  PROVE MapWl' = MapWl
  <1>1 CASE wl = None
    BY <1>1 DEF MapWl
  <1>2 CASE wl = r
    BY <1>2 DEF MapWl
  <1>3 CASE wl \in Readers /\ wl # r
    <2>1 rpc'[wl] = rpc[wl]
      BY <1>3
    <2> QED
      BY <1>3, <2>1 DEF MapWl
  <1> QED
    BY <1>1, <1>2, <1>3

LEMMA MapWlFree == ASSUME wl = None, wl' = None PROVE MapWl = None /\ MapWl' = None
  BY DEF MapWl

\* the waiting set and the threads not done, when only thread r changes its state
LEMMA SetsGo ==
  ASSUME rpc \in [Readers -> ReaderStates], NEW r \in Readers, NEW s, rpc' = [rpc EXCEPT ![r] = s]
  PROVE /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF s \in WaitPcs THEN 1 ELSE 0)
        /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc(s) # "done" THEN 1 ELSE 0)
        /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
  <1>1 WSet \subseteq Readers /\ WSet' \subseteq Readers /\ WSet \ {r} = WSet' \ {r}
       /\ (r \in WSet <=> rpc[r] \in WaitPcs)
       /\ (r \in WSet' <=> s \in WaitPcs)
    BY DEF WSet, MapPc, WaitPcs, WaitExits
  <1>2 NotDone \subseteq Readers /\ NotDone' \subseteq Readers /\ NotDone \ {r} = NotDone' \ {r}
       /\ (r \in NotDone <=> MapPc(rpc[r]) # "done") /\ (r \in NotDone' <=> MapPc(s) # "done")
    BY DEF NotDone, MapPc, WaitPcs, WaitExits
  <1>3 Cardinality(WSet') = Cardinality(WSet) - (IF r \in WSet THEN 1 ELSE 0) + (IF r \in WSet' THEN 1 ELSE 0)
    BY <1>1, FinReaders, SetExcept
  <1>4 Cardinality(NotDone') = Cardinality(NotDone) - (IF r \in NotDone THEN 1 ELSE 0) + (IF r \in NotDone' THEN 1 ELSE 0)
    BY <1>2, FinReaders, SetExcept
  <1>5 Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>1, <1>2, FinSub
  <1> QED
    BY <1>1, <1>2, <1>3, <1>4, <1>5

\* the writer's next state, in both models
LEMMA NextSame == ASSUME DWriter, nextByte \in Nat PROVE MapSig(WriterDone) = WP!WriterNext
  BY SBAssump DEF DWriter, WriterDone, WP!WriterNext, MapSig, MapWl, WaitExits

\* with waitingReaders 0, nobody is parked
LEMMA NoWaiterNoParked ==
  ASSUME Inv, waiters = 0 PROVE parked = {}
  <1>1 WSet = {}
    BY FinSub, FS_EmptySet DEF Inv, DInv, DWait, WSet, MapPc, WaitPcs, WaitExits
  <1>2 \A x \in parked : rpc[x] = "parked"
    BY DEF Inv, WP!SafeInv, WP!ParkedInv, MapPc, MapWl, WaitExits
  <1> QED
    BY <1>1, <1>2 DEF WSet, Inv, DInv, DType, DTThr, MapPc, WaitPcs, WaitExits

\* facts of the mapped abstract invariant in a state of Inv
LEMMA AbsFacts ==
  ASSUME Inv
  PROVE /\ Len(taken) \in Nat /\ Len(written) \in Nat /\ Len(taken) <= Len(written)
        /\ Len(written) <= Bytes /\ avail = Len(written) - Len(taken)
        /\ \A x \in Readers : Len(hold[x]) \in Nat /\ left[x] \in Nat
  BY LenProperties DEF Inv, WP!SafeInv, WP!TypeOK, WP!Safety, WP!AvailLinearizable, DInv, DType, MapWl, WaitExits,
     DTSeq, DTThr

\* a call that ends with "done": the abstract EndCall, the budget down by one
LEMMA EndDone ==
  ASSUME Inv, NEW r \in Readers, MapPc(rpc[r]) # "done", rpc' = [rpc EXCEPT ![r] = "done"], taken' = taken
  PROVE WP!EndCall(r)
  <1>1 Cardinality(NotDone') = Cardinality(NotDone) - 1 /\ Cardinality(NotDone) \in Nat
    BY SetsGo DEF Inv, DInv, DType, DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>2 Cardinality(NotDone) >= 1
    <2>1 r \in NotDone /\ IsFiniteSet(NotDone)
      BY FinSub DEF NotDone, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <2>1, CardPos
  <1>3 Len(taken) \in Nat /\ Len(taken) <= Bytes
    BY AbsFacts, SBAssump
  <1>4 MCalls' = MCalls - 1 /\ MCalls - 1 \in 0..MCalls
    BY <1>1, <1>2, <1>3, SBAssump DEF MCalls, MapPc, WaitPcs, WaitExits
  <1>5 MOp[r] \in WP!Ops /\ MOp' = [MOp EXCEPT ![r] = MOp[r]]
    BY DEF MOp, WP!Ops, MapWl, WaitExits
  <1>6 MRpc' = [MRpc EXCEPT ![r] = "done"]
    BY MapGo DEF Inv, DInv, DType, DTThr, MapPc
  <1> QED
    BY <1>4, <1>5, <1>6 DEF WP!EndCall, WP!Go, MCalls, MOp, MRpc, NotDone, MapWl, WaitExits, MapPc, WaitPcs

\* a wait that returns into its finally block: the abstract EndCall, the budget down by one
LEMMA EndExit ==
  ASSUME Inv, NEW r \in Readers, MapPc(rpc[r]) # "done", rpc' = [rpc EXCEPT ![r] = "wexit"], taken' = taken
  PROVE WP!EndCall(r)
  <1>1 Cardinality(NotDone') = Cardinality(NotDone) - 1 /\ Cardinality(NotDone) \in Nat
    BY SetsGo DEF Inv, DInv, DType, DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>2 Cardinality(NotDone) >= 1
    <2>1 r \in NotDone /\ IsFiniteSet(NotDone)
      BY FinSub DEF NotDone, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <2>1, CardPos
  <1>3 Len(taken) \in Nat /\ Len(taken) <= Bytes
    BY AbsFacts, SBAssump
  <1>4 MCalls' = MCalls - 1 /\ MCalls - 1 \in 0..MCalls
    BY <1>1, <1>2, <1>3, SBAssump DEF MCalls, MapPc, WaitPcs, WaitExits
  <1>5 MOp[r] \in WP!Ops /\ MOp' = [MOp EXCEPT ![r] = MOp[r]]
    BY DEF MOp, WP!Ops, MapWl, WaitExits
  <1>6 MRpc' = [MRpc EXCEPT ![r] = "done"]
    BY MapGo DEF Inv, DInv, DType, DTThr, MapPc
  <1> QED
    BY <1>4, <1>5, <1>6 DEF WP!EndCall, WP!Go, MCalls, MOp, MRpc, NotDone, MapWl, WaitExits, MapPc, WaitPcs

\* a call that ends and the next starts: the abstract EndCall, the budget down by the bytes taken
LEMMA EndNext ==
  ASSUME Inv, NEW r \in Readers, MapPc(rpc[r]) # "done", rpc' = [rpc EXCEPT ![r] = "start"],
         NEW h \in Nat, h >= 1, Len(taken') = Len(taken) + h, Len(taken') <= Bytes
  PROVE WP!EndCall(r)
  <1>1 Cardinality(NotDone') = Cardinality(NotDone) /\ Cardinality(NotDone) \in Nat
    BY SetsGo DEF Inv, DInv, DType, DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>3 Len(taken) \in Nat
    BY AbsFacts
  <1>4 MCalls' = MCalls - h /\ MCalls - h \in 0..MCalls /\ MCalls - h < MCalls
    BY <1>1, <1>3, SBAssump DEF MCalls, MapPc, WaitPcs, WaitExits
  <1>5 MOp[r] \in WP!Ops /\ MOp' = [MOp EXCEPT ![r] = MOp[r]]
    BY DEF MOp, WP!Ops, MapWl, WaitExits
  <1>6 MRpc' = [MRpc EXCEPT ![r] = "start"]
    BY MapGo DEF Inv, DInv, DType, DTThr, MapPc
  <1> QED
    BY <1>4, <1>5, <1>6 DEF WP!EndCall, WP!Go, MCalls, MOp, MRpc, NotDone, MapWl, WaitExits, MapPc, WaitPcs
=============================================================================
