\* SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
\*
\* SPDX-License-Identifier: Apache-2.0

---------------------------- MODULE RefineWaitWriters --------------------------
(***************************************************************************)
(* The steps of the writers and of the closers.                            *)
(* One part of the refinement proof, see RefineWaitProof.tla. The proof is in*)
(* five modules because tlapm keeps memory for every obligation of the module*)
(* it proves (over 8 GB for all of them in one, tlapm 342a744).            *)
(***************************************************************************)
EXTENDS RefineWaitBase, TLAPS

LEMMA SWriterWrite == ASSUME Inv, NEW i \in Writers, WriterWrite(i), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g wpc[i] = "write" /\ bl = None
    BY DEF WriterWrite
  <1>a CASE closed
    <2>1 wpc' = [wpc EXCEPT ![i] = "failed"] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ cpc' = cpc /\ rpc' = rpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>a DEF WriterWrite, WGo, ReaderVars, Sync
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1 DEF DTSca, WStates
    <2>DTThr DTThr'
      BY <1>0, <2>1, FrDTThr
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, FrDWait
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, FrDWant
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>3 WP!WriterWrite(i)
      <3>1 MWpc' = [MWpc EXCEPT ![i] = "failed"] /\ MWpc[i] = "write"
        BY <2>1, <1>g, <1>0, WExcept DEF MapSig, DTSca
      <3>2 MRpc' = MRpc /\ MHold' = MHold /\ MCalls' = MCalls /\ MCpc' = MCpc
        BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
      <3> QED
        BY <1>a, <1>g, <2>1, <3>1, <3>2, MOpConst DEF WP!WriterWrite, WP!WGo, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <2>D, <2>3 DEF WP!Next, WP!Writers, Writers, MapWl, WaitExits
  <1>n CASE ~closed /\ nextByte > Bytes
    <2>1 wpc' = [wpc EXCEPT ![i] = "done"] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ cpc' = cpc /\ rpc' = rpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      BY <1>n DEF WriterWrite, WGo, ReaderVars, Sync, MapPc, WaitPcs, WaitExits
    <2>DTBuf DTBuf'
      BY <1>0, <2>1, FrDTBuf
    <2>DTSeq DTSeq'
      BY <1>0, <2>1, FrDTSeq
    <2>DTSca DTSca'
      BY <1>0, <2>1 DEF DTSca, WStates
    <2>DTThr DTThr'
      BY <1>0, <2>1, FrDTThr
    <2>DWriter DWriter'
      BY <1>0, <2>1, FrDWriter
    <2>DBuf DBuf'
      BY <1>0, <2>1, FrDBuf
    <2>DWait DWait'
      BY <1>0, <2>1, FrDWait
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, FrDWant
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>3 WP!WriterWrite(i)
      <3>0 Len(written) >= Bytes
        BY <1>0, <1>n, SBAssump DEF DWriter, DTSca, MapPc, WaitPcs, WaitExits
      <3>1 MWpc' = [MWpc EXCEPT ![i] = "done"] /\ MWpc[i] = "write"
        BY <2>1, <1>g, <1>0, WExcept DEF MapSig, DTSca
      <3>2 MRpc' = MRpc /\ MHold' = MHold /\ MCalls' = MCalls /\ MCpc' = MCpc
        BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
      <3> QED
        BY <1>n, <1>g, <2>1, <3>0, <3>1, <3>2, MOpConst DEF WP!WriterWrite, WP!WGo, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <2>D, <2>3 DEF WP!Next, WP!Writers, Writers, MapWl, WaitExits
  <1>b CASE ~closed /\ nextByte <= Bytes
    <2> DEFINE m == Min(ChunkLen, Bytes - nextByte + 1)
    <2>0 nextByte \in Nat /\ nextByte >= 1 /\ nextByte <= Bytes
      BY <1>0, <1>b DEF DTSca, DWriter
    <2>c /\ m \in 1..Bytes /\ m <= Bytes - nextByte + 1
         /\ Chunk \in Seq(Int) /\ Len(Chunk) = m /\ Chunk # <<>> /\ Chunk[1] = nextByte
      BY <2>0, ChunkFacts
    <2>1 /\ buf' = Append(buf, Chunk) /\ written' = written \o Chunk /\ avail' = avail + m
         /\ nextByte' = nextByte + m /\ wpc' = [wpc EXCEPT ![i] = "sigread"]
         /\ pos' = pos /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ cpc' = cpc /\ rpc' = rpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
      <3>1 ~closed /\ ~(nextByte > Bytes)
        BY <1>b, <2>0, SBAssump
      <3> QED
        BY <3>1, <2>c DEF WriterWrite, WGo, ReaderVars, Sync
    <2>3 /\ buf' \in Seq(Seq(Int)) /\ Len(buf') = Len(buf) + 1 /\ Len(buf) \in Nat
         /\ \A j \in 1..Len(buf) : buf'[j] = buf[j]
         /\ buf'[Len(buf) + 1] = Chunk
         /\ Head(buf') = (IF buf = <<>> THEN Chunk ELSE Head(buf)) /\ buf' # <<>>
         /\ (buf # <<>> <=> Len(buf) >= 1)
      <3>1 buf \in Seq(Seq(Int)) /\ Chunk \in Seq(Int)
        BY <2>c, <1>0 DEF DTBuf
      <3>2 /\ Append(buf, Chunk) \in Seq(Seq(Int)) /\ Append(buf, Chunk) # <<>>
           /\ Len(Append(buf, Chunk)) = Len(buf) + 1
           /\ \A j \in 1..Len(buf) : Append(buf, Chunk)[j] = buf[j]
           /\ Append(buf, Chunk)[Len(buf) + 1] = Chunk
        BY <3>1, AppendProperties
      <3>3 Head(Append(buf, Chunk)) = IF buf = <<>> THEN Chunk ELSE Head(buf)
        BY <3>1, HeadTailAppend
      <3>4 Len(buf) \in Nat /\ (buf # <<>> <=> Len(buf) >= 1)
        BY <3>1, LenProperties, EmptySeq
      <3>5 buf' \in Seq(Seq(Int)) /\ buf' # <<>>
        BY <3>2, <2>1
      <3>6 Len(buf') = Len(buf) + 1
        BY <3>2, <2>1
      <3>7 \A j \in 1..Len(buf) : buf'[j] = buf[j]
        BY <3>2, <2>1
      <3>8 buf'[Len(buf) + 1] = Chunk
        BY <3>2, <2>1
      <3>9 Head(buf') = IF buf = <<>> THEN Chunk ELSE Head(buf)
        BY <3>3, <2>1
      <3> QED
        BY <3>4, <3>5, <3>6, <3>7, <3>8, <3>9, Zenon
    <2>4 written' \in Seq(Int) /\ Len(written') = Len(written) + m
      BY <2>c, <2>1, <1>0, ConcatProperties DEF DTSeq
    <2>DTBuf DTBuf'
      <3>1 \A j \in 1..Len(buf') : buf'[j] # <<>>
        BY <2>c, <2>3, <1>0 DEF DTBuf
      <3>2 pos' < Len(Head(buf'))
        BY <2>3, <2>c, <2>1, <1>0 DEF DTBuf
      <3> QED
        BY <2>1, <2>3, <3>1, <3>2, <1>0 DEF DTBuf
    <2>DTSeq DTSeq'
      BY <2>1, <2>4, <1>0 DEF DTSeq
    <2>DTSca DTSca'
      BY <2>1, <2>c, <1>0 DEF DTSca, WStates
    <2>DTThr DTThr'
      BY <1>0, <2>1, FrDTThr
    <2>DWriter DWriter'
      BY <2>1, <2>4, <2>c, <2>0, <1>0, SBAssump DEF DWriter
    <2>DBuf DBuf'
      <3>0 InLen' = InLen /\ taken' = taken /\ pos' = pos
        BY <2>1 DEF InLen
      <3>1 \A j \in 1..(Len(buf') - 1) : buf'[j + 1][1] = buf'[j][1] + Len(buf'[j])
        <4> SUFFICES ASSUME NEW j \in 1..(Len(buf') - 1) PROVE buf'[j + 1][1] = buf'[j][1] + Len(buf'[j])
          OBVIOUS
        <4>1 CASE j < Len(buf)
          BY <4>1, <2>3, <1>0 DEF DBuf
        <4>2 CASE j = Len(buf)
          BY <4>2, <2>3, <2>c, <1>0 DEF DBuf
        <4> QED
          BY <4>1, <4>2, <2>3
      <3>2 buf'[Len(buf')][1] + Len(buf'[Len(buf')]) = nextByte'
        BY <2>3, <2>c, <2>1
      <3>3 Head(buf')[1] + pos' = Len(taken') + InLen' + 1
        <4>1 CASE buf = <<>>
          BY <4>1, <3>0, <2>3, <2>c, <1>0 DEF DBuf, DTBuf
        <4>2 CASE buf # <<>>
          BY <4>2, <3>0, <2>3, <1>0 DEF DBuf
        <4> QED
          BY <4>1, <4>2
      <3> QED
        BY <3>1, <3>2, <3>3, <2>3 DEF DBuf
    <2>DWait DWait'
      BY <1>0, <2>1, FrDWait
    <2>DHold DHold'
      BY <1>0, <2>1, FrDHold
    <2>DWant DWant'
      BY <1>0, <2>1, FrDWant
    <2>D DInv'
      BY <2>DTBuf, <2>DTSeq, <2>DTSca, <2>DTThr, <2>DWriter, <2>DBuf, <2>DWait, <2>DHold, <2>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
    <2>9 WP!WriterWrite(i)
      <3>1 Len(written) = nextByte - 1 /\ Len(written) \in Nat
        BY <1>0, <2>0 DEF DWriter
      <3>2 \E c \in 1..Bytes : c <= Bytes - Len(written) /\ Len(written') = Len(written) + c
                                  /\ avail' = avail + c
        <4>1 m \in 1..Bytes /\ m <= Bytes - Len(written) /\ Len(written') = Len(written) + m
             /\ avail' = avail + m
          BY <3>1, <2>c, <2>4, <2>1, <2>0, SBAssump
        <4> QED
          BY <4>1
      <3>3 ~(Len(written) >= Bytes)
        BY <3>1, <2>0, SBAssump
      <3>4 MWpc' = [MWpc EXCEPT ![i] = "siglock"] /\ MWpc[i] = "write"
        BY <2>1, <1>g, <1>0, WExcept DEF MapSig, DTSca
      <3>5 MRpc' = MRpc /\ MHold' = MHold /\ MCalls' = MCalls /\ MCpc' = MCpc
        BY <2>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
      <3> QED
        BY <1>b, <1>g, <2>1, <3>2, <3>3, <3>4, <3>5, MOpConst DEF WP!WriterWrite, WP!WGo, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <2>D, <2>9 DEF WP!Next, WP!Writers, Writers, MapWl, WaitExits
  <1>z nextByte \in Nat /\ Bytes \in Nat
    BY <1>0, SBAssump DEF DTSca
  <1> QED
    BY <1>a, <1>n, <1>b, <1>z DEF MapPc, WaitPcs, WaitExits

LEMMA SWriterSigRead == ASSUME Inv, NEW i \in Writers, WriterSigRead(i), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g wpc[i] = "sigread"
    BY DEF WriterSigRead
  <1>1 wpc' = [wpc EXCEPT ![i] = IF waiters # 0 THEN "siglock" ELSE WriterDone] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ cpc' = cpc /\ rpc' = rpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY Current DEF WriterSigRead, WGo, ReaderVars, Sync
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1 DEF DTSca, WriterDone, WStates
  <1>DTThr DTThr'
    BY <1>0, <1>1, FrDTThr
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, FrDWait
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, FrDWant
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>3 CASE waiters # 0
    <2>0 MWpc' = MWpc
      BY <1>1, <1>3, <1>g, <1>0, WSame DEF MapSig, DTSca
    <2>1 MWpc' = MWpc /\ MRpc' = MRpc /\ MHold' = MHold /\ MCalls' = MCalls /\ MCpc' = MCpc
      BY <1>1, <2>0 DEF MRpc, MHold, MOp, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>2 WP!vars' = WP!vars
      BY <1>1, <2>1, MOpConst DEF WP!vars, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <1>D, <2>2
  <1>4 CASE waiters = 0
    <2>0 wpc' = [wpc EXCEPT ![i] = WriterDone]
      BY <1>1, <1>4
    <2>1 parked = {}
      BY <1>4, NoWaiterNoParked
    <2>w UNCHANGED <<MRpc, parked>>
      BY <1>1 DEF MRpc
    <2>a MWpc[i] = "siglock"
      BY <1>g DEF MWpc, MapSig
    <2>b MWpc' = [MWpc EXCEPT ![i] = WP!WriterNext]
      <3>1 MapSig(WriterDone) = WP!WriterNext
        BY NextSame, <1>0 DEF DTSca
      <3> QED
        BY <2>0, <3>1, <1>0, WExcept DEF DTSca
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MCpc' = MCpc
      BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>d WP!WriterSigLock(i)
      BY <1>1, <2>1, <2>a, <2>b, <2>c, <2>w, MOpConst DEF WP!WriterSigLock, WP!WGo, WP!WakeAll, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <1>D, <2>d DEF WP!Next, WP!Writers, WP!Closers, Writers, MapWl, WaitExits
  <1> QED
    BY <1>3, <1>4

LEMMA SCloserSigRead == ASSUME Inv, NEW k \in Closers, CloserSigRead(k), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g cpc[k] = "sigread"
    BY DEF CloserSigRead
  <1>1 cpc' = [cpc EXCEPT ![k] = IF waiters # 0 THEN "siglock" ELSE "done"] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ rpc' = rpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY Current DEF CloserSigRead, CGo, ReaderVars, Sync
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1 DEF DTSca, CStates
  <1>DTThr DTThr'
    BY <1>0, <1>1, FrDTThr
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, FrDWait
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, FrDWant
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>3 CASE waiters # 0
    <2>0 MCpc' = MCpc
      BY <1>1, <1>3, <1>g, <1>0, CSame DEF MapSig, DTSca
    <2>1 MCpc' = MCpc /\ MRpc' = MRpc /\ MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc
      BY <1>1, <2>0 DEF MRpc, MHold, MOp, MWpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>2 WP!vars' = WP!vars
      BY <1>1, <2>1, MOpConst DEF WP!vars, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <1>D, <2>2
  <1>4 CASE waiters = 0
    <2>0 cpc' = [cpc EXCEPT ![k] = "done"]
      BY <1>1, <1>4
    <2>1 parked = {}
      BY <1>4, NoWaiterNoParked
    <2>w UNCHANGED <<MRpc, parked>>
      BY <1>1 DEF MRpc
    <2>a MCpc[k] = "siglock"
      BY <1>g DEF MCpc, MapSig
    <2>b MCpc' = [MCpc EXCEPT ![k] = "done"]
      BY <2>0, <1>0, CExcept DEF MapSig, DTSca
    <2>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc
      BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
    <2>d WP!CloserSigLock(k)
      BY <1>1, <2>1, <2>a, <2>b, <2>c, <2>w, MOpConst DEF WP!CloserSigLock, WP!CGo, WP!WakeAll, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
    <2> QED
      BY <1>D, <2>d DEF WP!Next, WP!Writers, WP!Closers, Closers, MapWl, WaitExits
  <1> QED
    BY <1>3, <1>4

LEMMA SWriterSigLock == ASSUME Inv, NEW i \in Writers, WriterSigLock(i), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g wpc[i] = "siglock" /\ wl = None
    BY DEF WriterSigLock, WakeAll
  <1>1 /\ rpc' = [x \in Readers |-> IF x \in parked THEN "woken" ELSE rpc[x]] /\ parked' = {}
       /\ wpc' = [wpc EXCEPT ![i] = WriterDone] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ cpc' = cpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ wl' = wl /\ bl' = bl
    BY DEF WriterSigLock, WGo, WakeAll
  <1>p \A x \in parked : rpc[x] = "parked"
    BY DEF Inv, WP!SafeInv, WP!ParkedInv, MapPc, MapWl, WaitExits
  <1>w WSet' = WSet
    BY <1>1, <1>p DEF WSet, MapPc, WaitPcs, WaitExits
  <1>q NotDone' = NotDone
    BY <1>1, <1>p DEF NotDone, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1 DEF DTSca, WriterDone, WStates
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
    BY <1>0, <1>1, <1>p DEF DWant
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>2 WP!WakeAll
    <2>1 CASE parked = {}
      <3>1 rpc' = rpc
        BY <1>1, <2>1, <1>0 DEF DTThr
      <3> QED
        BY <2>1, <3>1, <1>1 DEF WP!WakeAll, MRpc, MapWl, WaitExits
    <2>2 CASE parked # {}
      <3>1 MRpc' = [x \in Readers |-> IF x \in parked THEN "woken" ELSE MRpc[x]]
        BY <1>1 DEF MRpc, MapPc
      <3> QED
        BY <2>2, <3>1, <1>g, <1>1 DEF WP!WakeAll, MRpc, MapWl, WaitExits
    <2> QED
      BY <2>1, <2>2
  <1>a MWpc[i] = "siglock"
    BY <1>g DEF MWpc, MapSig
  <1>b MWpc' = [MWpc EXCEPT ![i] = WP!WriterNext]
    <2>1 MapSig(WriterDone) = WP!WriterNext
      BY NextSame, <1>0 DEF DTSca
    <2> QED
      BY <1>1, <2>1, <1>0, WExcept DEF DTSca
  <1>c MHold' = MHold /\ MCalls' = MCalls /\ MCpc' = MCpc
    BY <1>1, <1>q DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>wl MapWl' = MapWl
    BY MapWlFree DEF WriterSigLock, WakeAll
  <1>d WP!WriterSigLock(i)
    BY <1>wl, <1>1, <1>2, <1>a, <1>b, <1>c, MOpConst DEF WP!WriterSigLock, WP!WGo, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
  <1> QED
    BY <1>D, <1>d DEF WP!Next, WP!Writers, WP!Closers, Writers, MapWl, WaitExits

LEMMA SCloserSigLock == ASSUME Inv, NEW k \in Closers, CloserSigLock(k), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g cpc[k] = "siglock" /\ wl = None
    BY DEF CloserSigLock, WakeAll
  <1>1 /\ rpc' = [x \in Readers |-> IF x \in parked THEN "woken" ELSE rpc[x]] /\ parked' = {}
       /\ cpc' = [cpc EXCEPT ![k] = "done"] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ closed' = closed /\ nextByte' = nextByte /\ wpc' = wpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ wl' = wl /\ bl' = bl
    BY DEF CloserSigLock, CGo, WakeAll
  <1>p \A x \in parked : rpc[x] = "parked"
    BY DEF Inv, WP!SafeInv, WP!ParkedInv, MapPc, MapWl, WaitExits
  <1>w WSet' = WSet
    BY <1>1, <1>p DEF WSet, MapPc, WaitPcs, WaitExits
  <1>q NotDone' = NotDone
    BY <1>1, <1>p DEF NotDone, MapPc, WaitPcs, WaitExits
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1 DEF DTSca, CStates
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
    BY <1>0, <1>1, <1>p DEF DWant
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>2 WP!WakeAll
    <2>1 CASE parked = {}
      <3>1 rpc' = rpc
        BY <1>1, <2>1, <1>0 DEF DTThr
      <3> QED
        BY <2>1, <3>1, <1>1 DEF WP!WakeAll, MRpc, MapWl, WaitExits
    <2>2 CASE parked # {}
      <3>1 MRpc' = [x \in Readers |-> IF x \in parked THEN "woken" ELSE MRpc[x]]
        BY <1>1 DEF MRpc, MapPc
      <3> QED
        BY <2>2, <3>1, <1>g, <1>1 DEF WP!WakeAll, MRpc, MapWl, WaitExits
    <2> QED
      BY <2>1, <2>2
  <1>a MCpc[k] = "siglock"
    BY <1>g DEF MCpc, MapSig
  <1>b MCpc' = [MCpc EXCEPT ![k] = "done"]
    BY <1>1, <1>0, CExcept DEF MapSig, DTSca
  <1>c MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc
    BY <1>1, <1>q DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>wl MapWl' = MapWl
    BY MapWlFree DEF CloserSigLock, WakeAll
  <1>d WP!CloserSigLock(k)
    BY <1>wl, <1>1, <1>2, <1>a, <1>b, <1>c, MOpConst DEF WP!CloserSigLock, WP!CGo, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
  <1> QED
    BY <1>D, <1>d DEF WP!Next, WP!Writers, WP!Closers, Closers, MapWl, WaitExits

LEMMA SCloserClose == ASSUME Inv, NEW k \in Closers, CloserClose(k), UNCHANGED spurious PROVE DInv' /\ [WP!Next]_WP!vars
  <1>0 DTBuf /\ DTSeq /\ DTSca /\ DTThr /\ DWriter /\ DBuf /\ DWait /\ DHold /\ DWant
    BY DEF Inv, DInv, DType
  <1>g cpc[k] = "close" /\ bl = None
    BY DEF CloserClose
  <1>1 closed' = TRUE /\ cpc' = [cpc EXCEPT ![k] = "sigread"] /\ buf' = buf /\ pos' = pos /\ avail' = avail /\ written' = written /\ taken' = taken /\ toff' = toff /\ nextByte' = nextByte /\ wpc' = wpc /\ rpc' = rpc /\ want' = want /\ cur' = cur /\ hold' = hold /\ left' = left /\ reads' = reads /\ wres' = wres /\ wclosed' = wclosed /\ eofAt' = eofAt /\ permits' = permits /\ waiters' = waiters /\ parked' = parked /\ wl' = wl /\ bl' = bl
    BY DEF CloserClose, CGo, ReaderVars, Sync
  <1>DTBuf DTBuf'
    BY <1>0, <1>1, FrDTBuf
  <1>DTSeq DTSeq'
    BY <1>0, <1>1, FrDTSeq
  <1>DTSca DTSca'
    BY <1>0, <1>1 DEF DTSca, CStates
  <1>DTThr DTThr'
    BY <1>0, <1>1, FrDTThr
  <1>DWriter DWriter'
    BY <1>0, <1>1, FrDWriter
  <1>DBuf DBuf'
    BY <1>0, <1>1, FrDBuf
  <1>DWait DWait'
    BY <1>0, <1>1, FrDWait
  <1>DHold DHold'
    BY <1>0, <1>1, FrDHold
  <1>DWant DWant'
    BY <1>0, <1>1, FrDWant
  <1>D DInv'
    BY <1>DTBuf, <1>DTSeq, <1>DTSca, <1>DTThr, <1>DWriter, <1>DBuf, <1>DWait, <1>DHold, <1>DWant DEF DInv, DType, MapPc, WaitPcs, WaitExits
  <1>2 MCpc' = [MCpc EXCEPT ![k] = "siglock"] /\ MCpc[k] = "close"
    BY <1>1, <1>g, <1>0, CExcept DEF MapSig, DTSca
  <1>3 MRpc' = MRpc /\ MHold' = MHold /\ MCalls' = MCalls /\ MWpc' = MWpc
    BY <1>1 DEF MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapPc, WaitPcs, WaitExits
  <1>4 WP!CloserClose(k)
    BY <1>g, <1>1, <1>2, <1>3, MOpConst DEF WP!CloserClose, WP!CGo, MRpc, MHold, MOp, MWpc, MCpc, MCalls, NotDone, MapWl, WaitExits, MapPc, WaitPcs
  <1> QED
    BY <1>D, <1>4 DEF WP!Next, WP!Closers, Closers, MapWl, WaitExits
=============================================================================
