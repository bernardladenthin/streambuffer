\* SPDX-FileCopyrightText: 2014-2026 Bernard Ladenthin <bernard.ladenthin@gmail.com>
\*
\* SPDX-License-Identifier: Apache-2.0

---------------------------- MODULE RefineWaitProof ----------------------------
(* This module puts the steps together; the definitions and shared lemmas *)
(* are in RefineWaitBase.tla, the steps in RefineWaitWriters.tla,          *)
(* RefineWaitReadersA.tla and RefineWaitReadersB.tla.                      *)
(***************************************************************************)
EXTENDS RefineWaitWriters, RefineWaitReadersA, RefineWaitReadersB, TLAPS

\* every step of StreamBuffer.tla keeps DInv and is a step of the abstraction or stutters
LEMMA Step == Inv /\ [Next]_vars => DInv' /\ [WP!Next]_WP!vars
  <1> SUFFICES ASSUME Inv, [Next]_vars PROVE DInv' /\ [WP!Next]_WP!vars
    OBVIOUS
  <1>1 CASE \E i \in Writers : WriterStep(i)
    <2> PICK i \in Writers : WriterStep(i)
      BY <1>1
    <2> QED
      BY SWriterWrite, SWriterSigRead, SWriterSigLock DEF WriterStep
  <1>2 CASE \E k \in Closers : CloserStep(k)
    <2> PICK k \in Closers : CloserStep(k)
      BY <1>2
    <2> QED
      BY SCloserClose, SCloserSigRead, SCloserSigLock DEF CloserStep
  <1>3 CASE \E r \in Readers : ReaderStep(r)
    <2> PICK r \in Readers : ReaderStep(r)
      BY <1>3
    <2> QED
      BY SReaderLock, SReaderInc, SReaderWaitLock, SReaderRet0, SReaderEof, SReaderWaitReturn, SReaderWaitExit, SReaderStart, SReaderFastClosed, SReaderReread, SReaderTest, SReaderWaitClosed, SReaderDecide, SReaderCopy, SReaderFinish, SReaderAcquire DEF ReaderStep
  <1>4 CASE UNCHANGED vars
    <2>1 DInv'
      BY <1>4 DEF vars, DInv, DType, DTBuf, DTSeq, DTSca, DTThr, DWriter, DBuf, DWait, DHold, DWant, InLen, WSet, NotDone, DTBuf, DTSeq, DTSca, DTThr, Inv, MapPc, WaitPcs, WaitExits
    <2>2 WP!vars' = WP!vars
      BY <1>4 DEF vars, WP!vars, MapPc, MapSig, NotDone, MapWl, WaitExits, WaitPcs
    <2> QED
      BY <2>1, <2>2
  <1>5 CASE \E r \in Readers : SpuriousWake(r)
    BY <1>5, SSpuriousWake
  <1> QED
    BY <1>1, <1>2, <1>3, <1>4, <1>5 DEF Next, ProtocolNext, Terminated

LEMMA InvInit == Init => Inv
  BY InitD, InitW, CA, WP!InitSafe DEF Inv

LEMMA InvStep == Inv /\ [Next]_vars => Inv'
  BY Step, CA, WP!StepSafe DEF Inv

\* the refinement, for any set of readers and any numbers of writers and closers
THEOREM Refinement == Spec => WP!CSpec
  <1>1 Spec => []Inv
    BY InvInit, InvStep, PTL DEF Spec
  <1>2 Inv /\ [Next]_vars => [WP!Next]_WP!vars
    BY Step
  <1> QED
    BY <1>1, <1>2, InitW, PTL DEF Spec, WP!CSpec, MapWl, WaitExits
=============================================================================
