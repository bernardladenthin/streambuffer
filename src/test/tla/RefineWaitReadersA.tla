\* SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
\*
\* SPDX-License-Identifier: Apache-2.0

---------------------------- MODULE RefineWaitReadersA -------------------------
(***************************************************************************)
(* The steps of a reader from its start into the wait and out of it.       *)
(* One part of the refinement proof, see RefineWaitProof.tla. The proof is in*)
(* five modules because tlapm keeps memory for every obligation of the module*)
(* it proves (over 8 GB for all of them in one, tlapm 342a744).            *)
(***************************************************************************)
EXTENDS RefineWaitBase, TLAPS

LEMMA SReaderLock == ASSUME Inv, NEW r \in Readers, ReaderLock(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "lock" /\ bl = None
    BY DEF ReaderLock
  <1>1 rpc' = [rpc EXCEPT ![r] = "decide"] /\ bl' = r /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl
    BY Current DEF ReaderLock, Goto, Shared, ReaderVars, Sync
  <1>m MRpc' = [MRpc EXCEPT ![r] = "decide"]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF "decide" \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc("decide") # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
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
    <2>1 hold[r] = <<>>
      BY <1>0, <1>g, Extra DEF DHold
    <2>2 InLen' = InLen
      BY <2>1, <1>1, <1>g, Extra DEF InLen
    <2> QED
      BY <1>0, <1>1, <2>2 DEF DBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, <1>g, Extra DEF DHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>cn Cardinality(NotDone') = Cardinality(NotDone)
    BY <1>n, <1>g DEF MapPc, WaitPcs, WaitExits
  <1>cc MCalls' = MCalls
    BY <1>1, <1>cn DEF MCalls, MapPc, WaitPcs, WaitExits

  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!ThreadLock(r)
    BY <1>wl, <1>g, <1>1, <1>m, <1>c, <1>cc, MOpConst, WantSame DEF WP!ThreadLock, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

LEMMA SReaderInc == ASSUME Inv, NEW r \in Readers, ReaderInc(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "inc"
    BY DEF ReaderInc
  <1>1 rpc' = [rpc EXCEPT ![r] = "test"] /\ waiters' = waiters + 1 /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY Current DEF ReaderInc, Goto, Shared, ReaderVars, Sync
  <1>m MRpc' = [MRpc EXCEPT ![r] = "test"]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF "test" \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc("test") # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1 DEF DTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1 DEF DTThr, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>cn Cardinality(NotDone') = Cardinality(NotDone)
    BY <1>n, <1>g DEF MapPc, WaitPcs, WaitExits
  <1>cc MCalls' = MCalls
    BY <1>1, <1>cn DEF MCalls, MapPc, WaitPcs, WaitExits

  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!ThreadInc(r)
    BY <1>wl, <1>g, <1>1, <1>m, <1>c, <1>cc, MOpConst, WantSame DEF WP!ThreadInc, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

LEMMA SReaderWaitLock == ASSUME Inv, NEW r \in Readers, ReaderWaitLock(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] \in {"lockwait", "woken"} /\ wl = None
    BY DEF ReaderWaitLock
  <1>1 rpc' = [rpc EXCEPT ![r] = (IF rpc[r] = "lockwait" THEN "inc" ELSE "test")] /\ wl' = r /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ bl' = bl
    BY Current DEF ReaderWaitLock, Goto, Shared, ReaderVars, Sync
  <1>m MRpc' = [MRpc EXCEPT ![r] = (IF MRpc[r] = "lockwait" THEN "inc" ELSE "test")]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF (IF rpc[r] = "lockwait" THEN "inc" ELSE "test") \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc((IF rpc[r] = "lockwait" THEN "inc" ELSE "test")) # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, FrDTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1, <1>g DEF DTThr, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>cn Cardinality(NotDone') = Cardinality(NotDone)
    BY <1>n, <1>g DEF MapPc, WaitPcs, WaitExits
  <1>cc MCalls' = MCalls
    BY <1>1, <1>cn DEF MCalls, MapPc, WaitPcs, WaitExits

  <1>s WP!ThreadWaitLock(r)
    BY <1>g, <1>1, <1>m, <1>c, <1>cc, MOpConst, WantSame DEF WP!ThreadWaitLock, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

LEMMA SReaderRet0 == ASSUME Inv, NEW r \in Readers, ReaderRet0(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "ret0" /\ cur[r] = <<>>
    BY <1>0 DEF ReaderRet0, DTThr
  <1>1 rpc' = [rpc EXCEPT ![r] = "eof"] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY <1>g DEF ReaderRet0, Goto, Shared, Sync
  <1>m MRpc' = [MRpc EXCEPT ![r] = "ret0"]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF "eof" \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc("eof") # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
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
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>s WP!vars' = WP!vars
    <2>1 MRpc' = MRpc
      BY <1>m, <1>g, <1>0 DEF MRpc, MapPc, DTThr
    <2>2 MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <1>1, <1>n, <1>g DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2> QED
      BY <2>wl, <1>1, <2>1, <2>2, MOpConst DEF WP!vars, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
  <1> QED
    BY <1>D, <1>s

LEMMA SReaderEof == ASSUME Inv, NEW r \in Readers, ReaderEof(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "eof"
    BY DEF ReaderEof
  <1>1 rpc' = [rpc EXCEPT ![r] = "done"] /\ eofAt' = (IF eofAt = -1 THEN Len(written) ELSE eofAt)
       /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY DEF ReaderEof, Goto, Shared, ReaderVars, Sync
  <1>m MRpc' = [MRpc EXCEPT ![r] = "done"]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF "done" \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc("done") # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, LenProperties DEF DTSca, DTSeq
  <1>DTThr DTThr'
    BY <1>0, <1>1 DEF DTThr, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>e WP!EndCall(r)
    BY <1>1, <1>g, EndDone DEF MapPc, WaitPcs, WaitExits
  <1>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!ThreadRet0(r)
    BY <1>wl, <1>g, <1>1, <1>c, <1>e, MOpConst DEF WP!ThreadRet0, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

LEMMA SReaderWaitReturn == ASSUME Inv, NEW r \in Readers, ReaderWaitReturn(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "wret" /\ wl = r
    BY DEF ReaderWaitReturn
  <1>1 /\ rpc' = [rpc EXCEPT ![r] = "wexit"] /\ wres' = [wres EXCEPT ![r] = avail]
       /\ wclosed' = [wclosed EXCEPT ![r] = closed] /\ waiters' = waiters /\ wl' = wl
       /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ eofAt' = eofAt /\ permits' = permits /\ parked' = parked /\ bl' = bl
    BY DEF ReaderWaitReturn, Record, Goto, Shared
  <1>m MRpc' = [MRpc EXCEPT ![r] = "done"]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF "wexit" \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc("wexit") # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>w waiters >= 1
    <2>1 r \in WSet /\ IsFiniteSet(WSet)
      BY <1>g, FinSub DEF WSet, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <2>1, CardPos, <1>0 DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, FrDTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1, Extra DEF DTThr, DTSca, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, WaitPcs, WaitExits, MapPc
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>e WP!EndCall(r)
    BY <1>1, <1>g, EndExit DEF MapPc, WaitPcs, WaitExits
  <1>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>wl MapWl = r /\ MapWl' = None
    BY <1>0, <1>1, <1>g DEF MapWl, WaitExits, DTThr
  <1>s WP!ThreadWaitReturn(r)
    BY <1>wl, <1>g, <1>1, <1>c, <1>e, MOpConst DEF WP!ThreadWaitReturn, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits

\* A18: the finally block of the wait: the count down by one and waitLock free, which the
\* abstraction saw at the return already; a stuttering step there
LEMMA SReaderWaitExit == ASSUME Inv, NEW r \in Readers, ReaderWaitExit(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] \in WaitExits /\ wl = r
    BY DEF ReaderWaitExit
  <1> DEFINE nx == IF rpc[r] = "wexit" THEN "done" ELSE IF rpc[r] = "wexitlock" THEN "lock" ELSE "ret0"
  <1>1 rpc' = [rpc EXCEPT ![r] = nx] /\ waiters' = waiters - 1 /\ wl' = None /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ parked' = parked /\ bl' = bl
    BY DEF ReaderWaitExit, Goto, Shared
  <1>x nx \in {"done", "lock", "ret0"} /\ MapPc(nx) = MapPc(rpc[r]) /\ nx \notin WaitPcs
    BY <1>g DEF WaitExits, MapPc, WaitPcs
  <1>m MRpc' = MRpc
    <2>1 MRpc' = [MRpc EXCEPT ![r] = MapPc(nx)]
      BY <1>0, <1>1, MapGo DEF DTThr, ReaderStates
    <2> QED
      BY <2>1, <1>x DEF MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF nx \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc(nx) # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>w waiters >= 1
    <2>1 r \in WSet /\ IsFiniteSet(WSet)
      BY <1>g, FinSub DEF WSet, WaitPcs, MapPc, WaitExits
    <2> QED
      BY <2>1, CardPos, <1>0 DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, <1>w DEF DTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1, <1>x, Extra DEF DTThr, DTSca, ReaderStates
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g, <1>x DEF DWait, WaitPcs, WaitExits, MapPc
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g, <1>x DEF DWant, DTThr, WaitExits
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>v WP!vars' = WP!vars
    <2>1 MapWl' = None /\ MapWl = None
      BY <1>1, <1>g DEF MapWl
    <2>2 NotDone' = NotDone
      BY <1>0, <1>1, <1>x DEF NotDone, DTThr, MapPc, WaitPcs, WaitExits
    <2> QED
      BY <1>1, <1>m, <2>1, <2>2 DEF WP!vars, MRpc, NotDone, MapWl, WaitExits, MapPc, WaitPcs
  <1> QED
    BY <1>D, <1>v

LEMMA SReaderStart == ASSUME Inv, NEW r \in Readers, ReaderStart(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "start"
    BY DEF ReaderStart
  <1>a CASE avail >= LenOf(r) /\ r \in WaitCallers
    <2>1 /\ rpc' = [rpc EXCEPT ![r] = "done"] /\ wres' = [wres EXCEPT ![r] = avail]
         /\ wclosed' = [wclosed EXCEPT ![r] = closed] /\ want' = [want EXCEPT ![r] = WantNow(r)]
         /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>a, WantSame, Current DEF ReaderStart, Record, Return, Goto, Shared, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "done"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "done" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("done") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      <3>1 rpc' \in [Readers -> ReaderStates \ {"acquire"}]
        BY <1>0, <2>1 DEF DTThr, ReaderStates
      <3>2 want' \in [Readers -> Int]
        BY <1>0, <2>1, WantSame DEF DTThr
      <3>3 wres' \in [Readers -> Int]
        BY <1>0, <2>1 DEF DTThr, DTSca
      <3>4 wclosed' \in [Readers -> BOOLEAN]
        BY <1>0, <2>1 DEF DTThr, DTSca
      <3> QED
        BY <1>0, <2>1, <3>1, <3>2, <3>3, <3>4 DEF DTThr
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g, WantSame DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>e WP!EndCall(r)
      BY <2>1, <1>g, EndDone DEF MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadStart(r)
      BY <2>wl, <1>g, <1>a, <2>1, <2>c, <2>e, MOpConst, WantSame DEF WP!ThreadStart, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>b CASE ~(avail >= LenOf(r) /\ r \in WaitCallers)
    <2>1 /\ rpc' = [rpc EXCEPT ![r] = (IF avail >= LenOf(r) THEN "lock" ELSE "fastclosed")] /\ want' = [want EXCEPT ![r] = WantNow(r)]
         /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>b, WantSame, Current DEF ReaderStart, Goto, Shared, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = (IF avail >= LenOf(r) THEN "lock" ELSE "fastclosed")]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF (IF avail >= LenOf(r) THEN "lock" ELSE "fastclosed") \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc((IF avail >= LenOf(r) THEN "lock" ELSE "fastclosed")) # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, WantSame, Extra DEF DTThr, DTSca, ReaderStates, WantNow
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g, WantSame DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>cn Cardinality(NotDone') = Cardinality(NotDone)
      BY <2>n, <1>g, <1>b DEF MapPc, WaitPcs, WaitExits
    <2>cc MCalls' = MCalls
      BY <2>1, <2>cn DEF MCalls, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadStart(r)
      BY <2>wl, <1>g, <1>b, <2>1, <2>m, <2>c, <2>cc, MOpConst, WantSame, Current DEF WP!ThreadStart, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1> QED
    BY <1>a, <1>b

LEMMA SReaderReread == ASSUME Inv, NEW r \in Readers, ReaderReread(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "reread"
    BY DEF ReaderReread
  <1>a CASE r \in WaitCallers
    <2>1 /\ rpc' = [rpc EXCEPT ![r] = "done"] /\ wres' = [wres EXCEPT ![r] = avail]
         /\ wclosed' = [wclosed EXCEPT ![r] = closed] 
         /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>a, WantSame, Current DEF ReaderReread, Record, Return, Goto, Shared, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = "done"]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF "done" \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc("done") # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, WantSame, Extra DEF DTThr, DTSca, ReaderStates, WantNow
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g, WantSame DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>e WP!EndCall(r)
      BY <2>1, <1>g, EndDone DEF MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadReread(r)
      BY <2>wl, <1>g, <1>a, <2>1, <2>c, <2>e, MOpConst, WantSame DEF WP!ThreadReread, WP!Return, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1>b CASE ~(r \in WaitCallers)
    <2>1 /\ rpc' = [rpc EXCEPT ![r] = (IF avail >= 1 THEN "lock" ELSE "ret0")] 
         /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>b, WantSame, Current DEF ReaderReread, Goto, Shared, Sync
    <2>m MRpc' = [MRpc EXCEPT ![r] = (IF avail >= 1 THEN "lock" ELSE "ret0")]
      BY <1>0, <2>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
    <2>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                  + (IF (IF avail >= 1 THEN "lock" ELSE "ret0") \in WaitPcs THEN 1 ELSE 0)
         /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                     + (IF MapPc((IF avail >= 1 THEN "lock" ELSE "ret0")) # "done" THEN 1 ELSE 0)
         /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
      BY <1>0, <2>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1, FrDTSca
    <2>DTThr DTThr'
      BY <1>0, <2>1, WantSame, Extra DEF DTThr, DTSca, ReaderStates, WantNow
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, <2>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, <1>g, WantSame DEF DWant, DTThr
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
      BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>cn Cardinality(NotDone') = Cardinality(NotDone)
      BY <2>n, <1>g, <1>b DEF MapPc, WaitPcs, WaitExits
    <2>cc MCalls' = MCalls
      BY <2>1, <2>cn DEF MCalls, MapPc, WaitPcs, WaitExits
    <2>wl MapWl' = MapWl
      BY <1>0, <2>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
    <2>s WP!ThreadReread(r)
      BY <2>wl, <1>g, <1>b, <2>1, <2>m, <2>c, <2>cc, MOpConst, WantSame, Current DEF WP!ThreadReread, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>D, <2>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
  <1> QED
    BY <1>a, <1>b

LEMMA SReaderFastClosed == ASSUME Inv, NEW r \in Readers, ReaderFastClosed(r), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g rpc[r] = "fastclosed"
    BY DEF ReaderFastClosed
  <1>1 /\ rpc' = [rpc EXCEPT ![r] = (IF closed THEN "reread" ELSE "lockwait")] 
       /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY WantSame, Current DEF ReaderFastClosed, Goto, Shared, Sync
  <1>m MRpc' = [MRpc EXCEPT ![r] = (IF closed THEN "reread" ELSE "lockwait")]
    BY <1>0, <1>1, <1>g, MapGo DEF DTThr, ReaderStates, MapPc, MRpc
  <1>n /\ Cardinality(WSet') = Cardinality(WSet) - (IF rpc[r] \in WaitPcs THEN 1 ELSE 0)
                                + (IF (IF closed THEN "reread" ELSE "lockwait") \in WaitPcs THEN 1 ELSE 0)
       /\ Cardinality(NotDone') = Cardinality(NotDone) - (IF MapPc(rpc[r]) # "done" THEN 1 ELSE 0)
                                   + (IF MapPc((IF closed THEN "reread" ELSE "lockwait")) # "done" THEN 1 ELSE 0)
       /\ Cardinality(WSet) \in Nat /\ Cardinality(NotDone) \in Nat
    BY <1>0, <1>1, SetsGo DEF DTThr, ReaderStates, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1, FrDTSca
  <1>DTThr DTThr'
    BY <1>0, <1>1, WantSame, Extra DEF DTThr, DTSca, ReaderStates, WantNow
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, <1>n, <1>g DEF DWait, MapPc, WaitPcs, WaitExits
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, <1>g, WantSame DEF DWant, DTThr
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>c MHold' = MHold /\ MWpc' = MWpc /\ MCpc' = MCpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>cn Cardinality(NotDone') = Cardinality(NotDone)
    BY <1>n, <1>g DEF MapPc, WaitPcs, WaitExits
  <1>cc MCalls' = MCalls
    BY <1>1, <1>cn DEF MCalls, MapPc, WaitPcs, WaitExits
  <1>wl MapWl' = MapWl
    BY <1>0, <1>1, <1>g, MapWlGo DEF DTThr, ReaderStates, WaitExits
  <1>s WP!ThreadFastClosed(r)
    BY <1>wl, <1>g, <1>1, <1>m, <1>c, <1>cc, MOpConst, WantSame, Current DEF WP!ThreadFastClosed, WP!Go, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, MapWl, WaitExits, WaitPcs
  <1> QED
    BY <1>D, <1>s DEF WP!Next, WP!ThreadStep, MapWl, WaitExits
=============================================================================
