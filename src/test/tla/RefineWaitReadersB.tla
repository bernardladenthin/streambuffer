\* SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
\*
\* SPDX-License-Identifier: Apache-2.0

---------------------------- MODULE RefineWaitReadersB -------------------------
(***************************************************************************)
(* The steps of a reader that depend on the buffered bytes, and the spurious*)
(* wake-up.                                                                *)
(* One part of the refinement proof, see RefineWaitProof.tla. The proof is in*)
(* five modules because tlapm keeps memory for every obligation of the module*)
(* it proves (over 8 GB for all of them in one, tlapm 342a744).            *)
(***************************************************************************)
EXTENDS RefineWaitBase, TLAPS

\* the abstract invariant, per thread, in the detailed state
LEMMA HoldLeftR ==
  ASSUME Inv, NEW x \in Readers
  PROVE /\ rpc[x] \notin {"copy", "finish"} => Len(hold[x]) = 0 /\ left[x] = 0
        /\ rpc[x] = "copy" => left[x] >= 1
        /\ rpc[x] = "finish" => left[x] = 0 /\ Len(hold[x]) >= 1
        /\ rpc[x] \in {"copy", "finish"} => Len(hold[x]) + left[x] <= LenOf(x)
  BY DEF Inv, WP!SafeInv, WP!HoldLeft, MapPc, MapWl, WaitExits

LEMMA CopyHasR ==
  ASSUME Inv, NEW x \in Readers, rpc[x] = "copy"
  PROVE MBuffered >= left[x]
  BY DEF Inv, WP!SafeInv, WP!CopyHasBytes, WP!Buffered, WP!InFlight, MBuffered, MHold, MapPc, MapWl, WaitExits

LEMMA BufNonNegR == ASSUME Inv PROVE MBuffered >= 0
  BY DEF Inv, WP!SafeInv, WP!BufNonNeg, WP!Buffered, WP!InFlight, MBuffered, MHold, MapWl, WaitExits

LEMMA BufferedSame == WP!Buffered = MBuffered
  BY DEF WP!Buffered, WP!InFlight, MBuffered, MHold, MapWl, WaitExits

LEMMA SReaderTest == ASSUME Inv, NEW r \in Readers, ReaderTest(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "test" /\ wl = r /\ want[r] = LenOf(r)
    BY <1>0 DEF ReaderTest, DWant, DTThr
  <1>w waiters >= 1
    <2>1 r \in WSet /\ IsFiniteSet(WSet)
      BY <1>g, FinSub DEF WSet, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <2>1, CardPos, <1>0 DEF DWait, MapPc, WaitPcs, WaitExits
  <1>T1 CASE avail >= LenOf(r) /\ r \in WaitCallers
    <2>1 rpc' = [rpc EXCEPT ![r] = "wexit"] /\ wres' = [wres EXCEPT ![r] = avail] /\ wclosed' = [wclosed EXCEPT ![r] = closed] /\ waiters' = waiters /\ wl' = wl /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ eofAt' = eofAt /\ permits' = permits /\ parked' = parked /\ bl' = bl
      BY <1>T1, <1>g, Current DEF ReaderTest, Record, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "done"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "wexit" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("wexit") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, Extra DEF DTThr, DTSca, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, WaitPcs, WaitExits, MapPc
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>e WP!EndCall(r)
      BY <2>1, <1>g, EndExit DEF MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl = r /\ MapWl' = None
      BY <1>0, <2>1, <1>g DEF MapWl, WaitExits, DTThr
    <2>s WP!ThreadTest(r)
      BY <2>wl, <1>g, <1>T1, <2>1, <2>m, <2>c, <2>e, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadTest, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>T2 CASE avail >= LenOf(r) /\ r \notin WaitCallers
    <2>1 rpc' = [rpc EXCEPT ![r] = "wexitlock"] /\ waiters' = waiters /\ wl' = wl /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ parked' = parked /\ bl' = bl
      BY <1>T2, <1>g, Current DEF ReaderTest, Record, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "lock"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "wexitlock" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("wexitlock") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, Extra DEF DTThr, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl = r /\ MapWl' = None
      BY <1>0, <2>1, <1>g DEF MapWl, WaitExits, DTThr
    <2>s WP!ThreadTest(r)
      BY <2>wl, <1>g, <1>T2, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadTest, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>T3 CASE ~(avail >= LenOf(r))
    <2>1 rpc' = [rpc EXCEPT ![r] = "waitclosed"]  /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>T3, <1>g, Current DEF ReaderTest, Record, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "waitclosed"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "waitclosed" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("waitclosed") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1 DEF DTThr, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadTest(r)
      BY <2>wl, <1>g, <1>T3, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadTest, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1> QED
    BY <1>T1, <1>T2, <1>T3

LEMMA SReaderWaitClosed == ASSUME Inv, NEW r \in Readers, ReaderWaitClosed(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "waitclosed" /\ wl = r /\ want[r] = LenOf(r)
    BY <1>0 DEF ReaderWaitClosed, DWant, DTThr
  <1>w waiters >= 1
    <2>1 r \in WSet /\ IsFiniteSet(WSet)
      BY <1>g, FinSub DEF WSet, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <2>1, CardPos, <1>0 DEF DWait, MapPc, WaitPcs, WaitExits
  <1>W1 CASE closed /\ r \in WaitCallers
    <2>1 rpc' = [rpc EXCEPT ![r] = "wret"]  /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>W1, <1>g, Current DEF ReaderWaitClosed, Record, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "wret"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "wret" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("wret") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1 DEF DTThr, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadWaitClosed(r)
      BY <2>wl, <1>g, <1>W1, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadWaitClosed, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>W2 CASE closed /\ r \notin WaitCallers
    <2>1 rpc' = [rpc EXCEPT ![r] = (IF avail >= 1 THEN "wexitlock" ELSE "wexitret0")] /\ waiters' = waiters /\ wl' = wl /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ parked' = parked /\ bl' = bl
      BY <1>W2, <1>g, Current DEF ReaderWaitClosed, Record, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = (IF avail >= 1 THEN "lock" ELSE "ret0")]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF (IF avail >= 1 THEN "wexitlock" ELSE "wexitret0") \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc((IF avail >= 1 THEN "wexitlock" ELSE "wexitret0")) # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, Extra DEF DTThr, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>x /\ MapPc((IF avail >= 1 THEN "wexitlock" ELSE "wexitret0")) # "done"
         /\ MapPc(rpc[r]) # "done"
      BY <1>g DEF MapPc
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>x, <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl = r /\ MapWl' = None
      BY <1>0, <2>1, <1>g DEF MapWl, WaitExits, DTThr
    <2>s WP!ThreadWaitClosed(r)
      BY <2>wl, <1>g, <1>W2, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadWaitClosed, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>W3 CASE ~closed
    <2>1 rpc' = [rpc EXCEPT ![r] = "parked"] /\ parked' = parked \cup {r} /\ wl' = None /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ bl' = bl
      BY <1>W3, <1>g, Current DEF ReaderWaitClosed, Record, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "parked"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "parked" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("parked") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, Extra DEF DTThr, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl = r /\ MapWl' = None
      BY <1>0, <2>1, <1>g DEF MapWl, WaitExits, DTThr
    <2>s WP!ThreadWaitClosed(r)
      BY <2>wl, <1>g, <1>W3, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadWaitClosed, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1> QED
    BY <1>W1, <1>W2, <1>W3

LEMMA SReaderDecide == ASSUME Inv, NEW r \in Readers, ReaderDecide(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "decide" /\ bl = r
    BY DEF ReaderDecide
  <1>z Len(hold[r]) = 0 /\ hold[r] = <<>> /\ left[r] = 0
    <2>1 Len(hold[r]) = 0 /\ left[r] = 0
      BY <1>g, HoldLeftR
    <2> QED
      BY <2>1, EmptyLen, <1>0 DEF DTThr
  <1>D1 CASE avail >= LenOf(r) \/ (closed /\ avail > 0)
    <2>1 rpc' = [rpc EXCEPT ![r] = "copy"] /\ left' = [left EXCEPT ![r] = Min(avail, LenOf(r))] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>D1, <1>g, Current DEF ReaderDecide, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "copy"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "copy" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("copy") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, WantSame DEF DTThr, DTSca, ReaderStates, Min
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadDecide(r)
      BY <2>wl, <1>g, <1>D1, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadDecide, WP!Min, Min, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>D2 CASE ~(avail >= LenOf(r) \/ (closed /\ avail > 0))
    <2>1 rpc' = [rpc EXCEPT ![r] = "start"] /\ bl' = None /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl
      BY <1>D2, <1>g, Current DEF ReaderDecide, Return, Goto, Shared, ReaderVars, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "start"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "start" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("start") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1 DEF DTThr, ReaderStates
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      <3>1 InLen' = 0 /\ InLen = 0
        BY <2>1, <1>g, <1>z, Extra DEF InLen
      <3> QED
        BY <1>0, <2>1, <3>1 DEF DBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, <1>z, <1>g DEF DHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1, <2>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadDecide(r)
      BY <2>wl, <1>g, <1>D2, <2>1, <2>m, <2>c, MOpConst, WantSame, Current, BufferedSame DEF WP!ThreadDecide, WP!Min, Min, WP!Go, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1> QED
    BY <1>D1, <1>D2

LEMMA SReaderCopy == ASSUME Inv, NEW r \in Readers, ReaderCopy(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "copy" /\ bl = r /\ left[r] > 0
    BY DEF ReaderCopy
  <1> DEFINE e == Head(buf)
             k == Min(left[r], Len(e) - pos)
             piece == SubSeq(e, pos + 1, pos + k)
  <1>h /\ Len(hold[r]) \in Nat /\ left[r] \in Nat /\ left[r] >= 1 /\ MBuffered >= left[r]
       /\ InLen = Len(hold[r]) /\ MBuffered = Len(written) - Len(taken) - Len(hold[r])
       /\ Len(taken) \in Nat /\ Len(written) \in Nat /\ nextByte \in Nat /\ MBuffered \in Int
    BY <1>g, <1>0, HoldLeftR, CopyHasR, Extra, AbsFacts DEF InLen, MBuffered, MHold, DTThr, DTSca
  <1>b buf # <<>>
    <2> SUFFICES ASSUME buf = <<>> PROVE FALSE
      OBVIOUS
    <2>1 Len(taken) + InLen = nextByte - 1
      BY <1>0 DEF DBuf
    <2>2 Len(written) = nextByte - 1
      BY <1>0 DEF DWriter
    <2>3 MBuffered = 0
      BY <2>1, <2>2, <1>h
    <2> QED
      BY <2>3, <1>h
  <1>e /\ e \in Seq(Int) /\ e # <<>> /\ Len(e) \in Nat /\ pos < Len(e) /\ pos \in Nat
       /\ Len(buf) \in Nat /\ Len(buf) >= 1 /\ e = buf[1]
    <2>1 buf \in Seq(Seq(Int))
      BY <1>0 DEF DTBuf
    <2>2 e \in Seq(Int) /\ Len(buf) \in Nat /\ Len(buf) >= 1 /\ e = buf[1]
      BY <2>1, <1>b, HeadTailProperties, LenProperties, EmptySeq
    <2>3 e # <<>> /\ pos < Len(e) /\ pos \in Nat
      BY <2>2, <1>b, <1>0 DEF DTBuf
    <2> QED
      BY <2>2, <2>3, LenProperties
  <1>k k \in Nat /\ k >= 1 /\ k <= left[r] /\ k <= Len(e) - pos
    BY <1>h, <1>e DEF Min
  <1>p piece \in Seq(Int) /\ Len(piece) = k
    <2>1 \A i \in (pos + 1)..(pos + k) : e[i] \in Int
      BY <1>e, <1>k, ElementOfSeq
    <2> QED
      BY <2>1, <1>e, <1>k, SubSeqProperties
  <1>q hold[r] \o piece \in Seq(Int) /\ Len(hold[r] \o piece) = Len(hold[r]) + k
    BY <1>p, <1>0, ConcatProperties DEF DTThr
  <1>f /\ hold' = [hold EXCEPT ![r] = hold[r] \o piece] /\ left' = [left EXCEPT ![r] = left[r] - k]
       /\ rpc' = [rpc EXCEPT ![r] = IF left[r] = k THEN "finish" ELSE "copy"]
       /\ (IF pos + k = Len(e) THEN buf' = Tail(buf) /\ pos' = 0 ELSE pos' = pos + k /\ buf' = buf)
       /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY <1>g, Current DEF ReaderCopy, Goto, Sync
  <1>1 rpc' = [rpc EXCEPT ![r] = IF left[r] = k THEN "finish" ELSE "copy"] /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY <1>f
  <1>m MRpc' = [MRpc EXCEPT ![r] = IF left[r] = k THEN "finish" ELSE "copy"]
    BY <1>0, <1>1, MapGo DEF DTThr, ReaderStates, MapPc
  <1>x /\ (IF left[r] = k THEN "finish" ELSE "copy") \notin WaitPcs /\ rpc[r] \notin WaitPcs
       /\ MapPc((IF left[r] = k THEN "finish" ELSE "copy")) # "done" /\ MapPc(rpc[r]) # "done"
    BY <1>g DEF WaitPcs, WaitExits, MapPc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) /\ Cardinality(NotDone') = Cardinality(NotDone)
    BY <1>0, <1>1, <1>g, <1>x, SetsGo DEF DTThr, ReaderStates
  <1>hr hold'[r] = hold[r] \o piece /\ bl' = r /\ (\A x \in Readers \ {r} : hold'[x] = hold[x])
    BY <1>f, <1>g, <1>0 DEF DTThr
  <1>L1 InLen' = InLen + k
    <2>1 InLen' = Len(hold'[r]) /\ InLen = Len(hold[r])
      BY <1>hr, <1>g, Extra DEF InLen
    <2> QED
      BY <2>1, <1>hr, <1>q
  <1>L2 MHold' = [MHold EXCEPT ![r] = MHold[r] + k]
    BY <1>hr, <1>q DEF MHold
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, FrDTSca
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DTThr DTThr'
    <2>1 hold' \in [Readers -> Seq(Int)]
      BY <1>hr, <1>q, <1>f, <1>0 DEF DTThr
    <2>2 left' \in [Readers -> Nat]
      BY <1>f, <1>k, <1>h, <1>0 DEF DTThr
    <2>3 rpc' \in [Readers -> ReaderStates \ {"acquire"}]
      BY <1>1, <1>0 DEF DTThr, ReaderStates
    <2> QED
      BY <2>1, <2>2, <2>3, <1>1, <1>0 DEF DTThr
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>hr, <1>g DEF DHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    <2>A CASE pos + k = Len(e)
      <3>1 buf' = Tail(buf) /\ pos' = 0
        BY <2>A, <1>f
      <3>2 /\ Tail(buf) \in Seq(Seq(Int)) /\ Len(Tail(buf)) = Len(buf) - 1
           /\ \A j \in 1..Len(Tail(buf)) : Tail(buf)[j] = buf[j + 1]
        BY <1>b, <1>0, HeadTailProperties DEF DTBuf
      <3>DTBuf DTBuf'
        <4>1 \A j \in 1..Len(buf') : buf'[j] # <<>>
          BY <3>1, <3>2, <1>0, <1>e DEF DTBuf
        <4>2 buf' # <<>> => 0 < Len(Head(buf'))
          <5> SUFFICES ASSUME buf' # <<>> PROVE 0 < Len(Head(buf'))
            OBVIOUS
          <5>1 Len(buf') >= 1 /\ Head(buf') = buf'[1]
            BY <3>1, <3>2, LenProperties, EmptySeq
          <5>2 buf'[1] # <<>> /\ buf'[1] \in Seq(Int)
            BY <5>1, <4>1, <3>1, <3>2, ElementOfSeq
          <5> QED
            BY <5>1, <5>2, EmptySeq
        <4> QED
          BY <3>1, <3>2, <4>1, <4>2 DEF DTBuf
      <3>DBuf DBuf'
        <4>0 /\ e[1] + pos = Len(taken) + InLen + 1
             /\ buf[Len(buf)][1] + Len(buf[Len(buf)]) = nextByte
             /\ \A j \in 1..(Len(buf) - 1) : buf[j + 1][1] = buf[j][1] + Len(buf[j])
          BY <1>0, <1>b DEF DBuf
        <4>t Len(taken') = Len(taken) /\ nextByte' = nextByte /\ InLen \in Nat /\ e[1] \in Int
          BY <1>1, <1>h, <1>e, ElementOfSeq
        <4>1 CASE Len(buf) = 1
          <5>0 buf[Len(buf)] = e
            BY <4>1, <1>e
          <5>1 buf' = <<>>
            BY <4>1, <3>1, <3>2, <1>b, <1>0, EmptySeq DEF DTBuf
          <5>2 Len(taken') + InLen' = nextByte' - 1
            BY <5>0, <4>0, <4>t, <1>L1, <2>A, <1>e, <1>k, <1>h
          <5> QED
            BY <5>1, <5>2 DEF DBuf
        <4>2 CASE Len(buf) >= 2
          <5>0 Len(buf') = Len(buf) - 1 /\ Len(buf') >= 1 /\ buf' \in Seq(Seq(Int))
            BY <4>2, <3>1, <3>2, <1>e
          <5>1 \A j \in 1..(Len(buf') - 1) : buf'[j + 1][1] = buf'[j][1] + Len(buf'[j])
            <6> SUFFICES ASSUME NEW j \in 1..(Len(buf') - 1) PROVE buf'[j + 1][1] = buf'[j][1] + Len(buf'[j])
              OBVIOUS
            <6>1 buf'[j] = buf[j + 1] /\ buf'[j + 1] = buf[j + 2] /\ j + 1 \in 1..(Len(buf) - 1)
              BY <5>0, <3>1, <3>2, <1>e
            <6> QED
              BY <6>1, <4>0
          <5>2 buf' # <<>>
            BY <5>0, EmptySeq
          <5>3 buf'[Len(buf')][1] + Len(buf'[Len(buf')]) = nextByte'
            <6>1 buf'[Len(buf')] = buf[Len(buf)]
              BY <5>0, <3>1, <3>2, <1>e
            <6> QED
              BY <6>1, <4>0, <4>t
          <5>4 Head(buf')[1] + pos' = Len(taken') + InLen' + 1
            <6>1 Head(buf') = buf[2]
              BY <5>0, <5>2, <3>1, <3>2, LenProperties
            <6>2 1 \in 1..(Len(buf) - 1)
              BY <4>2, <1>e
            <6>3 buf[2][1] = e[1] + Len(e)
              BY <6>2, <4>0, <1>e
            <6> QED
              BY <6>1, <6>3, <4>0, <4>t, <3>1, <1>L1, <2>A, <1>e, <1>k, <1>h
          <5> QED
            BY <5>1, <5>2, <5>3, <5>4 DEF DBuf
        <4> QED
          BY <4>1, <4>2, <1>e
      <3> QED
        BY <1>DTSeq, <1>DTSca, <1>DWriter, <1>DTThr, <1>DWait, <1>DHold, <1>DWant, <3>DTBuf, <3>DBuf DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>B CASE pos + k # Len(e)
      <3>1 buf' = buf /\ pos' = pos + k
        BY <2>B, <1>f
      <3>DTBuf DTBuf'
        BY <3>1, <1>0, <1>e, <1>k, <2>B DEF DTBuf
      <3>DBuf DBuf'
        <4>1 e[1] + pos = Len(taken) + InLen + 1 /\ Len(taken') = Len(taken) /\ InLen \in Nat
          BY <1>0, <1>b, <1>1, <1>h DEF DBuf
        <4> QED
          <5>1 Head(buf')[1] + pos' = Len(taken') + InLen' + 1
            BY <4>1, <3>1, <1>L1, <1>e, <1>k, <1>h
          <5>2 /\ \A j \in 1..(Len(buf') - 1) : buf'[j + 1][1] = buf'[j][1] + Len(buf'[j])
               /\ buf'[Len(buf')][1] + Len(buf'[Len(buf')]) = nextByte'
            BY <3>1, <1>0, <1>1, <1>b DEF DBuf
          <5>3 buf' # <<>>
            BY <3>1, <1>b
          <5> QED
            BY <5>1, <5>2, <5>3 DEF DBuf
      <3> QED
        BY <1>DTSeq, <1>DTSca, <1>DWriter, <1>DTThr, <1>DWait, <1>DHold, <1>DWant, <3>DTBuf, <3>DBuf DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <2>A, <2>B
  <1>c MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>cc MCalls' = MCalls
    BY <1>1, <1>n DEF MCalls, MapPc, WaitPcs, WaitExits
  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!ThreadCopy(r)
    <2>1 ~(WP!Buffered = 0)
      BY <1>h, BufferedSame
    <2>2 \E kk \in 0..left[r] : /\ kk >= 1 /\ kk <= WP!Buffered
                               /\ MHold' = [MHold EXCEPT ![r] = @ + kk]
                               /\ left' = [left EXCEPT ![r] = @ - kk]
                               /\ MRpc' = [MRpc EXCEPT ![r] = IF left[r] = kk THEN "finish" ELSE "copy"]
      <3>1 k \in 0..left[r] /\ k >= 1
        BY <1>k, <1>h
      <3>2 k <= WP!Buffered
        BY <1>k, <1>h, BufferedSame
      <3>3 MHold' = [MHold EXCEPT ![r] = @ + k]
        BY <1>L2
      <3>4 left' = [left EXCEPT ![r] = @ - k]
        BY <1>f
      <3> QED
        BY <3>1, <3>2, <3>3, <3>4, <1>m
    <2> QED
      BY <1>wl, <1>g, <2>1, <2>2, <1>1, <1>c, <1>cc, MOpConst DEF WP!ThreadCopy, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

LEMMA SReaderFinish == ASSUME Inv, NEW r \in Readers, ReaderFinish(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "finish" /\ bl = r
    BY DEF ReaderFinish
  <1>h /\ Len(hold[r]) \in Nat /\ Len(hold[r]) >= 1 /\ hold[r] \in Seq(Int)
       /\ MBuffered >= 0 /\ MBuffered = Len(written) - Len(taken) - Len(hold[r])
       /\ Len(taken) \in Nat /\ Len(written) <= Bytes /\ avail = Len(written) - Len(taken)
    BY <1>g, <1>0, HoldLeftR, BufNonNegR, AbsFacts, Extra DEF MBuffered, MHold, DTThr
  <1>1 /\ taken' = taken \o hold[r] /\ avail' = avail - Len(hold[r])
       /\ toff' = (IF toff + Len(hold[r]) >= ReadLen THEN toff + Len(hold[r]) - ReadLen ELSE toff + Len(hold[r]))
       /\ hold' = [hold EXCEPT ![r] = <<>>] /\ bl' = None /\ rpc' = [rpc EXCEPT ![r] = "start"]
       /\ cur' = cur
       /\ buf' = buf /\ pos' = pos /\ written' = written /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ left' = left /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl
    <2>1 cur[r] = <<>> /\ [cur EXCEPT ![r] = <<>>] = cur
      BY <1>0 DEF DTThr
    <2> QED
      BY <2>1, Current DEF ReaderFinish, Goto
  <1>t taken' \in Seq(Int) /\ Len(taken') = Len(taken) + Len(hold[r])
    BY <1>1, <1>h, <1>0, ConcatProperties DEF DTSeq
  <1>m MRpc' = [MRpc EXCEPT ![r] = "start"]
    BY <1>0, <1>1, MapGo DEF DTThr, ReaderStates, MapPc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet)
    BY <1>0, <1>1, <1>g, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, <1>t, <1>h, SBAssump DEF DTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, <1>h DEF DTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1, EmptySeq DEF DTThr, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    <2>1 InLen' = 0 /\ InLen = Len(hold[r])
      BY <1>1, <1>g, Extra DEF InLen
    <2> QED
      BY <1>0, <1>1, <1>t, <2>1 DEF DBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, <1>g DEF DHold, DTThr
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>e WP!EndCall(r)
    <2>0 Len(written) \in Nat /\ Len(taken) \in Nat
      BY AbsFacts
    <2>1a Len(taken') = Len(taken) + Len(hold[r])
      BY <1>t
    <2>1 Len(taken') <= Bytes
      BY <2>0, <2>1a, <1>h, SBAssump
    <2>2 MapPc(rpc[r]) # "done" /\ rpc' = [rpc EXCEPT ![r] = "start"]
      BY <1>g, <1>1 DEF MapPc
    <2>3 Len(hold[r]) \in Nat /\ Len(hold[r]) >= 1
      BY <1>h
    <2> QED
      BY <2>1, <2>1a, <2>2, <2>3, EndNext DEF MapPc, WaitPcs, WaitExits
  <1>c /\ MHold' = [MHold EXCEPT ![r] = 0] /\ MWpc' = MWpc /\ MCpc' = MCpc
       /\ Len(taken') = Len(taken) + MHold[r]
    BY <1>1, <1>t, <1>0, EmptySeq DEF MHold, MWpc, MCpc, DTThr
  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!ThreadFinish(r)
    BY <1>wl, <1>g, <1>1, <1>c, <1>e, <1>m, <1>h, MOpConst DEF WP!ThreadFinish, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

LEMMA SReaderAcquire == ASSUME Inv, NEW r \in Readers, ReaderAcquire(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  \* not possible with Protocol = "condition": no thread is in "acquire"
  BY DEF ReaderAcquire, Inv, DInv, DType, DTThr

\* a spurious wake-up of a parked reader is one of the abstraction
LEMMA SSpuriousWake == ASSUME Inv, NEW r \in Readers, SpuriousWake(r) PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>1 /\ rpc' = [rpc EXCEPT ![r] = "woken"] /\ parked' = parked \ {r} /\ r \in parked
       /\ spurious > 0 /\ spurious' = spurious - 1
       /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ wl' = wl /\ bl' = bl
    BY DEF SpuriousWake, Goto, Shared
  <1>p rpc[r] = "parked"
    BY <1>1 DEF Inv, WP!SafeInv, WP!ParkedInv, MapPc, MapWl, WaitExits
  <1>w WSet' = WSet
    BY <1>0, <1>1, <1>p DEF WSet, DTThr, MapPc, WaitPcs, WaitExits
  <1>q NotDone' = NotDone
    BY <1>0, <1>1, <1>p DEF NotDone, DTThr, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, FrDTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1 DEF DTThr, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>w DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>p DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>c /\ MRpc' = [MRpc EXCEPT ![r] = "woken"] /\ MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
       /\ MCalls' = MCalls
    BY <1>0, <1>1, <1>q DEF MRpc, MHold, MWpc, MCpc, MCalls, MapPc, DTThr, WaitPcs, WaitExits
  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>p, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!SpuriousWake(r)
    BY <1>wl, <1>1, <1>p, <1>c, MOpConst DEF WP!SpuriousWake, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, MapWl, WaitExits
=============================================================================
