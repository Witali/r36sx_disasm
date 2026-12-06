# x86 Audit Status

Snapshot: 2026-12-06, current `single-loop` working tree. This preserves the
status discussed with the user; [TODO_X86_SOURCE_AUDIT.md](TODO_X86_SOURCE_AUDIT.md)
remains the detailed backlog, evidence and documentation index.

There are 33 numbered findings: **7 closed and 26 open** (15 P1, 11 P2).
Several open items are partially fixed. There are also **13 investigations**
that must not be counted as confirmed defects. These are finding counts, not
counts of incorrect instructions: shared helpers affect multiple opcodes,
and one opcode can have several findings. The scope includes 8086, 286, 386,
x87 integration and emulator diagnostics, not just 386 integer instructions.

## Open Findings

| ID | Priority | Remaining scope |
| --- | --- | --- |
| X86-04 | P1 | Complete fault restart state beyond the instruction-abort boundary |
| X86-05 | P1 | Stack rollback: compound operations, segment POP, fixed-16 cores, split accesses |
| X86-07 | P1 | Remaining REP fault/progress, mode, split-element and interrupt cases |
| X86-08 | P1 | Preserve segment-register identity, not only selector equality |
| X86-09 | P1 | Distinguish instruction fetch from data reads through CS |
| X86-10 | P1 | Real/v86 segment limits and retained hidden-cache state |
| X86-11 | P1 | Remaining CALL/RET target widths and real/v86 transfers |
| X86-12 | P1 | Remaining transfer target-limit checks and fault priority |
| X86-13 | P1 | Destination privilege for call-gate stack writes |
| X86-14 | P1 | Save outgoing TSS on task-return IRET |
| X86-15 | P1 | Incoming-task validation and exception context |
| X86-16 | P1 | Fault on IRET to a more privileged RPL |
| X86-17 | P2 | Distinguish current NT from NT in the IRET frame |
| X86-19 | P1 | IDT descriptor validation and check ordering |
| X86-20 | P1 | Clear live NT on interrupt/trap-gate entry |
| X86-21 | P2 | Signed memory bit indexes for BT/BTS/BTR/BTC |
| X86-24 | P2 | Segmented six-byte SGDT/SIDT/LGDT/LIDT operands and atomic loads |
| X86-25 | P2 | Reject LOCK CMP in group 1 on 386 |
| X86-26 | P2 | Wrap BX+AL for address-size-16 XLAT |
| X86-27 | P2 | 8086-specific return IP for divide interrupts |
| X86-28 | P2 | Total instruction-length limit |
| X86-29 | P2 | RF retirement and remaining debug-fault/task-gate cases |
| X86-30 | P2 | Data-read breakpoints, GD and task-switch debug behavior |
| X86-31 | P2 | Descriptor accessed-bit writeback |
| X86-32 | P1 | x87 operands through CPU segmentation and paging |
| X86-33 | P2 | Remaining diagnostic memory-read side effects and translation |

## Closed Findings

X86-01/02 (host IDIV overflow), X86-03 (XCHG address aliases), X86-06
(REP addr16 index wrap), X86-18 (IRET flag restoration privilege), X86-22
(INS/OUTS address size), X86-23 (invalid ModRM forms). Closing a specific
finding does not certify every form of the affected instruction.

## Investigations

CHECK-01..13 cover split-store side effects; LSS interrupt inhibition;
exception EXT provenance; oversized v86 IRETD targets; static TSS fields;
selector-instruction matrices; repeated/reserved prefixes; early 8086 IDIV
boundaries; linear-address wrap; IRQ/NMI/debug ordering; x87 generation and
precision; host C undefined behavior; and integrated all-mode coverage.

The LOOP/JCXZ improvements cover the protected-mode cases listed in the
detailed backlog, but do not close X86-11/12. Passing test386/test286 or
booting Doom is not a complete Intel/AMD instruction-conformance certificate. Intel's
generation-specific manuals take precedence over later AMD64 extensions;
the detailed backlog records the primary manuals used for each finding.
