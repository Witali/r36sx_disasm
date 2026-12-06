; Intel 80386 PRM LOOP, Jcc, 9.1/9.8; AMD APM v3 pp.184,204-205.
; Standalone 64 KiB reset ROM: thirteen 8192-case LOOP/JCXZ phases.
; NASM computes expected ECX and taken/not-taken results, not guest LOOP.
; The isolated CPL3/TF harness follows cpu386_jcc.asm; no DOS is involved.
cpu 386
bits 16
org 0
%ifndef LOOPS_PHASE
%define LOOPS_PHASE 0
%endif
%if LOOPS_PHASE < 0 || LOOPS_PHASE > 12
    %error Invalid LOOPS_PHASE
%endif
%define CASE_COUNT 8192
%assign DB_COUNT 16384
%assign FAULT_COUNT 0
%if LOOPS_PHASE = 4
    %assign DB_COUNT 12544
    %assign FAULT_COUNT 1920
%elif LOOPS_PHASE = 6
    %assign DB_COUNT 16384
    %assign FAULT_COUNT 3840
%elif LOOPS_PHASE = 11
    %assign DB_COUNT 16384
    %assign FAULT_COUNT 1920
%elif LOOPS_PHASE = 9
    %assign DB_COUNT 12544
    %assign FAULT_COUNT 3840
%elif LOOPS_PHASE = 10
    %assign DB_COUNT 12032
    %assign FAULT_COUNT 4352
%elif LOOPS_PHASE = 12
    %assign DB_COUNT 0
    %assign FAULT_COUNT 8192
%endif

%define ROM 0xf0000
%define PD 0x1000
%define PT 0x2000
%define GDT 0x3000
%define IDT 0x4000
%define STATE 0x5000
%define TSS 0x7000
%define KSTACK 0x9000
%define CODEBUF 0x40000
%define STACKBASE 0x20000
%define UESP 0x6100
%define KCODE 8
%define KDATA 16
%define UCODE16 (24|3)
%define UCODE32 (32|3)
%define USTACK (40|3)
%define TASK 48
%define CR2_SENTINEL 0x13579bdf
%define FLAGS_MASK 0x37fd7

%define ROW STATE
%define CODE32 STATE+4
%define OP32 STATE+8
%define ADDR32 STATE+12
%define INPUT_ECX STATE+16
%define KIND STATE+20 ; 0=LOOPNE, 1=LOOPE, 2=LOOP, 3=JCXZ/JECXZ.
%define TAKEN STATE+24
%define INPUT_FLAGS STATE+28
%define CODE_SEL STATE+32
%define PREFIX_BYTES STATE+36
%define LENGTH STATE+40
%define ENTRY_IP STATE+44
%define NEXT_IP STATE+48
%define TARGET_IP STATE+52
%define CODE_LIMIT STATE+56
%define EXPECT_VEC STATE+60
%define EXPECT_ERR STATE+64
%define EXPECT_IP STATE+68
%define EXPECT_FLAGS STATE+72
%define EXPECT_CR2 STATE+76
%define MISSING_PAGE STATE+80
%define FETCH_FAULT STATE+84
%define STEP STATE+88
%define GOT_VEC STATE+92
%define CHECK_ID STATE+96
%define GOT STATE+100
%define WANT STATE+104
%define TRAPS STATE+108
%define FAULTS STATE+112
%define EXPECT_ECX STATE+116
%define POST_ECX STATE+120

%macro DESC 4
    dw %2 & 0xffff, %1 & 0xffff
    db (%1>>16)&255, %3, ((%2>>16)&15)|%4, (%1>>24)&255
%endmacro

start:
    cli
    cld
    xor ax, ax
    mov ss, ax
    mov sp, KSTACK
    mov es, ax
    mov ax, 0xf000
    mov ds, ax
    mov si, descriptors
    mov di, GDT
    mov cx, descriptors_end-descriptors
    rep movsb
    lgdt [gdt_ptr]
    mov eax, cr0
    or al, 1
    mov cr0, eax
    jmp KCODE:setup

bits 32
setup:
    mov ax, KDATA
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov esp, KSTACK
    xor eax, eax
    mov edi, STATE
    mov ecx, 32
    rep stosd
    mov word [0xb8000], 0x0743 ; C, without a dependency on the video BIOS.
    mov edi, PD
    mov ecx, 2048
    rep stosd
    mov dword [PD], PT|7
    mov edi, PT
    mov eax, 7
    mov ecx, 256
.page:
    stosd
    add eax, 0x1000
    loop .page
    mov dword [PT+8*4], 0x8003
    xor eax, eax
    mov edi, TSS
    mov ecx, 26
    rep stosd
    mov dword [TSS+4], KSTACK
    mov word [TSS+8], KDATA
    mov word [TSS+102], 104
    mov ax, TASK
    ltr ax
    mov edi, IDT
    mov ecx, 50
    mov eax, (unexpected-$$)|(KCODE<<16)
    mov edx, 0x8e00
.gate:
    stosd
    xchg eax, edx
    stosd
    xchg eax, edx
    loop .gate
    mov word [IDT+8], db_handler
    mov word [IDT+13*8], gp_handler
    mov word [IDT+14*8], pf_handler
    mov byte [IDT+0x31*8+5], 0xee
    lidt [cs:idt_ptr]
    mov eax, PD
    mov cr3, eax
    mov eax, cr0
    or eax, 0x80000000
    mov cr0, eax
    mov edi, CODEBUF
    mov eax, 0x31cd31cd
    mov ecx, 0x20000/4
    rep stosd
    mov dx, 0x190
    mov al, 0xee ; Suppress per-instruction test386 tracing, not exceptions.
    out dx, al

case_begin:
    cld
    mov ax, KDATA
    mov ds, ax
    mov es, ax
    ; Only the two potentially absent code pages need restoring between rows.
    mov dword [PT+0x40*4], 0x40007
    mov dword [PT+0x50*4], 0x50007
    mov eax, cr3
    mov cr3, eax
    mov edi, STACKBASE+UESP-16
    mov eax, 0xcccccccc
    mov ecx, 8
    rep stosd
    mov dword [STEP], 0
    mov dword [FETCH_FAULT], 0
    mov dword [MISSING_PAGE], 0
    mov dword [EXPECT_VEC], 1
    mov dword [EXPECT_ERR], 0
    mov dword [EXPECT_CR2], CR2_SENTINEL
    ; Row bits: opcode[1:0], count[4:2], flags[9:5], AS[10],
    ; operand size[11], CS.D[12]. The count high half is deliberately varied.
    mov eax, [ROW]
    mov ecx, eax
    and ecx, 3
    mov [KIND], ecx
    mov edx, eax
    shr edx, 5
    and edx, 31
    mov ebx, [cs:flag_table+edx*4]
    mov edx, eax
    shr edx, 10
    and edx, 1
    mov [ADDR32], edx
    shl edx, 4 ; AF must be preserved, but never selects a branch.
    or ebx, edx
    mov edx, eax
    shr edx, 11
    and edx, 1
    mov [OP32], edx
    mov edx, eax
    shr edx, 12
    and edx, 1
    mov [CODE32], edx
    shl edx, 10
    or ebx, edx ; Exercise DF without affecting LOOP or JCXZ.
    mov [INPUT_FLAGS], ebx
    ; Oracle index = opcode + count*4 + address32*32 + ZF*64.
    mov ecx, eax
    and ecx, 31
    mov edx, eax
    shr edx, 5
    and edx, 32
    or ecx, edx
    shr eax, 1
    and eax, 64
    or ecx, eax
    shl ecx, 4
    mov eax, [cs:count_table+ecx]
    mov [INPUT_ECX], eax
    mov eax, [cs:count_table+ecx+4]
    mov [EXPECT_ECX], eax
    mov [POST_ECX], eax
    mov eax, [cs:count_table+ecx+8]
    mov [TAKEN], eax
    mov ecx, [CODE32]
    xor ecx, [OP32]
    mov edx, [CODE32]
    xor edx, [ADDR32]
    add ecx, edx
    mov [PREFIX_BYTES], ecx
    lea edx, [ecx+2] ; Prefixes, opcode and signed byte displacement.
    mov [LENGTH], edx
    mov eax, 0x1000
    mov ebx, 0x1040
    mov ecx, 0x1ffff
%if LOOPS_PHASE = 1
    mov eax, 0x1040
    mov ebx, 0x1000
%elif LOOPS_PHASE = 2
    mov eax, 0x11000
    mov ebx, 0x11040
%elif LOOPS_PHASE = 3
    mov eax, 0xfff0
    mov ebx, 0x10030
%elif LOOPS_PHASE = 4
    mov eax, 0x20
    mov ebx, 0xfffffff0
%elif LOOPS_PHASE = 5
    mov ecx, 0x1040
%elif LOOPS_PHASE = 6
    mov ecx, 0x103f
%elif LOOPS_PHASE = 9
    mov eax, 0xffd0
    mov ebx, 0x10040
%elif LOOPS_PHASE = 10
    mov eax, 0x10000
    sub eax, edx ; Fall-through is on a different page from the whole branch.
    mov ebx, 0xffc0
%elif LOOPS_PHASE = 11
    mov eax, 0x11000
    mov ebx, 0x11040
    mov ecx, 0x1103f
%elif LOOPS_PHASE = 12
    mov eax, 0x10000
    sub eax, [PREFIX_BYTES]
    dec eax ; First immediate byte is at the first absent address, 10000h.
%endif
    mov [ENTRY_IP], eax
    add eax, edx
    mov [NEXT_IP], eax
%if LOOPS_PHASE = 7
    lea ebx, [eax+127]
%elif LOOPS_PHASE = 8
    lea ebx, [eax-128]
%endif
    mov [TARGET_IP], ebx
    mov [CODE_LIMIT], ecx
    mov eax, UCODE16
    cmp dword [CODE32], 0
    je .selector
    mov eax, UCODE32
.selector:
    mov [CODE_SEL], eax
    and eax, ~7
    mov [GDT+eax], cx
    shr ecx, 16
    and byte [GDT+eax+6], 0xf0
    or [GDT+eax+6], cl
    mov edi, [ENTRY_IP]
    add edi, CODEBUF
    mov eax, [OP32]
    cmp eax, [CODE32]
    je .addr_prefix
    mov al, 0x66
    stosb
.addr_prefix:
    mov eax, [ADDR32]
    cmp eax, [CODE32]
    je .opcode
    mov al, 0x67
    stosb
.opcode:
    mov al, 0xe0
    add al, [KIND]
    stosb
    mov eax, [TARGET_IP]
    sub eax, [NEXT_IP]
    stosb
.encoded:
    ; Truncation and limit checks are conditional: never apply them to the
    ; not-taken sequential EIP, even with operand size 16 above 64 KiB.
    mov eax, [NEXT_IP]
    cmp dword [TAKEN], 0
    je .destination
    mov eax, [TARGET_IP]
    cmp dword [OP32], 0
    jne .limit
    and eax, 0xffff
.limit:
    cmp eax, [CODE_LIMIT]
    jbe .destination
    mov dword [EXPECT_VEC], 13
    mov eax, [ENTRY_IP]
.destination:
    mov [EXPECT_IP], eax
    cmp dword [EXPECT_VEC], 1
    jne .page_scenario
    mov byte [CODEBUF+eax], 0x90
.page_scenario:
%if LOOPS_PHASE = 9
    mov edx, [TARGET_IP]
    cmp dword [OP32], 0
    jne .missing_target
    and edx, 0xffff
.missing_target:
    add edx, CODEBUF
    and edx, ~0xfff
    mov [MISSING_PAGE], edx
    mov ecx, [TAKEN]
    mov [FETCH_FAULT], ecx
%elif LOOPS_PHASE = 10
    mov dword [MISSING_PAGE], CODEBUF+0x10000
    mov ecx, [TAKEN]
    xor ecx, 1
    mov [FETCH_FAULT], ecx
%elif LOOPS_PHASE = 12
    ; This overrides the provisional post-branch oracle: the immediate fetch
    ; fails before decrement or either branch outcome.
    mov dword [MISSING_PAGE], CODEBUF+0x10000
    mov dword [EXPECT_VEC], 14
    mov dword [EXPECT_ERR], 4
    mov dword [EXPECT_CR2], CODEBUF+0x10000
    mov eax, [ENTRY_IP]
    mov [EXPECT_IP], eax
%endif
    mov eax, [MISSING_PAGE]
    test eax, eax
    jz .expected_flags
    shr eax, 12
    mov dword [PT+eax*4], 0
.expected_flags:
    mov eax, [INPUT_FLAGS]
    cmp dword [EXPECT_VEC], 1
    je .save_flags
    ; A fault on the branch itself must be restartable without a second
    ; decrement. A later target-fetch fault instead retains committed ECX.
    mov edx, [INPUT_ECX]
    mov [EXPECT_ECX], edx
    or eax, 0x10000
.save_flags:
    mov [EXPECT_FLAGS], eax
%ifdef LOOPS_BAD_ORACLE
    xor dword [EXPECT_IP], 1
%endif
%ifdef LOOPS_BAD_COUNT_ORACLE
    xor dword [EXPECT_ECX], 1
%endif
    mov eax, cr3
    mov cr3, eax
    mov eax, CR2_SENTINEL
    mov cr2, eax
    xor eax, eax
    mov dr6, eax
    push dword USTACK
    push dword UESP
    push dword [INPUT_FLAGS]
    push dword [CODE_SEL]
    push dword [ENTRY_IP]
    xor eax, eax
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov eax, 0x11223344
    mov ecx, [ss:INPUT_ECX]
    mov edx, 0x33445566
    mov ebx, 0x44556677
    mov ebp, 0x55667788
    mov esi, 0x66778899
    mov edi, 0x778899aa
    iretd

db_handler:
    push dword 0
    mov dword [ss:GOT_VEC], 1
    jmp check_frame
gp_handler:
    mov dword [ss:GOT_VEC], 13
    jmp check_frame
pf_handler:
    mov dword [ss:GOT_VEC], 14
check_frame:
    pushad
    mov ebp, esp
    mov dword [ss:CHECK_ID], 1
    mov eax, [ss:GOT_VEC]
    mov edx, [ss:EXPECT_VEC]
    call equal
    mov eax, [ss:ebp+32]
    mov edx, [ss:EXPECT_ERR]
    call equal
    mov dword [ss:CHECK_ID], 2
    mov eax, [ss:ebp+36]
    mov edx, [ss:EXPECT_IP]
    call equal
    mov eax, [ss:ebp+40]
    mov edx, [ss:CODE_SEL]
    call equal
    mov dword [ss:CHECK_ID], 3
    mov eax, [ss:ebp+44]
    and eax, FLAGS_MASK
    mov edx, [ss:EXPECT_FLAGS]
    and edx, FLAGS_MASK
    call equal
    mov eax, cr2
    mov edx, [ss:EXPECT_CR2]
    call equal
    mov dword [ss:CHECK_ID], 4
    xor ecx, ecx
.gpr:
    cmp ecx, 3
    je .skip_sp
    mov eax, [ss:ebp+ecx*4]
    mov edx, [cs:init_gprs+ecx*4]
    cmp ecx, 6 ; PUSHAD's saved ECX slot varies per oracle row.
    jne .check_gpr
    mov edx, [ss:EXPECT_ECX]
.check_gpr:
    call equal
.skip_sp:
    inc ecx
    cmp ecx, 8
    jb .gpr
    mov eax, [ss:ebp+48]
    mov edx, UESP
    call equal
    mov eax, [ss:ebp+52]
    mov edx, USTACK
    call equal
    mov dword [ss:CHECK_ID], 5
    xor eax, eax
    xor edx, edx
    mov ax, ds
    call equal
    mov ax, es
    call equal
    mov ax, fs
    call equal
    mov ax, gs
    call equal
    mov dword [ss:CHECK_ID], 6
    mov edi, STACKBASE+UESP-16
    mov ecx, 8
.stack:
    mov eax, [ss:edi]
    mov edx, 0xcccccccc
    call equal
    add edi, 4
    loop .stack
    cmp dword [ss:GOT_VEC], 1
    jne .fault_done
    inc dword [ss:TRAPS]
    mov eax, dr6
    and eax, 0x400f
    mov edx, 0x4000
    call equal
    inc dword [ss:STEP]
    cmp dword [ss:STEP], 1
    jne .next
    cmp dword [ss:FETCH_FAULT], 0
    jne .next_fetch_fault
    inc dword [ss:EXPECT_IP]
    jmp .resume
.next_fetch_fault:
    ; The branch already retired at the checked EIP. Now observe its fetch
    ; without TF, distinguishing this #PF from an early fault on LOOP/JCXZ itself.
    mov dword [ss:EXPECT_VEC], 14
    mov dword [ss:EXPECT_ERR], 4
    mov eax, [ss:EXPECT_IP]
    add eax, CODEBUF
    mov [ss:EXPECT_CR2], eax
    and dword [ss:ebp+44], ~0x100
    and dword [ss:EXPECT_FLAGS], ~0x100
    or dword [ss:EXPECT_FLAGS], 0x10000
.resume:
    popad
    add esp, 4
    iretd
.fault_done:
    inc dword [ss:FAULTS]
%if LOOPS_PHASE = 6 || LOOPS_PHASE = 11
    ; Repair the limited descriptor and retry the original instruction.
    ; IRETD reloads CS's hidden limit; the stacked ECX must still be input.
    mov eax, [ss:CODE_SEL]
    and eax, ~7
    mov word [ss:GDT+eax], 0xffff
    or byte [ss:GDT+eax+6], 1
    mov eax, [ss:TARGET_IP]
    cmp dword [ss:OP32], 0
    jne .retry_target
    and eax, 0xffff
.retry_target:
    mov [ss:EXPECT_IP], eax
    mov byte [ss:CODEBUF+eax], 0x90
    mov dword [ss:EXPECT_VEC], 1
    mov dword [ss:EXPECT_ERR], 0
    mov eax, [ss:INPUT_FLAGS]
    mov [ss:EXPECT_FLAGS], eax
    mov eax, [ss:POST_ECX]
    mov [ss:EXPECT_ECX], eax
    jmp .resume
%endif
.next:
    mov esp, KSTACK
    inc dword [ss:ROW]
    cmp dword [ss:ROW], CASE_COUNT
    jb case_begin
    mov dword [ss:CHECK_ID], 7
    mov eax, [ss:TRAPS]
    mov edx, DB_COUNT
    call equal
    mov eax, [ss:FAULTS]
    mov edx, FAULT_COUNT
    call equal
    mov esi, pass_msg
    call print
    mov al, 0xff
    out 0x80, al
    jmp halt
equal:
    cmp eax, edx
    jne failure
    ret
failure:
    mov [ss:GOT], eax
    mov [ss:WANT], edx
    mov esi, fail_msg
    call print
    mov eax, [ss:ROW]
    call hex32
    mov esi, check_msg
    call print
    mov eax, [ss:CHECK_ID]
    call hex32
    mov esi, step_msg
    call print
    mov eax, [ss:STEP]
    call hex32
    mov esi, got_msg
    call print
    mov eax, [ss:GOT]
    call hex32
    mov esi, want_msg
    call print
    mov eax, [ss:WANT]
    call hex32
    mov dx, 0x191
    mov al, 10
    out dx, al
    mov al, 0xfe
    out 0x80, al
halt:
    cli
    hlt
    jmp halt
unexpected:
    mov dword [ss:CHECK_ID], 8
    mov eax, [ss:esp]
    xor edx, edx
    jmp failure
print:
    ; DF belongs to the tested state; logging must work with either value.
    mov al, [cs:esi]
    inc esi
    test al, al
    jz .done
    mov dx, 0x191
    out dx, al
    jmp print
.done:
    ret
hex32:
    mov ebx, eax
    mov ecx, 8
.digit:
    rol ebx, 4
    mov eax, ebx
    and eax, 15
    mov al, [cs:digits+eax]
    mov dx, 0x191
    out dx, al
    loop .digit
    ret

align 4
init_gprs: dd 0x778899aa,0x66778899,0x55667788,UESP
           dd 0x44556677,0x33445566,0x22334455,0x11223344
flag_table:
; Packed flag inputs are CF,PF,ZF,SF,OF. Every flag survives the branch.
%assign f 0
%rep 32
    dd 0x102 | (f&1) | ((f&2)<<1) | ((f&4)<<4) | ((f&8)<<4) | ((f&16)<<7)
%assign f f+1
%endrep
count_table:
; Eight inputs distinguish CX from ECX, underflow, borrow and high-half
; preservation. Four dwords per row: input ECX, final ECX, branch, reserved.
%assign z 0
%rep 2
%assign a 0
%rep 2
%assign n 0
%rep 8
%if n = 0
%assign input 0
%elif n = 1
%assign input 1
%elif n = 2
%assign input 2
%elif n = 3
%assign input 0x10000
%elif n = 4
%assign input 0x10001
%elif n = 5
%assign input 0x7fffffff
%elif n = 6
%assign input 0x80000000
%else
%assign input 0xffffffff
%endif
%assign k 0
%rep 4
%assign selected input
%if a = 0
%assign selected (input & 0xffff)
%endif
%assign output input
%assign take (selected = 0)
%if k <> 3
%assign selected ((selected-1) & 0xffffffff)
%if a = 0
%assign selected (selected & 0xffff)
%assign output ((input & 0xffff0000) | selected)
%else
%assign output selected
%endif
%assign take ((selected <> 0) && ((k = 2) || ((k = 1) && z) || ((k = 0) && !z)))
%endif
    dd input, output, take, 0
%assign k k+1
%endrep
%assign n n+1
%endrep
%assign a a+1
%endrep
%assign z z+1
%endrep
align 8
descriptors:
    dq 0
    DESC ROM,0xffff,0x9a,0x40
    DESC 0,0xfffff,0x92,0xc0
    DESC CODEBUF,0x1ffff,0xfa,0
    DESC CODEBUF,0x1ffff,0xfa,0x40
    DESC STACKBASE,0xfffff,0xf2,0xc0
    DESC TSS,103,0x89,0
descriptors_end:
gdt_ptr: dw descriptors_end-descriptors-1
         dd GDT
idt_ptr: dw 50*8-1
         dd IDT
digits: db '0123456789ABCDEF'
pass_msg: db 'CPU386 LOOPS PASS phase=', '0'+LOOPS_PHASE/10, '0'+(LOOPS_PHASE % 10), ' cases=8192',10,0
fail_msg: db 'CPU386 LOOPS FAIL phase=', '0'+LOOPS_PHASE/10, '0'+(LOOPS_PHASE % 10), ' case=',0
check_msg: db ' check=',0
step_msg: db ' step=',0
got_msg: db ' got=',0
want_msg: db ' want=',0
times 0xfff0-($-$$) db 0xff
bits 16
    jmp 0xf000:start
times 0x10000-($-$$) db 0xff
