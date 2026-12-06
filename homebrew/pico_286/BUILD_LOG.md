# pico-286 Build Log

## 2026-12-06 DOS4GW timedemo and VGA mode round trip verified

Verified `test_doom_timedemo.ps1` as documented in [tests/README.md](tests/README.md).
The test uses WSL mtools and private copies of the FreeDOS and Doom images;
neither source disk nor the active patch config was changed.

- MSVC x64 O2 debug build with `-DebugLog -NoPatchCopy`, normal BIOS,
  80386 at 50 MHz, 8 MiB RAM, optional INT 2Fh/XMS shim disabled.
- The working-tree build first passed both runs (2134 game tics in 3064 and
  3015 real tics). A second build from `f13e5750` plus only the two VGA BIOS
  source edits excludes the pending LOOP/JCXZ changes. That build is 836608
  bytes, SHA256
  `EB53C07364E7ADFBB1699FCF21A96E2D446ECFB91E0EB93CA031C78214ED9211`.
  Defender found no threats in either EXE.
- Both runs on the isolated build completed demo3: **2134 game tics** in
  3211 and 2942 real tics. Each captured a nonblank RGB565 frame with
  CR0.PE=1 and VGA 13h, then the DOS completion marker with CR0.PE=0 and
  VGA 03h. The second run used the same FreeDOS session; no emulator reset
  or host-side VGA restore was performed.
- The trace contains two real-mode BIOS entries for AX=0013h and two
  13h-to-03h restores, with no protected INT 10h mode-setting fallback.
  An earlier check captured an all-black frame before Doom had drawn;
  the runner now waits for actual pixels instead of treating that as failure.
- `smoke_windows_build.ps1` also passed test386 and test286 (POST 80:FF)
  on the isolated build after scanning the ROMs. The test386 EE-output
  SHA256 was
  `F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.

Logs, text-page snapshots and frames are in the patch diagnostics directory
under `doom-timedemo-20261206-125959-205` and `compiler-dos4gw-bios-*`.
The test does not cover sound, MIPS, virtual-8086 BIOS reflection, or the
separate XMS lock/unlock gap. No patch executable was replaced.

## 2026-12-06 DOS4GW BIOS-entry investigation

The user requested integration before this candidate was fully verified.
Only committed `single-loop` work was merged into `main` (merge `baf616b4`,
branch catalog `9ac6f347`) and both branches were pushed. The following CPU
edits, existing LOOP work, and local patch configuration were excluded.

Removed the protected INT 10h mode-setting side effect experimentally. Intel
80386 PRM, INT, specifies IDT-gate delivery, not execution of a BIOS service.
The guest handler has not run when protected interrupt delivery returns.
The embedded XT ROM video entry is F000:F065 (`bios/pcxtbios.asm`); saved-vector
far calls can bypass the emulator's INT interception and reach its CGA code.
The candidate shares the VGA HLE service with that real-mode firmware entry
and returns using the existing IRET instruction. No protected-vector shortcut
is added. Unsupported services and test ROMs are not intercepted there.

Built with `build_pico_286_windows.ps1 -DebugLog -NoPatchCopy` (MSVC, existing
warnings). Initial build failed on an inherited GIT_CONFIG_COUNT environment
entry; setting it to 0 in the build process only allowed the build to finish.
Output `build/pico_286_win.exe`: 836608 bytes, SHA256
`8847d877869fc19e87a951fbabc89797e35d28a1e90a05c4a3990ea66bd796a6`.
`tools/scan-download.ps1` reported no threats before execution.

Temporary runner and logs are in the patch `diagnostics/` directory:
`run-doom-video.ps1`, `doom-no-fallback`, `doom-no-fallback-raw`,
`doom-bios-entry`, and `doom-bios-entry-90`. WSL mtools edited only cloned
`hdd.hdd`/`hdd2.hdd` images (partition offsets 32256/16384). The runner restores
the build configuration and never changes the user's patch config or disks.
Command in the guest: `doom -config min.cfg -timedemo demo3 -nosound`.
With INT 2F compatibility disabled, the no-fallback baseline stayed in text
mode; the candidate logged the real ROM entry with AX=0013. After 90 seconds,
the debug mailbox reported CR0=11h, PM=1, CS=0170h, video mode=13h and saved a
640x480 RGB565 frame. That initial test did not wait for demo completion.
The earlier run with the default XMS shim failed on unsupported lock/unlock
services; that is a separate issue, not evidence of a VGA failure.

Primary references: [Intel 80386 PRM, INT](https://www.ardent-tool.com/CPU/docs/Intel/386/manuals/prref386/INT.htm)
and [IBM VGA/XGA Technical Reference, May 1992 draft](https://bitsavers.trailing-edge.com/pdf/ibm/pc/cards/IBM_VGA_XGA_Technical_Reference_Manual_May92.pdf),
VGA sequencer, graphics controller, CRTC and programming sections.

## 2026-09-27 Cygwin MinGW build verified at 5dc93570

Rebuilt the requested native Windows variant using the existing compiler
selection from `08acb110`. `-Compiler MinGW` invokes Cygwin's
`x86_64-w64-mingw32-gcc/g++`; MSVC remains the default. No duplicate backend
or compiler-selection change was necessary. The build includes the current
uncommitted LOOP/JCXZ CPU edits, with build identity `5dc93570`, dirty=1.
Those CPU/test edits and the user's patch config were not modified or staged
as part of this compiler verification.

Commands from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/test386.bin
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/test286.bin
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-5dc93570-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-5dc93570-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
Copy-Item homebrew/pico_286/build/pico_286_win_mingw.exe patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe -Force
```

GCC 14.4.0 completed successfully with `-O2 -g -fno-strict-aliasing`, static
GCC/C++ support libraries and computed-goto dispatch. Existing warnings
remain; this was not a warning-cleanup pass. Defender reported no threats
in the EXE or either test ROM. No downloads or MIPS rebuild were needed.
Build output is in patch `diagnostics/build-mingw-5dc93570.log`.

`objdump -p` reports `pei-x86-64` with imports from dbghelp, GDI32, KERNEL32,
msvcrt, USER32 and WINMM only: no Cygwin or extra MinGW runtime DLLs. This
matches the cross-compiler/native-target distinction in the
[official Cygwin FAQ, section 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both smoke tests reached POST `80:FF`, returned register state and produced
a 640x480 RGB565 framebuffer. test386's frame was nonblank and its EE output
SHA256 matched the earlier compiler runs:
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
test286 reports through ports, so a blank frame is allowed. These checks
verify build/runtime operation, not complete instruction conformance.
Test diagnostics are under `diagnostics/compiler-cygwin-5dc93570-{386,286}/`.

Artifact: `homebrew/pico_286/build/pico_286_win_mingw.exe`, 3,319,738 bytes,
SHA256 `9C8C3C781DC4B24B87A19B83AD91242B482C2700C083FC8599E152626AAC8FCD`.
Copied under the same filename to the active patch, leaving its MSVC EXE
unchanged. The restored build config retains SHA256
`240420870457D4F65F4EAA29CB8031E56228EA721824DEC54F76615CF430DD3E`;
the untouched patch config retains SHA256
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.

## 2026-09-27 Wait for compiler-smoke process shutdown

Fixed `tests/smoke_windows_build.ps1` cleanup independently of the Jcc CPU
change. After the graceful-close timeout, `Stop-Process` could return before
the emulator released `test386-ee-output.txt`; the immediate `Get-FileHash`
then failed with a sharing violation even though POST FF and the framebuffer
checks had passed. Observed with both MSVC and GCC, tags
`jcc-general-msvc` / `jcc-general-mingw`; delayed reads returned the expected
SHA256 `f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.

The runner now performs a bounded `WaitForExit(5000)` after termination,
before reading results or launching another ROM. It still closes only the
process it created. Config restoration is in a nested `finally` so a cleanup
exception cannot skip it. No arbitrary sleep or sharing-error suppression
was added. Microsoft documents asynchronous termination and the need to wait:
[Process.Kill](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.kill),
[Process.WaitForExit](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.waitforexit).

Verification used the already scanned Jcc EXEs/ROMs listed below; no rebuild
or binary change was needed. `smoke_windows_build.ps1 -Exe <each EXE>` passes
with tags `jcc-general-msvc-wait` / `jcc-general-mingw-wait`, and both final
hashes match the above value. GCC test286 passes with tag `jcc-286-mingw`.
`test_cpu386_jcc.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe
-Tag jcc-cleanup -Phase 0 -VerifyOracle` passes all 8192 cases and rejects
the exact negative oracle, exercising failure cleanup too. Build config hash
is restored to `240420870457d4f65f4eaa29cb8031e56228ea721824dec54f76615cf430dd3e`;
the patch config is unchanged. A deliberately stuck shutdown was not injected.

## 2026-09-27 Jcc operand-size targets and conditional limit checks

Further partial X86-11/12 fix: all sixteen short/near Jcc forms now use
operand size, not CS.D, for taken-target truncation and validate CS.limit
before committing EIP. Not-taken branches preserve sequential EIP and do
not test their unused target. Displacement fetch still happens regardless
of the condition. The fixed-16-bit 8086/286 implementations are unchanged.
Authority: Intel 80386 PRM Jcc, 9.1/9.8 and 12.3; cross-check AMD APM vol.3
rev.3.19 pp.180-183. Links, the Intel HTML JLE transcription caveat, test
decoding and remaining scope are recorded in `tests/README.md`.

Added `tests/cpu386_jcc.asm` / `test_cpu386_jcc.ps1`: thirteen independently
assembled 8192-case phases (106496 total), 172032 checked #DB traps and
24576 checked #GP/#PF faults. NASM derives the condition truth table; guest
code checks target/fall-through EIP, following-NOP retirement, flags, GPRs,
selectors, SS:ESP, CR2, DR6 and canaries. An intentionally wrong expected
not-taken EIP tests the checker itself. During fixture development, changed
`JCC_PHASE%10` to `JCC_PHASE % 10` because NASM parsed `%10` as a macro
parameter; that assembly failure was not counted as a test run.

The pre-fix MSVC EXE (SHA256
`165be4b621c2c9655be220d1e5e3f0e9a4f19361b98e43f9033f4b3f96b25dd8`)
fails `-Phase 2` at case 401h: saved EIP=1040h instead of 11040h.
`-Phase 6` fails at case 1: #DB (1) instead of #GP (13). Baseline tags
are `jcc-before-width-02` and `jcc-before-limit-06`; evidence lives under
patch `diagnostics/compiler-<Tag>/pico_286.log`.

Build/test commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_jcc.ps1 -Tag jcc-msvc -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_jcc.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag jcc-mingw -VerifyOracle
```

Both compilers pass all thirteen phases and reject the deliberately incorrect
first EIP (1003h instead of 1002h). Regressions also pass with each EXE:
`test_cpu386_near_jmp.ps1` (3136 cases), `test_cpu386_faults.ps1` (42),
`test_cpu386_string_traps.ps1` (1128), `test_cpu386_io_strings.ps1` (2496),
and the far-transfer ROM (1152). Tags are
`jcc-{near-jmp,faults,string-traps,io-strings,far}-{msvc,mingw}`. The far ROM
was assembled with NASM `-f bin`, scanned and run through
`smoke_windows_build.ps1 -Rom homebrew/pico_286/build/cpu386_far.bin
-Seconds 120 -SuccessMessage 'CPU386 FAR PASS cases=1152'`.

General test386 reaches POST FF with unchanged EE-output SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
Both initial general runs hit a host script sharing violation while hashing
that file immediately after process termination, not a guest failure; a
later read confirmed the same hash. The cleanup race is fixed separately.
Both repeated general runs pass completely, tags `jcc-general-{msvc,mingw}-wait`.
test286 also passes with both EXEs via `smoke_windows_build.ps1 -CpuModel
80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS'
-AllowBlankFrame`, tags `jcc-286-{msvc,mingw}`. The shared runner cleanup
was additionally checked by rerunning Jcc phase 00 plus its negative oracle
(`-Tag jcc-cleanup -Phase 0 -VerifyOracle`) on GCC.

Builds use HEAD `300ffc8` plus this change (`dirty=1`): MSVC 14.51
`/O2 /MT /Zi`, switch dispatch; Cygwin MinGW-w64 GCC 14.4.0 `-O2 -g
-static`, computed goto. Existing warnings remain. Build logs:
patch `diagnostics/build-jcc-{msvc,mingw}.log`. Defender scans of both EXEs
reported no threats; the runner scans each generated ROM before execution.
MinGW `objdump -p` confirms `pei-x86-64` and imports only dbghelp, GDI32,
KERNEL32, msvcrt, USER32 and WINMM, with no Cygwin/GCC runtime DLL.

Artifacts under `homebrew/pico_286/build`:

| Artifact | Format / bytes | SHA256 |
| --- | --- | --- |
| `pico_286_win.exe` | Windows x86-64 PE, 835072 | `7917ad6ade0ca4e01ba46fc9c00a71549631464694d35544481165dbe4de48ba` |
| `pico_286_win_mingw.exe` | Windows x86-64 PE, 3319737 | `dc6d44c4281be53728e4c023e61f46b7f509c5ded6beeb49541ad333dd64d29e` |
| `pico_286_win.pdb` | MSVC symbols, 8249344 | `6fdf5652b36c623839720df7bd1cddddcdcef3c9c9a195884421e90d7141f205c` |
| `cpu386_jcc_00.bin` | Raw reset ROM, 65536 | `7b47b1504b4e25261ddde8470b4dfda8c86e6dbe2ece4d7b91a17145811e9741` |
| `cpu386_jcc_01.bin` | Raw reset ROM, 65536 | `0fc40d9e90b0a7fbc38a0921d0f31c76bd13306d5abb0532b865e76c203fb72b` |
| `cpu386_jcc_02.bin` | Raw reset ROM, 65536 | `5738e849be0b2f9d33cd81b2b9dfe57fe8fa4598e7916ef9822266c12441bec1` |
| `cpu386_jcc_03.bin` | Raw reset ROM, 65536 | `7c4d2d16fb5b492a57ae4e7730841a7de86d26cc53053c3fd728e51efdbcc6ea` |
| `cpu386_jcc_04.bin` | Raw reset ROM, 65536 | `eb5df455fcee726e8d9d512393ee1664629a71ace74ef0b6fe224fed2106f685` |
| `cpu386_jcc_05.bin` | Raw reset ROM, 65536 | `d0cc431cf1e90a7e3407b80b084326f6645e31053d7f21d564a392aa356bab09` |
| `cpu386_jcc_06.bin` | Raw reset ROM, 65536 | `d171cd2d0c9fa70348263cc9f0e56e8cc011dcbcd59e58465260f5ff59fabc49` |
| `cpu386_jcc_07.bin` | Raw reset ROM, 65536 | `d73a8756b37a686f532647e874e36b948ac6206a694c725bd3137251564294eb` |
| `cpu386_jcc_08.bin` | Raw reset ROM, 65536 | `4bae79c33f5718dac44f17347b9b22e80ac4a6368a360fc5ee43b355e1693b8d` |
| `cpu386_jcc_09.bin` | Raw reset ROM, 65536 | `dd80061e76e3f281ff24af02f2398fbd5f1ddf214c6ab362003954c38f1fbfa5` |
| `cpu386_jcc_10.bin` | Raw reset ROM, 65536 | `f35d3343a575a281fafe349a6515e9bde0027855d886da088f2869660637c0ed` |
| `cpu386_jcc_11.bin` | Raw reset ROM, 65536 | `1c4311b543d39bec131eec8f236291a4aed2d8e2205090aa09dce6ed58d93e2b` |
| `cpu386_jcc_12.bin` | Raw reset ROM, 65536 | `28c91732c2615932da69a71d2a8576165041a9cb9b2044138635f3ad6965405d` |
| `cpu386_jcc_bad_oracle.bin` | Deliberately failing ROM, 65536 | `0302a460c050f0d27324eeae9f0e86a18fbf736cd22e918de6d1d7d45eba46a1` |

Copied both verified EXEs and the MSVC PDB to the active patch directory;
all copy hashes match. No guest disk was attached/modified, no downloads
were needed, and no MIPS binary was rebuilt. Build config was restored
(SHA256 `240420870457d4f65f4eaa29cb8031e56228ea721824dec54f76615cf430dd3e`).
The user's patch config is unchanged
(`36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`).
Real/v86, further fetch/priority/prefix cases and CALL/RET/LOOP/JCXZ remain
open; this is not complete 386 instruction conformance.

## 2026-09-27 Near JMP widths, code limits and target fetch

Made concrete progress on X86-11/12 without closing the remaining transfer
families. Protected 386 EIP now retains its high bits independently of CS.D,
including sequential advancement and exception restart. The near-JMP paths
truncate by operand size before validating cached CS.limit and committing
EIP. They do not translate/prefetch the destination. The specialized 8086/286
cores and real/v86 handling remain unchanged; the old relative-transfer
helper explicitly retains its prior behavior for CALL/Jcc/LOOP until those
families receive their own target-size/limit tests.

References: Intel 80386 PRM JMP, 2.3.4.3, 16.1, 9.1/9.8 and 12.3; AMD APM
volume 3 revision 3.19, JMP (Near), pp.185-186. Vendor-authored manual links
and precise coverage/limitations are in `tests/README.md`.

Added `cpu386_near_jmp.asm` / `test_cpu386_near_jmp.ps1`: 3136 CPL3 cases,
4704 checked #DB traps and 784 checked #GP/#PF faults. The final ROM fails
on the pre-fix GCC EXE (SHA256
`45e27bbccb99caacb6973ac002dd02420cd37bf19b80944c2f879aced7de7dc3`)
at case 448: got saved EIP=1001h, expected 1040h, after losing high EIP on
entry to D=0 code at 11000h. Evidence: patch
`diagnostics/compiler-near-jmp-final-before/pico_286.log`.
An earlier MSVC baseline run produced the same failure. During fixture
development, corrected diagnostics to the existing private ASCII port 191h
and made the printer independent of guest DF. A development POST FF without
the exact pass message was rejected, not counted as success.

Final build/test commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_near_jmp.ps1 -Tag near-jmp-msvc-final -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_near_jmp.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag near-jmp-mingw-final -VerifyOracle
```

Both compilers pass every case and reject the deliberately wrong first EIP
(1041h instead of 1040h). Rerun regression scripts `test_cpu386_faults.ps1`
(42 cases), `test_cpu386_string_traps.ps1` (1128 cases) and
`test_cpu386_io_strings.ps1` (2496 cases) with each EXE; all pass.
Tags are `near-jmp-{faults,string_traps,io_strings}-{msvc,mingw}`.
Also assembled `cpu386_far.asm` with the local NASM `-f bin`, scanned it and
used `smoke_windows_build.ps1 -Rom homebrew/pico_286/build/cpu386_far.bin
-SuccessMessage 'CPU386 FAR PASS cases=1152'`; both EXEs pass, tags
`near-jmp-far-{msvc,mingw}`. Default test386 and test286 (`-CpuModel 80286
-Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS'
-AllowBlankFrame`) pass via the smoke runner, tags `near-jmp-general-*`
and `near-jmp-286-*`. test386 EE output remains SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.

Builds use `51cdc96d1a0e` plus this source change (`dirty=1`): MSVC 14.51
`/O2 /MT /Zi`, switch dispatch; Cygwin MinGW-w64 GCC 14.4.0 `-O2 -g
-static`, computed goto. Existing warnings remain. Full build logs are in
patch `diagnostics/build-near-jmp-{msvc,mingw}-final.log`; runtime evidence
is under `diagnostics/compiler-<Tag>/`. No downloads or MIPS build.
Defender scans of both final EXEs and generated ROMs reported no threats.

Final artifacts, all under `homebrew/pico_286/build`:

| Artifact | Format / bytes | SHA256 |
| --- | --- | --- |
| `pico_286_win.exe` | Windows x86-64 PE, 835072 | `165be4b621c2c9655be220d1e5e3f0e9a4f19361b98e43f9033f4b3f96b25dd8` |
| `pico_286_win_mingw.exe` | Windows x86-64 PE, 3319225 | `e54609039d6e3bdbf35dedf8fc50fd5c111f3c7fc41cea5c59941ec344676f3c` |
| `cpu386_near_jmp.bin` | Raw reset ROM, 65536 | `faf3d762cd6f5c64cac903a95c0621eeaf3267c6289775ba14c630ddb553b4c8` |
| `cpu386_near_jmp_bad_oracle.bin` | Deliberately failing ROM, 65536 | `f0a94b43bffa175d988c0cbb2c60966f551ad6c3fb805f2890e948a489fdc4a6` |

Copied both verified EXEs and the MSVC PDB into the active patch directory;
EXE copy hashes match. No disk image was attached or edited. Build config was
restored (SHA256 `240420870457d4f65f4eaa29cb8031e56228ea721824dec54f76615cf430dd3e`),
and the user's patch config remains untouched
(`36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`).
Real/v86, further operand faults/addressing modes and other transfer families
remain open; this is not full 386 instruction coverage.

## 2026-09-27 INS/OUTS address size and final REP trap

Fixed X86-22: INSB/INSW/OUTSB/OUTSW now select (E)SI/(E)DI/(E)CX with
the shared address-size helpers, including 16-bit wrapping and high-half
preservation. All six forms, including INSD/OUTSD, stop rewinding EIP after
the last REP element. The fixed-16 cores retain their specialized helpers.
No device, I/O permission, or 8086 opcode-availability behavior was changed.

Added `tests/cpu386_io_strings.asm` and `test_cpu386_io_strings.ps1`: 2496
CPL3 cases / 6144 TF traps / 768 permission faults. The matrix covers code,
address and operand widths, DF, REP count selection/termination, FS/GS/SS
overrides, index wrap, TSS permission bits, absent bitmap, IOPL bypass,
zero-count null operands and permission removal after one element. It checks
GPRs, flags, exact frames, guarded memory and four observable DMA register
bytes. DMA stays masked. The ECX=10000h case checks only its first element;
other remaining scope is listed explicitly in `tests/README.md`.

Authority: Intel 80386 PRM INS, OUTS, REP, 8.3.2 and 12.3, cross-checked
against AMD APM vol.3 rev.3.19 table 1-4 / INSx / OUTSx. Exact vendor-manual
mirror links are recorded in the test README. The fixture uses the current
Pico adjacent-byte port model; it is not an ISA bus-timing conformance test.

Before/after evidence:

- The pre-fix GCC EXE from `61c1973` fails case 0/check 7/step 1: addr32
  INSB leaves CCh at the intended destination, expected 78h.
- The same matrix reordered with `-DIO_STRINGS_FIRST_ADDRESS=16` fails old
  case 2/check 2/step 1: final REP INSB saves EIP=0, expected 2.
- Initial MSVC build with I/O fixes (log `build-io-strings-msvc.log`) reached
  case 7 and exposed the separate RF defect, fixed in `c9070e9`.
- Both final MSVC/switch and GCC/computed-goto builds pass all 2496 cases.
  Both reject the deliberately wrong port-byte oracle at case 0/check 8,
  got 78h versus 79h. This is an expected negative test, not a timeout.

Commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_io_strings.ps1 -Tag io-strings-rf-msvc -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_io_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag io-strings-rf-mingw -VerifyOracle
& tools/nasm-3.01-win64/nasm-3.01/nasm.exe -f bin -DIO_STRINGS_FIRST_ADDRESS=16 homebrew/pico_286/tests/cpu386_io_strings.asm -o homebrew/pico_286/build/cpu386_io_strings_addr16_first.bin
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/cpu386_io_strings_addr16_first.bin
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/io-strings-before.exe -Tag io-final-ip-before -Rom homebrew/pico_286/build/cpu386_io_strings_addr16_first.bin -SuccessMessage 'CPU386 IO STRINGS PASS cases=2496'
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_string_traps.ps1 -Tag io-memory-traps-msvc -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_string_traps.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag io-memory-traps-mingw -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_faults.ps1 -Tag io-rf-compare-faults-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag io-rf-compare-faults-mingw
```

All positive runs passed, including 1128 memory-string TF cases and their
negative final-EIP oracle, and 2592 comparison fault/retry cases per compiler.
The RF entry below records the build commands, 42-case fault tests, general
test386/test286 checks, EXE sizes/hashes and existing warnings. Builds contain
both fixes (`bc08dec` plus RF and I/O work, dirty=1). NASM 3.01 ROMs are each
65536 bytes; Defender found no threats before execution. ROM SHA256 values:

- `cpu386_io_strings.bin`:
  `8E65224FC632A4843F11103E32C9E4983816E453973939B7B9A51B71E9A9B4C4`.
- `cpu386_io_strings_bad_oracle.bin`:
  `054438543D1E6C2F26FEFB79FDCEB417E93D31BD5D8B9819CC8B8D2574434E67`.
- `cpu386_io_strings_addr16_first.bin`:
  `1F9F34EB9C9A136A8E513259E12144F619DF11E883436EA0BA9BF8FB170C5BE5`.

Test logs/frames are in patch `diagnostics/compiler-<Tag>/`. Reassembling
the final source after adding the optional row-order macro produced the same
default ROM hash as the tested one. Copied both EXEs and the MSVC PDB into
the active patch; EXE hashes match the RF entry below. Patch config stayed
at SHA256 `36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`;
restored build config stayed at
`240420870457D4F65F4EAA29CB8031E56228EA721824DEC54F76615CF430DD3E`.
No disk images or MIPS artifacts were changed. X86-07/X86-29 and the overall
instruction-conformance goal remain open.

## 2026-09-27 RF in non-debug fault gate frames

The new I/O-string regression exposed a missing RF bit in #GP's saved
EFLAGS. `r36sx_cpu_protected_interrupt` now sets RF in 32-bit gate images
for non-debug CPU faults, using exception-delivery provenance so a software
INT with the same vector is not mistaken for a fault. 286 word frames and
the live handler flags are unchanged. X86-29 remains open for RF retirement,
mixed #DB provenance and task-gate saved state.

Expanded `cpu386_faults.asm` to require RF for #UD/#GP/#PF, and added two
software INT 13 controls with CS.D=0/1 (42 cases total). The runner now scans
its ROM. Final ROM fails the pre-fix GCC EXE at the first #UD, then passes
both rebuilt MSVC and GCC interpreters, including both RF-clear INT controls.
The preceding 40-case development ROM also reproduced and then passed.
The new I/O test separately exposed #GP saved flags `00000BD7`, expected
`00010BD7`, before this fix.

Authority: Intel 80386 PRM 9.1 and
[12.3.1.1](https://www.scs.stanford.edu/05au-cs240c/lab/i386/s12_03.htm);
cross-checked [AMD APM vol.2 rev.3.25 section 8.2.2](https://kib.kiev.ua/x86docs/AMD/AMD64/24593_APM_v2-r3.25.pdf).
These are vendor-authored documents hosted on mirrors. Modern AMD #DB RF
semantics are not substituted for the original Intel 386 behavior.

Commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag fault-rf-controls-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag fault-rf-controls-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/io-strings-before.exe -Tag fault-rf-controls-before
```

Baseline EXE SHA256 is
`6A1B67E9CC7B63151C7FCAC0481C258A62B9FD475B8892405AD15D5A277319DF`.
Both current builds include the separately pending INS/OUTS fixes as well
as RF, on `bc08dec`, dirty=1. MSVC uses `/O2 /MT /Zi` and switch dispatch;
GCC 14.4.0 uses `-O2 -g -static` and computed goto. Existing warnings remain.
Build logs: patch `diagnostics/build-io-strings-rf-{msvc,mingw}.log`.
Tests: `diagnostics/compiler-fault-rf-controls-{before,msvc,mingw}/`.
Defender reported no threats for both rebuilt EXEs and the final ROM.

Artifacts under `homebrew/pico_286/build`:

- `cpu386_faults.bin`: 65536-byte raw reset ROM, SHA256
  `4343D2B6875290F7A3225F24E0719FDBD3A1DF857CD39D761ECED1865858FDA4`.
- `pico_286_win.exe`: 833024-byte Windows x86-64 PE, SHA256
  `31B4DB7BD9ACBB3F55564BB2AC65A0306B5D854B403194ABAF08C70E644E2B20`.
- `pico_286_win_mingw.exe`: 3349314-byte Windows x86-64 PE, SHA256
  `45E27BBCCB99CAACB6973AC002DD02420CD37BF19B80944C2F879ACED7DE7DC3`.

Also ran `smoke_windows_build.ps1` on each EXE with tags
`io-rf-general-{msvc,mingw}` (default test386) and `io-rf-286-{msvc,mingw}`
(`-CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage
'test386: PASS' -AllowBlankFrame`). All four passed POST 80:FF. test386's
EE-output SHA256 remains
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
No guest disks or user patch settings were touched. Deployment is deferred
until the separate I/O-string change is finalized.

## 2026-09-27 Cygwin MinGW build verified at 61c1973

The requested backend is already present in `build_pico_286_windows.ps1`
(`08acb110`): `-Compiler MinGW` selects Cygwin's
`x86_64-w64-mingw32-gcc/g++`; MSVC remains the default. No duplicate backend
or CPU changes were needed. Rebuilt the current committed source with GCC
14.4.0, `-O2 -g`, computed goto enabled and `-static` at link time.

Commands from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
& tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-61c1973-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-61c1973-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
Copy-Item -LiteralPath homebrew/pico_286/build/pico_286_win_mingw.exe -Destination patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe -Force
```

Build succeeded with existing warnings (including upstream FPU return-value
and uninitialized-variable warnings); this is not a warning-clean build.
Output is Windows PE x86-64, 3345177 bytes, SHA256
`6A1B67E9CC7B63151C7FCAC0481C258A62B9FD475B8892405AD15D5A277319DF`.
Defender found no threats before execution. `objdump -p` lists only dbghelp,
GDI32, KERNEL32, msvcrt, USER32 and WINMM imports: no Cygwin or extra MinGW
runtime DLL. This matches the native cross-compiler distinction in the
[Cygwin FAQ, section 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both test386 and test286 reached POST `80:FF`; debug-register requests and
640x480 RGB565 framebuffer readback passed. test386's frame was nonblank;
its EE-output hash remains
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
These smoke checks do not establish full CPU conformance or application
coverage. No guest disks were attached. Diagnostics are in the active patch's
`diagnostics/build-mingw-61c1973.log` and
`diagnostics/compiler-cygwin-61c1973-{386,286}/`.

Deployed EXE hash matches the build output; the MSVC EXE was not replaced.
Build provenance is `61c1973`, dirty only due to the user's patch config.
That config remains untouched at SHA256
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.
The temporary test config was restored; its hash before and after is
`240420870457D4F65F4EAA29CB8031E56228EA721824DEC54F76615CF430DD3E`.

## 2026-09-27 REP last-iteration single-step instruction pointer

Fixed count exhaustion in CMPSB/W/D, SCASB/W/D and LODSB/W/D. The handlers
previously rewound IP even after CX/ECX reached zero, causing the final #DB
trap to report REP again and exposing an extra empty iteration. Only an
unfinished repetition now rewinds; ZF exits and zero-count entry are retained.
Comments explain the retirement boundary in the shared and operand32 paths.

Added `tests/cpu386_string_traps.asm` and its bounded Windows runner. The
1128-case CPL3 matrix checks 4440 TF traps across five memory-string families,
CS.D/operand/address sizes, DF, count and comparison-ZF termination. Addr32
operands exceed 64 KiB, addr16 uses nonzero upper-half sentinels, and zero
REP uses null data selectors. Every trap checks independent expected GPRs,
flags, frame, selectors, DR6 and source/destination memory with guard elements.
The final IRETD disables TF, then INT 30h verifies exact completion/trap count.

The final ROM fails the old GCC EXE built at `abe8eda` (SHA256
`8A38B36F3092513F20A5659AA0D781FFC74EFB9A1CB304704C42AA42A6F03A5A`)
at case 12/check 2/step 1: REP LODSB saves EIP=0, expected 2. Both rebuilt
MSVC and GCC EXEs pass. Both reject a deliberately wrong final-EIP oracle
at case 2/check 2/step 1, got 2, wanted 0. The earlier development ROM
produced the same baseline failure; final evidence is in
`diagnostics/compiler-string-traps-final-before/`.

Checked vendor-authored Intel 80386 PRM 9.1, 12.3.1.4, REP and LODS,
Intel 80386 B1 erratum 5 (1987-09-01), and AMD APM vol.2 rev.3.25 sections
3.1/13.1.3.2/13.1.4. Sources, the early stepping distinction and the AMD TF
wording inconsistency are recorded in `tests/README.md`. Corrected its old
"PRM 9.3 restart" link to 9.1: 9.3 describes interrupt priority, not exception
classes. Also consulted Intel 286 PRM section 3.7.2's CX-zero termination
rule via [manual transcription](https://dokumen.pub/80286-and-80287-programmers-reference-manual-p-7869156.html).
The shared byte/word paths still compile for 8086/286; test286 was rerun,
but this matrix does not establish full earlier-generation TF compatibility.
X86-07 stays open for other fault, mode, watchpoint and interrupt cases.

Commands (repository root; test runners attach no disks):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_string_traps.ps1 -Tag string-traps-msvc-final -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_string_traps.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag string-traps-mingw-final -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_faults.ps1 -Tag string-traps-faults-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag string-traps-faults-mingw-retry
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_strings.ps1 -Tag string-traps-normal-msvc -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag string-traps-normal-mingw -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag string-traps-general-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag string-traps-general-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag string-traps-286-msvc -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag string-traps-286-mingw -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

All listed final runs passed: 2592 comparison-fault and 10752 normal-comparison
cases per compiler, including wrong-CF oracle rejection; test386 and test286
reach POST `80:FF`. test386 EE-output hash remains
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
An earlier GCC fault run was interrupted without completion; after confirming
its process/session were gone, restored the generated build config from the
source default and reran as `string-traps-faults-mingw-retry`. Final build
config matches its source byte-for-byte. User patch config was never changed.

Provenance: `971ce59` plus this CPU change, dirty=1. NASM 3.01 raw reset ROMs;
MSVC 14.51 `/O2 /MT /Zi` switch dispatch; GCC 14.4.0 `-O2 -g -static` computed
goto. Both builds succeeded with existing warnings, recorded in active patch
`diagnostics/build-string-traps-{msvc,mingw}.log`. Test diagnostics use
`diagnostics/compiler-<Tag>/`. Defender / `tools/scan-download.ps1` reported
no threats for both EXEs and the positive/negative ROMs before execution.

Artifacts in `homebrew/pico_286/build`, size and SHA256:

- `cpu386_string_traps.bin`: 65536 bytes, raw F0000h reset ROM,
  `9E0EF9559EDA87FB9DACED806793DD1AFCAD08FC12E8E142F2DB485A82FE6388`.
- `cpu386_string_traps_bad_oracle.bin`: 65536 bytes, deliberately wrong oracle,
  `87A91EB49D6A9F5774D2F9A8FB406FE8C83F32D313CE6CCAA122F86F2EA1D092`.
- `pico_286_win.exe`: 833024 bytes, Windows x86-64 PE,
  `220FFA0BE8D65AACDDF5E79DF69000194536E20445D9C61259D96B2B49AAF2D9`.
- `pico_286_win_mingw.exe`: 3345177 bytes, Windows x86-64 PE,
  `1B7E264EF75D49F6FC4361F318A8DD7C14CB7057A8D437C0F523D4B43C1ADBB1`.

Copied both EXEs and the MSVC PDB to the active patch folder; EXE hashes
match. The user's patch config stayed at SHA256
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`
and is excluded from this commit. This is a regression milestone, not a claim
that every 386 instruction or operating mode is fully tested.

## 2026-09-27 Requested Cygwin MinGW build at abe8eda

Verified the existing `-Compiler MinGW` backend from `08acb110`; it already
uses Cygwin's `x86_64-w64-mingw32-gcc/g++`, with MSVC still the default.
No duplicate backend or CPU changes were needed for this request.

Commands from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
& tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-abe8eda-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-abe8eda-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

GCC 14.4.0 built successfully with `-O2 -g -static`, computed goto enabled.
Existing compiler warnings remain; this was not a warning-cleanup pass.
Build provenance is `abe8eda`, dirty only because of the unchanged user-local
patch config. Output is PE x86-64, 3340106 bytes, SHA256
`8A38B36F3092513F20A5659AA0D781FFC74EFB9A1CB304704C42AA42A6F03A5A`.
Defender reported no threats before execution. Imports are dbghelp, GDI32,
KERNEL32, msvcrt, USER32 and WINMM only. No Cygwin or extra MinGW runtime
DLL is imported, consistent with the rechecked
[official Cygwin FAQ 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both smoke runs passed POST `80:FF`, debug-register requests and framebuffer
readback. test386 produced a nonblank 640x480 RGB565 frame and the established
EE-output hash `F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
These checks do not claim full CPU conformance or DOS application coverage.
No guest disks were attached. Build and test diagnostics are under the active
patch's `diagnostics/build-cygwin-abe8eda.log` and
`diagnostics/compiler-cygwin-abe8eda-{386,286}/`.

Copied the named EXE to
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe`;
build and deployed hashes match. MSVC artifacts were not replaced. Patch
config SHA256 stayed
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.

## 2026-09-27 REP CMPS/SCAS fault-time EFLAGS restoration

Completed `tests/cpu386_compare_faults.asm` and its runner: 2592 CPL3
cases covering CS16/32, operand/address widths, DF, REPE/REPNE, source or
destination #GP/#PF after 0/2/1025 successful comparisons, zero-count and
non-REP controls, and a TF trap after the first comparison. The fault
handler changes stacked flags, deliberately re-faults before repair, then
retries through IRETD. Buffers, guards, registers, progress, exception
frames, CR2 and DR6.BS are checked. The live `micro_exec=100` budget is
checked by the runner, proving that the long case spans interpreter calls.

Baseline GCC EXE from `02a5c13` failed the new ROM at case 0/check 3:
saved EFLAGS `244h` instead of masked entry EFLAGS `AD5h`. Earlier MSVC
baseline evidence is in `diagnostics/compiler-compare-faults-before/`.
The final expanded-ROM baseline is in
`diagnostics/compiler-compare-faults-before-2592/`.

The 386 decoder now retains a private REP comparison flag image across
element redecodes and host quanta, restores it before operand-fault
delivery, and discards it on completion, reset and exception/interrupt
entry. #DB traps retain the completed comparison result. The new hot-loop
capture/retirement code is excluded from the dedicated 8086/286 decoders.
No arithmetic, count or index update is rolled back for completed elements.

Checked Intel 80386 PRM REP, 9.3 and 12.3, Intel SDM 325383-060US vol.2B
p.4-551 (explicit comparison-fault EFLAGS rule), and AMD APM vol.3 rev.3.19
section 1.2.6/CMPS/SCAS for count, condition and flag behavior. Exact links
and the distinction between Intel's explicit rollback rule and AMD's
operand/repetition documentation are in `tests/README.md`. No later-generation
instruction or feature was added. X86-07 remains open for SS overrides,
split operands, real/v86 and further interrupt/string-family coverage.

Builds and representative test commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_faults.ps1 -Tag compare-faults-msvc-budget
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-faults-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_strings.ps1 -Tag compare-flags-normal-msvc -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-flags-normal-mingw -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Tag compare-flags-rep-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-flags-rep-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_iret_flags.ps1 -Tag compare-flags-iret-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_iret_flags.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-flags-iret-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag compare-flags-general-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-flags-general-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag compare-flags-286-msvc -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-flags-286-mingw -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

All listed runs passed. Normal comparison matrices ran 10752 cases per
compiler and rejected a deliberately wrong CF oracle at case 0. MOVS/STOS
fault matrices passed 1080 cases and IRET flags matrices passed 1280 cases
per compiler. test386 and test286 reached POST `80:FF`; test386's EE output
hash stayed `F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
No disks were attached. This does not establish full instruction conformance.

Build provenance: `8db8f6e` plus this CPU change, `dirty=1`; NASM 3.01 ROM,
MSVC 14.51 `/O2 /MT /Zi` with switch dispatch, GCC 14.4.0 `-O2 -g -static`
with computed goto. The first MSVC attempt failed because member `ip`
collided with the existing `cpu.h` macro; renamed it to `instruction_ip`.
Both final builds succeeded with existing warnings. Logs are under the
active patch `diagnostics/build-compare-faults-{msvc,msvc-retry,mingw}.log`;
test logs use `diagnostics/compiler-<Tag>/`.

Artifacts under `homebrew/pico_286/build`, size and SHA256:

- `cpu386_compare_faults.bin`: 65536 bytes, raw F0000h reset ROM,
  `E6D62F65E2281D43AEC6774473C9D1563C39808D40F8E4F918DD620159481A63`.
- `pico_286_win.exe`: 832512 bytes, Windows x86-64 PE,
  `F5D0EDB94F3D3A13E92F1D4D741EC94778DADE9DE704B882BF6560F5E7C115B5`.
- `pico_286_win_mingw.exe`: 3340106 bytes, Windows x86-64 PE,
  `591AB6DA596401F4701728BC1A79D1D5692A9E7276A729A10839A268802B9361`.

`tools/scan-download.ps1` / Defender reported no threats for the new ROM
and both final EXEs before execution. Copied both EXEs and the MSVC PDB to
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286`; EXE hashes match.
The user's patch config was unchanged and excluded from the commit; SHA256
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.

## 2026-09-27 Cygwin MinGW build verified at 02a5c13

The requested compiler backend is already implemented in `08acb110`:
`-Compiler MinGW` selects Cygwin's `x86_64-w64-mingw32-gcc/g++`, while
MSVC remains the default. Rebuilt current committed sources at `02a5c13`;
the dirty build marker reflects the untouched user-local patch configuration.
The untracked comparison-fault ROM and runner are not part of this build or
these smoke tests and were left unchanged.

Commands, run from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
& tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-02a5c13-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-02a5c13-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

GCC 14.4.0 completed successfully with `-O2 -g -static` and computed goto.
Existing source warnings remain, including possible path truncation; this
verification does not claim a warning-free build. Build output is under the
active patch's `diagnostics/build-mingw-02a5c13.log`; smoke diagnostics are in
`diagnostics/compiler-cygwin-02a5c13-{386,286}/`.

The PE x86-64 EXE is 3337510 bytes, SHA256
`D49FBFFBA2756DCE74B1B101BC725FB26FACE069D2449966E514F838F107E28B`.
Defender found no threats. Imports are dbghelp, GDI32, KERNEL32, msvcrt,
USER32 and WINMM only, with no Cygwin or extra MinGW runtime DLLs. This
matches the native Windows target described in
[Cygwin FAQ 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both test386 and test286 reached POST `80:FF`; the debug mailbox responded
and a 640x480 RGB565 frame was retrieved (nonblank for test386). The test386
EE output hash matched the established baseline:
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
These are compiler/startup checks, not full CPU conformance or DOS application
validation. No disk images were attached or modified.

Copied the named EXE to
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe`;
source and destination hashes match. MSVC artifacts were not replaced. The
patch config hash remained
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.

## 2026-09-27 CMPS/SCAS comparison and repetition matrix

Added `tests/cpu386_compare_strings.asm` and its PowerShell runner. The ROM
executes 10752 CPL3 cases for CMPSB/W/D and SCASB/W/D, CS.D=0/1,
address16/32, both directions and no/FS/GS/SS overrides. Scenarios cover
single comparisons, REPE/REPNE, zero/short/1025 counts, early/late matches,
initial ZF=0/1 and IF preservation. Checks include all GPRs, six arithmetic
flags, frame/selectors and unchanged source/destination buffers with guards.
The README describes the exact matrix and uncovered fault/mode requirements.

Expected subtraction flags come from NASM bit formulas, not the emulator's
CMP helper. `-VerifyOracle` additionally compiles a ROM with the expected CF
inverted, and requires a precise failure at case 0/check 2 (`44h` vs `45h`).
The pre-fix positive matrix exposed IF loss during the CPL0 -> CPL3 setup
IRETD. That was independently reproduced and fixed in `8af3cd4`; no CMPS or
SCAS implementation change was needed for the normal-completion matrix.

References checked: Intel 80386 PRM chapter 17
[CMPS](https://pdos.csail.mit.edu/6.828/2005/readings/i386/CMPS.htm),
[SCAS](https://pdos.csail.mit.edu/6.828/2005/readings/i386/SCAS.htm) and
[REP](https://pdos.csail.mit.edu/6.828/2005/readings/i386/REP.htm), plus
[AMD APM vol.3 rev.3.19](https://kib.kiev.ua/x86docs/AMD/AMD64/24594_APM_v3-r3.19.pdf)
CMPS pp.144-145, SCAS pp.285-286, table 1-4 and section 1.2.6. Manuals are
vendor-authored, hosted on mirrors. The REP HTML pseudocode's ZF polarity
conflicts with its prose; the test uses the prose/AMD termination rules.

Commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_strings.ps1 -Tag compare-strings-msvc -VerifyOracle
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_compare_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag compare-strings-mingw -VerifyOracle
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/cpu386_compare_strings.bin
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/cpu386_compare_strings_bad_oracle.bin
```

Both compilers passed all 10752 cases and rejected the corrupted oracle as
expected. They use the same `09cf5d0` + IRET-fix EXEs documented in the IRET
entry below; no additional executable rebuild was necessary. Diagnostics:
`diagnostics/compiler-compare-strings-{msvc,mingw}/` and the corresponding
`-oracle/` directories under the active patch. No user disks were attached.

Both artifacts are NASM 3.01 raw F0000h ROMs, 65536 bytes, under
`homebrew/pico_286/build`; Defender reported no threats. SHA256:

| Artifact | SHA256 |
| --- | --- |
| `cpu386_compare_strings.bin` | `C33C40D3709315A4F535E91DF0EB3397A8DEEE5F372823A6CB849D85F045F562` |
| `cpu386_compare_strings_bad_oracle.bin` | `7FF627DC5C14F5F9A2123953439FD1767CCA41FB8F6C59D0D95821C74C99D71D` |

X86-07 remains open, especially REPE/REPNE fault-time EFLAGS restoration,
split-element faults and asynchronous interruption. Full 386 conformance
is not established by these successful normal-completion tests.

## 2026-09-27 IRET flags use the executing privilege (X86-18)

Fixed protected outer-level IRET/IRETD in `r36sx_port/r36sx_cpu.c`: restore
FLAGS after all frame/selector validation but before committing the new CPL.
The existing flags decoders now check IF permission against old CPL/IOPL and
IOPL permission against old CPL. Same-level, task-return and v86 paths are
unchanged. The post-validation commit helpers perform no guest memory access.

Added `tests/cpu386_iret_flags.asm` and its runner: 1280 combinations of all
ten same/outward CPL pairs, operand16/32, old/new IOPL and old/new IF. RETF
constructs the source context independently of IRET. The target saves all
GPRs, flags and selectors before entering the checker. This tests normal
completion, not exception rollback, task switching, or v86.

Baseline MSVC failed at case 129 (`81h`), check 1: CPL0 -> CPL1 word IRET,
old IOPL=0, old IF=0, requested IF=1. Observed flags were `4D5h`, expected
`6D5h`. The baseline log is `diagnostics/compiler-iret-flags-before/pico_286.log`.
Its EXE metadata was `d77bc96` plus the since-committed MOVS fix, dirty=1.
Both fixed builds report `09cf5d0` plus this IRET fix, dirty=1.

References consulted before changing behavior: Intel 80386 PRM chapter 17
[IRET](https://pdos.csail.mit.edu/6.828/2005/readings/i386/IRET.htm),
[Intel SDM 325383-060US vol.2A p.3-479](https://kib.kiev.ua/x86docs/Intel/SDMs/325383-060.pdf)
RETURN-TO-OUTER-PRIVILEGE-LEVEL, and
[AMD APM vol.3 rev.3.19 p.339](https://kib.kiev.ua/x86docs/AMD/AMD64/24594_APM_v3-r3.19.pdf)
IRETx. Intel updates IF/IOPL before CPL; AMD explicitly names old CPL/IOPL.
These vendor-authored manuals are hosted on mirrors. Later-generation
EFLAGS bits and long-mode behavior are not applied to the 386.

Commands (repository root, executed serially):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_iret_flags.ps1 -Tag iret-flags-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_iret_flags.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag iret-flags-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Tag iret-rep-faults-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag iret-rep-faults-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag iret-general-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag iret-general-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag iret-286-msvc -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag iret-286-mingw -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

Both compilers pass the 1280 new cases, 1080 REP fault/restart cases and
standard test386/test286. Test386 EE output remains
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
MSVC 14.51 uses `/O2 /MT /Zi` with switch dispatch; Cygwin MinGW GCC 14.4.0
uses `-O2 -g -static` with computed goto. Existing compiler warnings remain.
Build output is under the patch `diagnostics/x86-audit/build-iret-flags-{msvc,mingw}.log`;
individual runs use `diagnostics/compiler-<Tag>/`.

Artifacts under `homebrew/pico_286/build` (SHA256):

| Artifact | Format / bytes | SHA256 |
| --- | --- | --- |
| `cpu386_iret_flags.bin` | NASM 3.01 raw F0000h ROM / 65536 | `18F8BA5CEFE85BD123F8E08E8B954C76ECC79ADE458956C788A634E6616D00E6` |
| `pico_286_win.exe` | PE x86-64 / 831488 | `B288FB4D08B94AD47DB4CF2F4213D87C06A1E2CF1074AE34B2E35C568D353B44` |
| `pico_286_win_mingw.exe` | PE x86-64 / 3337510 | `062A2700FA91B8DBEDEF08862E6F58E7AEBA3FC13C1B0265654AA99E9F7BA0F1` |

`tools/scan-download.ps1` scanned the new ROM and both EXEs successfully;
Defender reported no threats. Copied both EXEs and the MSVC PDB to the active
patch; EXE hashes match. Patch config SHA256 remains unchanged:
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.
No user disk images were attached. X86-18 is closed; other IRET/REP audit
items and the full per-instruction conformance goal remain open.

## 2026-09-27 Cygwin MinGW build verified at d829204

Rebuilt the requested Windows variant using the existing `-Compiler MinGW`
backend, introduced in `08acb110`. MSVC remains the default. No duplicate
compiler backend or CPU changes were necessary. The untracked comparison
and IRET test sources and the local patch configuration were left untouched.
Build metadata is `d829204`, dirty=1 because of the local patch configuration.

Commands from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
& tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-d829204-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-d829204-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

Cygwin MinGW-w64 GCC 14.4.0 compiled successfully with `-O2 -g -static` and
computed goto enabled. Existing warnings remain, including FPU missing-return
and uninitialized-value diagnostics, VGA uninitialized-value diagnostics,
format truncation, and unused variables. Full compiler output is under the
active patch's `diagnostics/x86-audit/build-cygwin-d829204.log`.

The resulting PE x86-64 EXE is 3,336,998 bytes; SHA256:
`7AA8D002D6D6E13C3ABC91A7CCF0480DE93A2DB0269296C595D0A984E5109E22`.
Defender reported no threats. Imports are dbghelp, GDI32, KERNEL32, msvcrt,
USER32 and WINMM only, with no Cygwin or additional MinGW runtime DLLs.
The native cross-compiler distinction was rechecked against
[Cygwin FAQ 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both test386 and test286 reached POST `80:FF`; the debug mailbox responded,
and the framebuffer was 614,400 bytes (test386 nonblank). Test386 EE output
SHA256 remains `F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
These are compiler/startup smoke checks, not complete CPU conformance tests.
Run diagnostics are in `diagnostics/compiler-cygwin-d829204-{386,286}/`.

Copied the EXE to the active patch as `pico_286_win_mingw.exe`; its hash matches
the build output. The primary MSVC EXE was not replaced, no user disk images
were attached, and patch config SHA256 is unchanged:
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.

## 2026-09-27 MOVS overlapping word/dword element ordering

Fixed `r36sx_rep_movs_ram_forward`: overlapping copies now read all bytes
of one element before storing any of them. The previous interleaved byte
reads/writes corrupted MOVSW/MOVSD when the destination overlapped within
the source element. Later elements still observe prior writes in DF order;
the disjoint memcpy path is unchanged. Byte accesses avoid introducing
unaligned host loads or host-endian assumptions. The helper is shared with
the lower-model real-mode fast paths.

Added `tests/cpu386_movs_overlap.asm` and its PowerShell runner: 10368 cases
through the actual decoder, covering real/PM16/PM32, addr16/32, MOVSB/W/D,
DF=0/1, aligned/unaligned sources, segment aliases, twelve displacements,
REP counts 0/1/2/17/1025 and non-REP controls. A scalar MOV reference snapshots
each element; checks include all GPRs, arithmetic flags/IF/DF, data selectors,
the entire affected memory union and guards. The README records the case
matrix and limitations; X86-07 remains open for other REP requirements.

The pre-fix run `compiler-movs-overlap-before` failed case 613 (`265h`),
check 3: byte at offset 3002h was 6Ah, expected 6Bh. This was addr16 REP MOVSW
in real mode, DF=0, count=1, destination=source+1. Its EXE build metadata was
`860e32a` + the now-committed REP progress fix, dirty=1. Fixed EXEs report
`d77bc96` + this MOVS change, dirty=1.

References checked before the CPU change: Intel 80386 PRM chapter 17
[MOVS](https://pdos.csail.mit.edu/6.828/2005/readings/i386/MOVS.htm) and
[REP](https://pdos.csail.mit.edu/6.828/2005/readings/i386/REP.htm), and
[AMD APM vol.3 rev.3.19](https://kib.kiev.ua/x86docs/AMD/AMD64/24594_APM_v3-r3.19.pdf)
MOVS pp.228-229 / section 1.2.6. These vendor-authored manuals are on mirrors;
only 386-applicable rules were used.

Commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_movs_overlap.ps1 -Tag cpu386-movs-overlap-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_movs_overlap.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cpu386-movs-overlap-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_strings.ps1 -Tag overlap-wrap-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag overlap-wrap-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Tag overlap-faults-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag overlap-faults-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag overlap-general-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag overlap-general-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag overlap-286-msvc -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag overlap-286-mingw -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

Both compilers pass all 10368 new cases, 576 index-wrap cases, 1080 REP
fault/retry cases, and the standard test386/test286 BIOS checks. Test386
EE output remains `F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
MSVC 14.51 uses `/O2 /MT /Zi` and switch dispatch; Cygwin MinGW GCC 14.4.0
uses `-O2 -g -static` and computed goto. Existing compiler warnings remain;
build logs are `diagnostics/x86-audit/build-movs-overlap-{msvc,mingw}.log`
under the active patch. Run logs use `diagnostics/compiler-<Tag>/`.

Artifacts under `homebrew/pico_286/build` (SHA256):

| Artifact | Format / bytes | SHA256 |
| --- | --- | --- |
| `cpu386_movs_overlap.bin` | NASM 3.01 raw F0000h ROM / 65536 | `8810D34E5B2886AEB392CB055135D64B727DC0A0718294ED4DC089AC47D9E408` |
| `pico_286_win.exe` | PE x86-64 / 831488 | `0E39D1EF219FD5E77D9A89C9F85E584223899223772F2F32D3368A382CDA8185` |
| `pico_286_win_mingw.exe` | PE x86-64 / 3336998 | `68E7714714228A5A8FD375F296907FB19250477D0518CA606EEDF22BE069E4A3` |

`tools/scan-download.ps1` scanned the new ROM and both EXEs successfully:
Defender reported no threats. Copied both EXEs and the MSVC PDB to the active
patch; EXE hashes match. Patch configuration hash is unchanged:
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.
No user disks were attached. No MIPS build was requested or performed.
This does not establish complete MOVS/REP or 386 conformance; fault splitting,
v86/real limits, source overrides, debug watchpoints and other instruction
families remain on the audit list.

## 2026-09-27 Cygwin MinGW verification at a912040

Rebuilt the requested native Windows GCC variant from `a912040` using the
existing `-Compiler MinGW` backend (introduced in `08acb110`). No duplicate
backend or CPU changes were needed; MSVC remains the default. The local patch
configuration and untracked MOVS overlap tests were left untouched. Build
metadata reports dirty=1 because the patch configuration differs from Git.

Commands (repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
& tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-a912040-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-a912040-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

Cygwin MinGW-w64 GCC 14.4.0, `-O2 -g -static`, computed goto enabled.
Build succeeded with existing warnings, including FPU/VGA uninitialized-value,
CPU longjmp-clobber, format-truncation and unused-variable diagnostics; this
verification does not resolve or suppress them. Full output is in the patch
`diagnostics/x86-audit/build-cygwin-a912040.log`.

The PE x86-64 executable is 3,338,485 bytes, SHA256
`534C0C3DC7B1E3E5C1F3A3465AA139ADE230F32AB761A7B24696392B8D288F49`.
Defender scan completed successfully with no threats. Imports are dbghelp,
GDI32, KERNEL32, msvcrt, USER32 and WINMM only: no Cygwin or additional MinGW
runtime DLL, consistent with [Cygwin FAQ 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both BIOS tests reached POST `80:FF`, with a responsive debug mailbox and
614,400-byte RGB565 framebuffer (test386 nonblank; test286 blank allowed).
Test386 EE output SHA256 is unchanged:
`F09AB657081F52C559A8B64F843B8293B4CFF0DA164893DBD904822C81C04A19`.
Diagnostics are under `diagnostics/compiler-cygwin-a912040-{386,286}/`.
These are compiler/startup smoke tests, not complete CPU conformance coverage.

Copied the EXE to
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe`;
source and destination hashes match. The primary MSVC EXE was not replaced.
Patch config SHA256 remained
`36D271C00D8E13F434233865363F832F3653D56FE07184FD418A20CB0E6517CC`.

## 2026-09-27 X86-07: preserve 386 REP progress across memory faults

Generic MOVS/STOS now commit SI/DI (or ESI/EDI) and CX/ECX after each
successfully written element. A fault abandons the current element through
the existing instruction escape; prior iterations remain visible to the
handler. Non-REP forms do not change the count. Updated the common/operand32
decoder callers to avoid a second batch decrement; dedicated 8086/286 helpers
retain their previous count ownership and are not claimed fixed here.

The generic raw RAM span path now declines protected/v86 mode before doing a
speculative full-batch segment check. That check used to raise #GP before
earlier valid elements could execute, while raw pointers bypassed paging
entirely. Protected strings now use checked memory access per element;
real-mode block copies remain enabled. A protected bulk optimization requires
a non-faulting page-aware probe, not the previous linear-to-RAM assumption.

Added `tests/cpu386_rep_faults.asm` and its runner: 1080 CPL3 cases with
nonidentity mappings, both CS/address defaults, all element widths, both DF
directions, source/destination #GP/#PF, normal/expand-down limits and actual
IRETD restart after repair. Each fault checks the partial registers/memory
before repair, then final completion. 864 fault/retry cases and 216 zero-count
controls; see `tests/README.md` for scope and manual references. The unchanged
baseline (`860e32a`) fails case 0: ECX=55AA0005, expected 55AA0003. Baseline
log: patch `diagnostics/compiler-rep-faults-before/pico_286.log`.

Primary specifications checked: Intel 80386 PRM REP and 9.8.13/14, Intel SDM
325383-060US vol.2B p.4-551 (preserved indexes/count and restart EIP), AMD APM
vol.3 rev.3.19 section 1.2.6, MOVS/STOS exception tables and legacy IRETD.
Vendor-authored mirrored manuals were used; the current Intel download link
returned a web-tool fetch error. No 64-bit-only rules were imported.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_strings.ps1 -Tag rep-faults-wrap-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_rep_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cpu386-rep-faults-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag rep-faults-wrap-mingw
wsl --exec python3 /mnt/c/Work/r36sx_disasm/homebrew/pico_286/tests/audit_cpu_helpers.py --output-dir /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/x86-audit --case rep16_index_wrap
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag rep-faults-general-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag rep-faults-general-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag rep-faults-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag rep-faults-abort
```

All listed checks passed. MSVC and GCC report `CPU386 REP FAULTS PASS
cases=1080`, the 576-case index-wrap matrix passes on both, and the 40-case
instruction-abort ROM and test286 pass on MSVC. General test386 reaches POST
80:FF on both with unchanged EE SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
The component probe now includes the production REP count helpers and passes.
This does not close every X86-07 case: split elements, SS overrides,
real/v86 limits, debug/IRQ interruption, CMPS/SCAS flags and other string
families remain open. Fixed-16-bit 286 fault progress is also still open.

Build base `860e32a`, dirty=1. MSVC 14.51 x64 `/O2 /Zi /MT`, switch decoder;
Cygwin MinGW GCC 14.4.0 `-O2 -g -static`, computed goto. Existing warnings
remain. Logs: patch `diagnostics/x86-audit/build-rep-faults-{msvc,mingw}.log`
and `diagnostics/compiler-<Tag>/`. NASM 3.01 emits the 64 KiB ROM/listing in
`build/`; no guest disks are attached.

| File under `build/` | Format / bytes | SHA256 |
| --- | --- | --- |
| `pico_286_win.exe` | PE32+ x86-64 / 831488 | `f4874281e441e06a588c99f50aaf1ae2e105c9aa587c5b891d3751920d96ba86` |
| `pico_286_win_mingw.exe` | PE32+ x86-64 / 3338485 | `1aae3096bbc7095841c03563a9f3ea6c7fcde5e1d34aacb829adcb2c263e5fda` |
| `cpu386_rep_faults.bin` | raw x86 ROM / 65536 | `d55a1780fc7f4f1d545dfe8a63401b52147fc2bb8ae932dee05207494a8b3877` |

`tools/scan-download.ps1` scanned both EXEs and the new ROM with Defender:
no threats. Both EXEs and MSVC PDB copied into the active patch; EXE hashes
match. The runner restored the build config. Patch config was not edited,
SHA256 `36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`.

## 2026-09-27 X86-06: wrap string indexes between REP elements

The six generic MOVS/STOS helpers now apply the address-size mask after
every element, rather than waiting until the batch commits SI/DI. Addr32
remains 32-bit; addr16 wraps independently of the byte/word/dword operand
width. The fixed-16-bit 8086/286 helpers and block-copy eligibility were not
changed. References: Intel 80386 PRM chapter 17 MOVS, STOS, REP; AMD APM
vol.3 rev.3.19 table 1-4, section 1.2.6 and MOVS/STOS entries. URLs and exact
matrix scope are in `tests/README.md`.

Added `tests/cpu386_strings.asm` and `test_cpu386_strings.ps1`: a 64 KiB
standalone ROM with 576 protected-mode cases, independent scalar reference
memory, both code/address defaults, all element widths, both DF directions,
source/destination wrap, REP 0/1/3/17/2049 and non-REP controls. No disk images
are attached. The pre-fix binary failed case 0, check 3 (destination bytes),
recorded in patch `diagnostics/compiler-strings-before/pico_286.log`.
The component probe previously observed the second source offset 10000h;
after this fix it observes 0000h and passes.

```powershell
wsl --exec python3 /mnt/c/Work/r36sx_disasm/homebrew/pico_286/tests/audit_cpu_helpers.py --output-dir /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/x86-audit --case rep16_index_wrap
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_strings.ps1
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_strings.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cpu386-strings-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag strings-general-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag strings-general-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag strings-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

All tests above passed. The initial sandbox WSL call was denied access to
the WSL service; the approved retry completed normally. MSVC and GCC both
reported `CPU386 STRINGS PASS cases=576` and POST 80:FF. The general test386
EE result remained SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
These regressions do not establish fault restart, overlap, paging, debug
traps, real/v86 limit behavior or conformance of the other string families.

Build base `53d8eb7`, dirty=1. MSVC 14.51 x64 `/O2 /Zi /MT`, switch dispatch;
Cygwin MinGW GCC 14.4.0 `-O2 -g -static`, computed goto. Existing compiler
warnings remain (45 GCC warnings). Build logs are patch
`diagnostics/x86-audit/build-strings-{msvc,mingw}.log`; runtime logs/frames
are in the matching `diagnostics/compiler-<Tag>/` directories.

Generated artifacts (SHA256):

| File under `build/` | Format / bytes | SHA256 |
| --- | --- | --- |
| `pico_286_win.exe` | PE32+ x86-64 / 830464 | `ea7c858da9af0a2bcf963e36731485b9bbc3e4478876ff81a509a948df056aba` |
| `pico_286_win_mingw.exe` | PE32+ x86-64 / 3332749 | `427e4d44db4efcb63d87bf4e1cc09a8cab7bc5857c1ca3832797abac1c626278` |
| `cpu386_strings.bin` | raw x86 ROM / 65536 | `e75bb51b642e762619cd17ecf94f9a1bed02032131d658526aaa821fbdcadfcd` |

`tools/scan-download.ps1` scanned both EXEs and the ROM with Defender: no
threats. NASM 3.01 emitted the ROM and `build/cpu386_strings.lst`. Both EXEs
and the MSVC PDB were copied to the active patch; deployed EXE hashes match.
The runner restored the build config. Patch config remains untouched, SHA256
`36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`.

## 2026-09-27 Cygwin MinGW build at 4566ad92

Verified the requested compiler path already present in `08acb110`: use
`-Compiler MinGW` for Cygwin's MinGW-w64 GCC; MSVC remains the default.
No duplicate backend or CPU changes were needed. Rebuilt base `4566ad92`,
dirty=1 (pre-existing patch config); unrelated untracked string tests were
not compiled, edited or staged.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-4566ad92-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-4566ad92-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
Copy-Item -LiteralPath homebrew/pico_286/build/pico_286_win_mingw.exe -Destination patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe -Force
```

GCC/G++ 14.4.0, target `x86_64-w64-mingw32`, `-O2 -g`, computed goto,
static GCC support libraries. Compilation/linking succeeded with 45 warning
messages. Build log: patch `diagnostics/x86-audit/build-cygwin-4566ad92.log`.
PE32+ x86-64 EXE: 3,332,237 bytes, SHA256
`5b842ae83ea8b28f0cadccfb8ccd1a3b738043e74c46d51a38f52bc4fed442f4`.
Defender found no threats. Imports: dbghelp, GDI32, KERNEL32, msvcrt,
USER32, WINMM. No Cygwin or additional MinGW runtime DLL imports, consistent
with [Cygwin FAQ 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both BIOS smoke tests reached POST 80:FF and responded to the debug mailbox.
test386 returned a nonblank 640x480 RGB565 frame; EE output SHA256:
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
Runtime artifacts: patch `diagnostics/compiler-cygwin-4566ad92-{386,286}/`.
These are build/startup regression checks, not exhaustive CPU conformance.
Deployed EXE hash matches; existing MSVC EXE was not replaced. No disk images
were attached. The runner restored the build config. Patch config unchanged,
SHA256 `36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`.

## 2026-09-27 X86-23: reject register-form far CALL/JMP

The operand32 FF group now rejects register-form /3 (far CALL) and /5 (far
JMP) immediately after ModRM decode, before any pointer access or stack
update. The word path already did so. Intel 80386 PRM CALL/JMP encode only
memory far pointers; PRM 9.8.6 explicitly requires #UD for invalid operand
types. AMD APM vol.3 rev.3.19 CALL (Far) p.129 and JMP (Far) p.190 confirm
the same legacy rule. Full source links are in `tests/README.md`.

Added `tests/cpu386_far.asm` and `test_cpu386_far.ps1`. The independent ROM
checks 1,152 cases over code, operand, address and stack widths: 768 #UD,
64 #GP(0), 96 read #PF and 224 successful same-ring transfers. It verifies
CS:EIP, SS:ESP, all GPRs, flags, error frames, CR2, unchanged pointer memory
and the exact return frame/canaries on the user stack. Target CS.D differs
from the caller. Real/v86, gate/task transitions and further target/stack
fault scenarios are explicitly not claimed covered by this matrix.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_far.ps1 -Tag far-before
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_far.ps1 -Tag far-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_far.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag far-mingw
```

The first command is the expected baseline failure: case 48 (`66 FF D8`)
delivers #GP instead of #UD. Both rebuilt executables pass all 1,152 cases,
40 fault cases, 26,528 LEA cases, and original test386. Its EE output remains
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
MSVC test286 also passes (POST FF). Existing build warnings remain.

Source base `c9c35780` plus this change, dirty=1; MSVC `/O2` switch and
GCC 14.4.0 `-O2 -g` computed goto. Build logs are in patch
`diagnostics/x86-audit/build-far-{msvc,mingw}.log`; runtime artifacts are
in `diagnostics/compiler-far-*`. Regression commands use the corresponding
`test_cpu386_faults.ps1`, `test_cpu386_lea.ps1` and `smoke_windows_build.ps1`
runners with the `far-` tags, without attaching disks or changing patch config.

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 829952 | `3e124a4a5a93f000bdd0e5f4696ad595e2ff9f3acfc86660bfe52145c355db70` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3332237 | `6e39caa33dd41fe617f2b12eff311c94a5e304ce32a80c279fc9a6ed0f2798b1` |
| `cpu386_far.bin` | Raw ROM at F0000h | 65536 | `d0aef12d64fe8835651017cb48de55f0f305fde79206887d40bcef768df4850f` |

Defender via `tools/scan-download.ps1` found no threats in all three artifacts.
Both Windows EXEs and MSVC PDB were copied to the active patch directory.
No MIPS build, disk-image edits or config changes. X86-23's missing encoding
checks are now closed; other far-transfer correctness findings remain open.

## 2026-09-27 X86-23: LEA encoding and effective-address matrix

Completed the pending LEA decoder correction and standalone regression ROM.
The operand32 handler now rejects ModRM register sources with #UD before
changing a destination; the operand16 handler already rejected them. Intel
80386 PRM LEA and addressing Tables 17-2/3/4 define the offset/width rules;
AMD APM vol.3 rev.3.19 pp.195-196 confirms shared legacy behavior. Exact
links and coverage limits are recorded in `tests/README.md`.

The independent NASM table covers all memory ModRM/SIB encodings, both
code/operand/address sizes, all GPR destinations, offset overflow and flags,
plus register-source #UD at CPL3 with null/short/unmapped data segments.
There are 26,528 cases, not exhaustive input-value or mode coverage. Before
the fix (after the separate diagnostic fix), case 8 incorrectly completed
instead of raising #UD. Both MSVC and GCC now pass the full matrix.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_lea.ps1 -Tag lea-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_lea.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag lea-final-mingw
```

The MSVC `/O2` switch build used base `cd229da7` plus the fix, dirty=1.
The GCC `-O2 -g` computed-goto build is the artifact in the next compiler
entry (same source changes). Both pass 40 fault cases, 1,640 POP cases and
the original test386 with unchanged EE output SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
MSVC test286 also reached POST FF. These tests do not close other stack,
task, REP, far-transfer or diagnostic issues in the audit.

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 829952 | `7d22f6afc738f82f9db1ab7267f68dae935b058471752389c4ef4a260dfda012` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3332237 | `6e7c1898bc7cdd638963b0b44f87481d5cad4e1efaea1dd8cae43d25e6dfa5d8` |
| `cpu386_lea.bin` | Raw ROM at F0000h | 65536 | `282368b007a8b852e4fffb22d17703016a09952f9e2bd5d548a29dbbf5a8d4f5` |

Defender scans found no threats in the executables and ROM. Build logs are
patch `diagnostics/x86-audit/build-lea-{msvc,mingw}.log`; regression results
are under `diagnostics/compiler-lea-*`. GCC was deployed in the compiler
task; MSVC EXE/PDB are now copied to the active patch too. No config/disk
changes and no MIPS build. X86-23 remains open for far CALL/JMP encodings.

## 2026-09-27 Cygwin MinGW requested build: current source verification

The requested compiler option already exists in `08acb110`; no second Cygwin
backend was added. `-Compiler MinGW` selects Cygwin's native-Windows cross
compiler; MSVC remains the default. Rebuilt current sources with the installed
GCC/G++ 14.4.0, target `x86_64-w64-mingw32`, `-O2 -g`, computed goto and
statically linked GCC support libraries. Source base was `cd229da7`, dirty=1,
including the pre-existing uncommitted LEA decoder fix. This compiler task
does not commit or change those CPU/test edits or the user's patch config.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-request-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-request-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
Copy-Item -LiteralPath homebrew/pico_286/build/pico_286_win_mingw.exe -Destination patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe -Force
```

Compilation/linking succeeded with 45 existing warning messages. The PE32+
x86-64 executable is 3,332,237 bytes, SHA256
`6e7c1898bc7cdd638963b0b44f87481d5cad4e1efaea1dd8cae43d25e6dfa5d8`.
Defender found no threats. Imports are dbghelp, GDI32, KERNEL32, msvcrt,
USER32 and WINMM; no Cygwin or additional MinGW runtime DLL is imported.
This agrees with the cross-compiler distinction documented in the
[Cygwin FAQ, section 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both test386 and test286 reached POST 80:FF, responded to the live debug
mailbox and returned a 640x480 RGB565 framebuffer (test286 permits blank VGA).
The test386 frame was nonblank and the EE output SHA256 remained
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
These are compiler smoke checks, not full CPU or DOS/game conformance tests.

Build output is in patch `diagnostics/x86-audit/build-cygwin-request.log`;
runtime artifacts are in `diagnostics/compiler-cygwin-request-{386,286}/`.
The named MinGW EXE was deployed to the active patch copy; source and
destination SHA256 match. The existing MSVC EXE was not replaced. No disk
images were attached or modified, and no MIPS build was run. The runner
restored the build config; patch config SHA256 stayed
`36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`.

## 2026-09-27 X86-33: keep invalid-opcode diagnostics non-faulting

The new LEA matrix exposed a diagnostic failure before its decoder check:
dumping 256 bytes around a #UD at CS:EIP=001B:0 crossed the short code-segment
limit and raised #GP, replacing the intended exception. The invalid-opcode
header/dump and first-PM-fault message now use a shared code-byte peek with
read-only page translation and a non-faulting CS-limit check. Instruction
tracing reuses it. Unavailable bytes display as FF; these peeks do not update
CR2 or page A/D bits. Other raw physical diagnostic readers and MMIO read-side
effects remain open in X86-33.

Added five focused cases to `cpu386_faults.asm` (40 total): a two-byte code
segment and #UD next to missing preceding/following pages in CS.D=0/1. Every
instruction byte is accessible. The test checks original #UD delivery, its
no-error-code frame, exact fault CS:EIP, registers/flags and unchanged CR2.
The prior EXE fails the first short-CS case with #GP. Both rebuilt compilers
pass all 40 cases. The separate in-progress LEA matrix now advances to its
known operand32 invalid-ModRM failure (case 8); it is not claimed to pass yet.
The architectural contract is Intel 80386 PRM 9.8.6/14; source links and
remaining coverage limitations are in `tests/README.md`.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag dump-boundary-before
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag dump-boundary-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag dump-boundary-mingw
```

The first command is the expected fail-before test. Builds use base `f8849845`
plus this change, dirty=1: MSVC `/O2` switch and GCC `-O2 -g` computed goto.
Existing warnings remain. Build logs are patch
`diagnostics/x86-audit/build-dump-boundary-{msvc,mingw}.log`; run artifacts are
in `diagnostics/compiler-dump-boundary-*`. Initial LEA investigation logs are
`diagnostics/compiler-lea-before/` and `compiler-lea-after-dump-fix/`.

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 829952 | `96cc68718fb825003d90189e24663ed589602e0dc73393680c64b276741443d1` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3330750 | `0cec1334a82f17e48004c0b0ed2e27fcdecd50612e4096ffa6ea96829c681bb7` |
| `cpu386_faults.bin` | Raw 80386 ROM at F0000h | 65536 | `e82aea60c324e7f00d06d1852e2d4e651419e2114d2e2208c876e91cd93c05b3` |

Defender via `tools/scan-download.ps1` found no threats in all three artifacts.
No patch deployment yet, no patch config or disk changes, no MIPS build.
The shared runner restores the build config; the full CPU-test goal is open.

## 2026-09-27 X86-23: reject undefined operand32 POP encodings

The operand32 dispatcher omitted the ModRM group check already present in
the word dispatcher. It now rejects `8F /1..7` before reading the stack.
Intel 80386 PRM POP defines only `/0`; section 9.8.6 specifies #UD without
an error code for invalid encodings. AMD APM vol.3 rev.3.19 pp.246-247
confirms the legacy POP encoding. Links are in `tests/README.md`; later XOP
instruction escapes are not relevant to this 386 target.

Extended the POP ROM from 800 to 1640 cases: all seven invalid groups with
register, addr16 and addr32 memory forms, both operand/code/stack widths and
the same five memory states. Valid cases remain as controls. Invalid cases
require #UD, unchanged architectural data and a faulting-IP/old-ESP frame,
even when the source stack is unavailable. The old MSVC EXE fails case 3Dh
(`66 8F C8`) at the vector check: it executes POP and reaches INT 30h with
ESP=6104h, rather than #UD with ESP=6100h. Both rebuilt compilers pass all
1640 cases. LEA and far CALL/JMP checks remain open in X86-23.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_pop.ps1 -Tag pop-invalid-before
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_pop.ps1 -Tag pop-invalid-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_pop.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag pop-invalid-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag pop-invalid-test386-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag pop-invalid-test386-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag pop-invalid-test286-msvc -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
```

The first command is the expected fail-before check. Original test386 still
reaches FF on both compilers with EE SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`;
test286 reaches PASS/FF in CPU80286 mode on MSVC. This is not complete CPU
conformance: segment POP and the other documented instruction gaps remain.

MSVC `/O2` switch and GCC `-O2 -g` computed-goto builds used base `29e0f28`
plus this fix, dirty=1; existing warnings remain. Build logs are patch
`diagnostics/x86-audit/build-pop-invalid-{msvc,mingw}.log`. Runtime artifacts
are under `diagnostics/compiler-pop-invalid-*`.

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 830976 | `0c595d567a4eccac2156b0adb665ea37e26ffcaa76d44f46231385ea1bf30c4d` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3336317 | `0b474c49e6b5f355750d1491bd6c8e0253e17bb063c4e9097c9c986de97934ca` |
| `cpu386_pop.bin` | Raw 80386 ROM at F0000h | 65536 | `54c6463d1166b5b2a1b8b3e0305dfb3df924e313c320cd1ea2181fc52133c6d3` |

Defender (`tools/scan-download.ps1`) found no threats in all three files.
Copied both EXEs and the matching MSVC PDB to the active patch and verified
the EXE hashes. Build config was restored by each test; patch config remains
unchanged (SHA256 `36d271c0...`) and unstaged. No disk-image changes, default
test BIOS replacement, downloads or MIPS build.

## 2026-09-27 X86-05: restartable 386 POP memory destinations

POP r/m16/r/m32 previously advanced SP/ESP before attempting the destination
write. A destination #PF therefore saved the wrong stack pointer. The new
386-only helper reads the source, computes the destination using the updated
ESP, restores the original ESP before faultable checks/writes, and commits
the pointer only on success. Register POP (including SP/ESP) retains its
existing ordering. Fixed-16-bit 8086/286 cores are unchanged. Split-page stores,
segment POP, POPF and compound stack operations still need separate work.

Added `tests/cpu386_pop.asm` and its PowerShell runner: 800 valid-encoding
cases varying operand size, CS.D, SS.B, register/memory destinations and
source/destination #SS/#PF. The independent oracle checks the exception frame,
registers, arithmetic flags, exact data CR2 and byte-level memory canaries.
See `tests/README.md` for the matrix and Intel/AMD source links. Original
Intel 80386 PRM POP and 9.1 define the restart contract; Intel SDM POP clarifies
non-wrapping ESP-based addressing; AMD APM vol.3 rev.3.19 pp.246-247 is the
legacy-mode cross-check. No newer AMD64 behavior is added.

The unchanged old MSVC binary failed case 1F0h, check 4: a write #PF saved
ESP=6102h instead of 6100h. Both rebuilt executables pass all 800 cases.
The 35-case fault ROM and 864-case PUSH ROM pass on both compilers. Original
test386 reaches FF on both with unchanged EE output hash `f09ab657...`; the
MinGW test286 smoke passes as documented in the compiler entry below.
These checks do not establish full instruction conformance.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_pop.ps1 -Tag pop-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_pop.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag pop-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag pop-faults-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag pop-faults-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_push.ps1 -Tag pop-push-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_push.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag pop-push-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag pop-test386-msvc
```

MSVC `/O2` switch and GCC `-O2 -g` computed-goto builds used base `a0be092c`
plus this change (dirty=1); existing warnings remain. Build logs are patch
`diagnostics/x86-audit/build-pop-{msvc,mingw}.log`; test logs/frames are
`diagnostics/compiler-pop-*` and `compiler-cygwin-final-*`.

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 830976 | `6c4723fbc1adfde97bd2ba1423227a0641bfd1df6e4b795c9e91c9b906ac480d` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3336317 | `d0de223b94fc5dec2a0edef3a5b829d9af809d0a226f866ad4db5a551f850165` |
| `cpu386_pop.bin` | Raw 80386 ROM at F0000h | 65536 | `ea25392dd8ba374f7d0f14a60ee63eb72659764e3d76d1b14e49a19170352700` |

Defender through `tools/scan-download.ps1` found no threats in both EXEs and
the new ROM. MinGW was already copied to the patch during compiler checking;
the main patch MSVC executable is left unchanged until the next fix is tested.
No disks, patch config or MIPS binaries were changed by this CPU work.

## 2026-09-27 Cygwin MinGW final build verification

Completed the pending MinGW build and checked the current executable for the
requested Windows compiler workflow. Compiler selection already exists in
`08acb110`: MSVC remains the default; `-Compiler MinGW` uses Cygwin's
`x86_64-w64-mingw32-gcc/g++`. No additional build-script change was needed.
This artifact uses base `a0be092c` with the existing uncommitted POP CPU edits
(dirty=1). Those source/test edits were preserved and are not part of this
compiler-verification commit.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-final-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag cygwin-final-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
Copy-Item -LiteralPath homebrew/pico_286/build/pico_286_win_mingw.exe -Destination patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe -Force
```

GCC 14.4.0, target `x86_64-w64-mingw32`, `-O2 -g`, computed goto and
static GCC support libraries. Build/link succeeded with existing warnings.
Output: PE32+ x86-64, 3336317 bytes, SHA256
`d0de223b94fc5dec2a0edef3a5b829d9af809d0a226f866ad4db5a551f850165`.
The patch copy is byte-identical; the main MSVC executable was not replaced.
Defender found no threats. Imports are dbghelp, GDI32, KERNEL32, msvcrt,
USER32 and WINMM; no Cygwin or extra MinGW runtime DLL is required.

Both ROM smoke checks reached POST `80:FF` and answered register/framebuffer
queries. test386 produced a nonblank 640x480 RGB565 frame and EE output SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
test286 printed PASS in CPU 80286 mode (its frame may be blank). These checks
confirm build/runtime operation, not full instruction or DOS compatibility.
Logs are in patch `diagnostics/x86-audit/build-pop-mingw.log` and
`diagnostics/compiler-cygwin-final-{386,286}/`.

The build config was restored by the runner. Patch config remains unchanged
(SHA256 `36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`)
and unstaged. No disks were attached or edited, no packages downloaded, and
no MIPS build performed.

## 2026-09-27 X86-05: preserve SP/ESP on faulting 386 PUSH

The shared 386 word/dword push helpers decremented SP/ESP before attempting
the stack store. A restartable #SS/#PF therefore saved the already-decremented
pointer in the ring-transition frame. Stage the new pointer locally and commit
it only after putmem succeeds; the existing instruction escape handles the
failure path. SS.B still chooses pointer width independently of operand size.
The specialized 8086/286 helpers are unchanged. Compound stack rollback and
split-page partial writes remain open, as recorded in the source audit.

Added `tests/cpu386_push.asm` and `tests/test_cpu386_push.ps1`: 864 integrated
cases (27 PUSH/PUSHF forms, two operand/code/stack widths, four stack states).
Each case executes at CPL3 with exception/completion delivery onto a
supervisor-only CPL0 TSS stack. Assertions cover the written value, register
and arithmetic-flag preservation, saved CS:EIP/SS:ESP, error code, exact
data CR2 and adjacent canaries. See `tests/README.md` for the exact matrix,
failure identifiers and remaining coverage gaps. References checked: original
Intel 80386 PRM PUSH, PUSHF, 9.1 and 9.8.12/14; AMD APM vol.3 rev.3.19
PUSH/PUSHF pp.258-262. Legacy semantics only; links are in that README.

Before the fix, the ROM passes 216 successful-write cases and fails case D8h,
check 4: PUSH AX raises #SS but the frame contains SP=60FEh instead of 6100h.
This failure was repeated with the final ROM against the older patch EXE.
Both rebuilt MSVC and GCC executables pass all 864 cases. The existing
35-case fault ROM also passes both. Original test386 reaches POST FF on both
and retains EE output SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
test286 reaches its PASS/FF marker in CPU 80286 mode on MSVC. These results
do not establish complete instruction conformance; existing unrelated audit
failures and untested stack scenarios are not closed by this commit.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_push.ps1 -Tag push-msvc-final
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_push.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag push-mingw-final
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag push-faults-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag push-faults-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag push-test386-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag push-test386-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag push-test286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_push.ps1 -Exe patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe -Tag push-final-fixture-before
```

The last command is an expected failure and used the old patch binary before
deployment. Builds use MSVC `/O2` (switch) and GCC `-O2 -g` (computed goto),
base commit `8a028d8` plus this change, dirty=1. Existing compiler warnings
remain. Build logs: patch `diagnostics/x86-audit/build-push-{msvc,mingw}.log`;
test logs/frames: `diagnostics/compiler-push-*`.

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 830464 | `6fe797ae49dbe290b766e3abb744639804709590b6e676e211d1f8f8e347e53b` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3330574 | `dc2c2b52add757cbf94e959b0a3cbf2cd594d00d9adaf7adcccb9bd7d082f211` |
| `cpu386_push.bin` | Raw 80386 ROM at F0000h | 65536 | `d4551668e19235d3625a937b31b38fa1aae5b6d6b7c7f55af7775ba751c449b4` |

`tools/scan-download.ps1` / Defender found no threats in both EXEs and the
new ROM. Copied both EXEs and the matching MSVC PDB to the active patch;
no ROM replacement, MIPS build, downloads or disk-image edits. Patch config
remains unchanged (SHA256 `36d271c0...`) and unstaged. Full 386 test coverage
remains the active goal, not a completion claim for these two ROMs.

## 2026-09-27 X86-33: non-faulting instruction trace lookahead

Instruction tracing used architectural `getmem8` to display eight bytes.
Peeking into an absent following page could raise #PF before a valid INC
completed. The trace now uses the existing read-only page-table walker and
physical reads; inaccessible bytes display as FF without exception delivery
or page A/D updates. Other diagnostic readers remain an open X86-33 item.

Added an integrated boundary case to `tests/cpu386_faults.asm` (35 cases).
The first fixture incorrectly left FE000h unmapped from the prior opcode
fetch case; restored that PTE and reload CR3 before testing INC at FEFFFh.
With the corrected fixture, the older patch MSVC EXE fails at saved EIP
EFFFh. Both current MSVC and GCC builds pass, execute INC EDI to 3334h and
save EIP F000h for the next fetch fault. Instruction-fetch CR2 is asserted
at page precision, not a guessed byte-fetch ordering; data-load CR2 and
saved instruction EIP remain exact. See Intel 80386 PRM 9.8.14 and the scope
notes/source links in `tests/README.md`.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe -Tag trace-fixed-fixture-before
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag trace-fixed-fixture-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag trace-fixed-fixture-mingw
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/cpu386_faults.bin
```

The 65536-byte ROM SHA256 is
`c6c39fc674396bdae6d1ac1b7932e2d0bf84efe5785eed93638e629e6d21365e`;
Defender found no threats. MSVC EXE SHA256 is
`f39c9a7515691eab338ebf3924af7bf11e812dda71133d13a5adca0d86560541`;
GCC EXE is the `b37679e6...` artifact documented below. MSVC `/O2` build
logs are `diagnostics/x86-audit/build-trace-msvc*.log`: the first attempt
referenced a nonexistent physical-read helper and failed to link; replacing
it with the existing physical backend made the final build succeed. GCC
`-O2` was rebuilt and old test386/test286 smoke-checked in the preceding
compiler verification entry. Diagnostics for this regression are under
`diagnostics/compiler-trace-fixed-fixture-*`. No disk image or patch config
changes. This commit completes the trace regression, not all CPU tests.

## 2026-09-27 Cygwin MinGW request: rebuild and 286/386 smoke checks

Confirmed that the requested compiler option is already implemented by
`08acb110`: `-Compiler MinGW` selects Cygwin's MinGW-w64 cross-compiler,
while MSVC remains the default. No further compiler-selection code change
was necessary. Rebuilt the current working tree at `1a3b1f80` (dirty=1),
preserving the pre-existing CPU/test edits and patch configuration. This
binary includes the existing uncommitted CPU trace change; the unrelated
in-progress fault-test ROM was neither modified nor used for this check.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag mingw-recheck-386
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag mingw-recheck-286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
Copy-Item -LiteralPath homebrew/pico_286/build/pico_286_win_mingw.exe -Destination patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win_mingw.exe -Force
```

GCC 14.4.0, target `x86_64-w64-mingw32`, `-O2 -g`, computed goto and
static GCC support libraries. Compilation/linking succeeded with 45 existing
warning diagnostics; this was not a warning-cleanup task. Output is PE32+
x86-64, 3328014 bytes, SHA256
`b37679e6b7daa39513c37a13885ca0459ed903d6ecb515ccb43629b7db7cfc54`.
The patch copy has the same hash. Defender found no threats. Imports are
dbghelp, GDI32, KERNEL32, msvcrt, USER32 and WINMM only: no `cygwin1.dll`
or extra MinGW runtime DLLs. Rechecked the distinction between the Cygwin
compiler host and native Windows target against the
[official Cygwin FAQ, section 6.13](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin).

Both smoke tests reached POST `80:FF` and answered register/framebuffer
queries. test386 produced a nonblank 640x480 RGB565 frame and the same EE
output SHA256 as the earlier compiler checks:
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
test286 emitted its PASS message in CPU 80286 mode; its port-only output
permits a blank frame. These are build/runtime smoke checks, not complete
instruction conformance or DOS application tests.

Diagnostics are under the active patch's `diagnostics/`:
`x86-audit/build-mingw-recheck.log` and `compiler-mingw-recheck-{386,286}/`.
The test runner restored the build configuration. Patch configuration hash
remained `36d271c00d8e13f434233865363f832f3653d56fe07184fd418a20cb0e6517cc`;
no disk images were attached or edited. The MSVC executable was not replaced.
No downloads, package installation, MIPS build or guest-code changes.

## 2026-09-27 X86-04: stop opcodes after exception delivery

Added an instruction escape boundary to the 286/386 interpreter. `setjmp`
runs once per quantum; exception delivery uses `longjmp` to abandon the
faulting opcode and all older nested-delivery frames. The handler remains
installed, the stale instruction debug-trap epilogue is skipped, and internal
delivery/watchpoint-suppression state is restored. The loop counter is copied
before the jump and reassigned after it, avoiding C's indeterminate-local
rule. All interpreter exits release the escape context. The 8086 core does
not install it. A latched triple fault stops further dispatch until reset.

This is a shared abort foundation, not a blanket guest snapshot rollback.
Stack/REP/RMW/task restart details remain open in `TODO_X86_SOURCE_AUDIT.md`.
References and exact test scope are recorded in `tests/README.md`: Intel
80386 PRM 9.1, 9.8 and MOV; AMD APM vol. 3 rev. 3.19 MOV pp. 213-215.

Added `tests/cpu386_faults.asm` and `tests/test_cpu386_faults.ps1`. The
standalone ROM exercises production decode, segmentation, paging and IDT
delivery. The old MSVC EXE failed the first null-DS byte MOV: EAX changed
after #GP delivery. Both rebuilt compilers pass all 34 cases, including
word/dword and address-size overrides, immediate/opcode fetch #PF, TF and
nested #DF delivery. POST 190h holds the zero-based case index; success
requires both POST 80:FF and `CPU386 FAULTS PASS cases=34`.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Tag fault-msvc-final
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/test_cpu386_faults.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag fault-mingw-final
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag fault-test386-msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag fault-test386-mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag fault-test286 -CpuModel 80286 -Rom homebrew/pico_286/build/test286.bin -SuccessMessage 'test386: PASS' -AllowBlankFrame
wsl --exec python3 /mnt/c/Work/r36sx_disasm/homebrew/pico_286/tests/audit_cpu_helpers.py --output-dir /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/x86-audit
```

MSVC `/O2` (switch) and GCC `-O2` (computed goto) builds succeeded, with
existing warnings. The old test386 also reaches POST FF on both, and its
EE output remains SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`.
test286 reaches PASS/FF with CPU 80286. Its first smoke run correctly reached
PASS but failed the unrelated nonblank-frame assertion: this ROM only prints
to ports. Added the explicit `-AllowBlankFrame` option, retaining dimension,
mailbox, POST and text checks; the subsequent run passed. Other runs still
require a nonblank frame. UBSan probes retain 9 passing groups and 3 known
failures (signed BT indexes and REP addr16 wrap), so full conformance is not
claimed. Initial NASM assembly needed a label-to-scalar expression fix.

Artifacts built from `c6801ce` plus these changes (dirty=1):

| File under `homebrew/pico_286/build/` | Format | Bytes | SHA256 |
| --- | --- | ---: | --- |
| `pico_286_win.exe` | PE32+ x86-64, MSVC | 830464 | `afd89d7cc55e10c6ac16c1b1f1695a3e79e27ba45d6d49cb2bcbf790e6d9358b` |
| `pico_286_win_mingw.exe` | PE32+ x86-64, GCC | 3327037 | `0250075373aaf48b7d6489a11cb5ab35370d4221472f35fce250ba1f620f7f37` |
| `cpu386_faults.bin` | 80386 raw ROM, F0000h | 65536 | `21a28fe8cbe12c742318f1694c5f2501f2bc107a936f586a845adb0ac7ad506b` |

Defender via `tools/scan-download.ps1` found no threats in both EXEs and the
ROM. Copied both EXEs and the MSVC PDB to the active patch; did not change
its config or attach/edit disks. The default ROM was not replaced. Logs and
frames are under patch `diagnostics/compiler-fault-*`; build logs are
`diagnostics/x86-audit/build-fault-{msvc,mingw}.log`. No downloads or MIPS
build. The broad CPU goal remains active; this fixes one shared failure
mechanism and adds executable coverage, not a test for every instruction.

## 2026-09-27 Cygwin MinGW rebuild from committed compiler support

Reverified the requested Cygwin MinGW-w64 path from commit `08acb110` with
the installed GCC `14.4.0`, target `x86_64-w64-mingw32`, `-O2 -g`, static
GCC support libraries and computed-goto dispatch. MSVC remains the default.

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File tools/scan-download.ps1 homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag mingw-08acb110
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
```

Build and link succeeded; existing source warnings remain. The PE32+ x86-64
EXE is 3335781 bytes, SHA256
`12be7926905d2535ae03758d9d7ea167663d4f696ce25775482e3e150564b25a`.
The active patch's `pico_286_win_mingw.exe` is byte-identical. The default
MSVC `pico_286_win.exe` was not replaced. Defender found no threats.
Imports are dbghelp, GDI32, KERNEL32, msvcrt, USER32 and WINMM only;
there is no Cygwin or extra MinGW runtime DLL dependency.

The smoke test reached POST `80:FF`, responded to register/frame queries,
and produced a nonblank 614400-byte RGB565 frame. CR0 was `80000011`
(protected mode and paging). The POST EE output SHA256 was
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`,
matching the earlier MSVC/Zig/MinGW runs. This is not full instruction or
DOS application conformance coverage. No disk images were attached.
Both build and patch config hashes are unchanged after the test; the
user's pre-existing patch config edit remains unstaged.

Diagnostics: patch `diagnostics/x86-audit/build-mingw-08acb110.log` and
`diagnostics/compiler-mingw-08acb110/`. No downloads or MIPS rebuild.

## 2026-09-27 Selectable Windows compilers: MSVC, Zig, Cygwin MinGW-w64

Added `-Compiler MSVC|Zig|MinGW`, with MSVC as the default. MSVC is discovered
through Visual Studio's `vswhere` and developer shell; MinGW accepts
`-CygwinRoot` and otherwise searches `tools/cygwin64` and `C:/cygwin64`.
Object directories are separated by compiler. The MIPS/WSL build is unchanged.

MSVC portability work preserves the existing guest data layout: scoped packing
pragmas and alignment macros, static assertions for SFT/XMS offsets and sizes,
C linkage for CPU/OPL state, externally visible audio sample functions,
explicit C switch labels instead of GNU case ranges, and Win32 replacements
for directory scanning, bit scans, atomic exchange and memory fences. MSVC
uses switch dispatch; Zig/MinGW retain computed goto by default. Debug logs
now identify the Windows compiler. Guest instruction semantics are unchanged.

Toolchains and references:

- Visual Studio Community 18, MSVC toolset `14.51.36231`, Windows SDK
  `10.0.26100.0`; `/std:c11`, `/std:c++14`, `/MT /Zi /O2`, linker `/DEBUG`.
  [Developer shell](https://learn.microsoft.com/en-us/dotnet/framework/tools/developer-command-prompt-for-vs),
  [C11 mode](https://learn.microsoft.com/en-us/cpp/build/reference/std-specify-language-standard-version),
  [packing](https://learn.microsoft.com/en-us/cpp/preprocessor/pack),
  [alignment](https://learn.microsoft.com/en-us/cpp/cpp/align-cpp),
  [InterlockedExchange](https://learn.microsoft.com/en-us/windows/win32/api/winnt/nf-winnt-interlockedexchange),
  [MemoryBarrier](https://learn.microsoft.com/en-us/windows/win32/api/winnt/nf-winnt-memorybarrier).
- Existing Zig `0.16.0`, target `x86_64-windows-gnu`, debug `-O2`.
- Cygwin setup `2.937` installed locally under ignored `tools/cygwin64`, with
  no administrator elevation, global PATH change, shortcuts, or root-directory
  registry registration. MinGW-w64 GCC `14.4.0`, binutils `2.47`, headers/runtime
  `14.0.0`, winpthreads `14.0.0`. Target checked as `x86_64-w64-mingw32`;
  `-std=gnu11`, `-std=gnu++14`, `-O2 -g`, `-static` at link time.
  [Cygwin installation](https://cygwin.com/install.html),
  [native Windows cross-compilers](https://cygwin.com/faq.html#faq.programming.win32-no-cygwin),
  [GCC response files](https://gcc.gnu.org/onlinedocs/gcc/Overall-Options.html).
  `cygpath` and quoted response files preserve paths and string-valued macros
  across PowerShell/Win32/Cygwin argument parsing.

Downloads and security:

- Installer: `https://cygwin.com/setup-x86_64.exe`, saved in `tools/downloads`.
  SHA512 matched `https://cygwin.com/sha512.sum`:
  `6acea47c59781c9e7f544a18d53935d59df6e44d5d52ac95ee165671b8e388820455eebf30ccc7d254b00c3d0eb694269a0f8dc84b17944c1f355dac9c5aafcc`.
- Package mirror: `https://mirrors.kernel.org/sourceware/cygwin/`; setup's
  signature verification was left enabled. Cache: `tools/downloads/cygwin`.
  Used `--no-admin --no-write-registry --no-shortcuts --quiet-mode hidden`,
  separate `--download` / `--local-install`, `--root` / `--local-package-dir`,
  and packages `mingw64-x86_64-gcc-core,mingw64-x86_64-gcc-g++,mingw64-x86_64-binutils,mingw64-x86_64-winpthreads`.
- `tools/scan-download.ps1` / Defender reported no threats for the installer,
  package cache, installed tool directory (including the completed install),
  and the MSVC, Zig and MinGW generated executables.
- Initial sandboxed network access failed. A download retry succeeded; the
  first local installation left missing dependencies/postinstall errors, fixed
  by rerunning local setup with explicit winpthreads. Final setup returned 0.
  Setup logs remain in `tools/cygwin64/var/log`.

Build and verification commands (from the repository root):

```powershell
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -DebugLog
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler MinGW -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_mingw.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/build_pico_286_windows.ps1 -Compiler Zig -DebugLog -NoPatchCopy -Out C:/Work/r36sx_disasm/homebrew/pico_286/build/pico_286_win_zig.exe
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win.exe -Tag msvc
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_mingw.exe -Tag mingw
powershell -ExecutionPolicy Bypass -File homebrew/pico_286/tests/smoke_windows_build.ps1 -Exe homebrew/pico_286/build/pico_286_win_zig.exe -Tag zig
tools/cygwin64/bin/x86_64-w64-mingw32-objdump.exe -p homebrew/pico_286/build/pico_286_win_mingw.exe
```

All three compile/link successfully and run the existing `test386.bin` to
POST `80:FF`, with protected mode and paging active. Their POST EE result files
match byte for byte (SHA256
`f09ab657081f52c559a8b64f843b8293b4cff0da164893dbd904822c81c04a19`).
Debug mailbox register/frame queries work; each nonblank frame contains 614400
RGB565 bytes (640x480). Tests attach no disk images, temporarily replace only
the build-directory config, and restore its original bytes in `finally`.
The active patch config and MIPS executable are untouched. This comparison
does not certify complete CPU conformance or validate Doom/disk/audio behavior.

Final generated PE32+ x86-64 artifacts (pre-commit verification builds identify
base `021a021e69c1`, dirty=1):

| Build file | Bytes | SHA256 |
| --- | ---: | --- |
| `build/pico_286_win.exe` (MSVC) | 829440 | `cc9bb1d7b5d3aa7cbf49c378efc6019ff3875c8668695131e3ff6513c6728198` |
| `build/pico_286_win_mingw.exe` | 3335781 | `7cb779692a66fe53df1098ddd32926b17c4fd17c2e5c64ee0b0307c2dd122a8a` |
| `build/pico_286_win_zig.exe` | 975872 | `534d433cf690074922769fcdf48aeb4eb9e2f7e0a6e0f7402549078d8d9fa88d` |

Deployed MSVC EXE and matching `pico_286_win.pdb` (8159232 bytes) to the active
patch, plus the MinGW EXE under `pico_286_win_mingw.exe`. EXE copy hashes match.
MinGW imports only dbghelp, GDI32, KERNEL32, msvcrt, USER32 and WINMM; no Cygwin
or extra MinGW runtime DLLs. MSVC imports only system Windows DLLs as well.

Build logs are in patch `diagnostics/x86-audit/build-{msvc,msvc-final,zig,mingw}.log`;
runtime logs, register reports, frames and ROM outputs are in
`diagnostics/compiler-{msvc,zig,mingw}`. Early MSVC attempts exposed GNU syntax,
CRT declarations and linkage differences; early MinGW attempts exposed argv
quoting, include-path and missing winpthreads issues, all resolved for these
builds. Existing narrowing/unused/format/possible-uninitialized warnings remain;
this was not a general warning-cleanup task. The smoke harness also needed
shared log reads and result hashing after process shutdown for MSVC's CRT.
`git diff --check` and the project skill validator passed. No MIPS rebuild.

## 2026-09-27 X86-03: preserve XCHG operand addresses

Reordered XCHG byte/word/dword handlers to commit the r/m operand before
changing the source register. Both EA evaluations now use the original
registers. Added local abort checks for decode/read/write failures; those
checks compile out in the specialized 8086 core.

References: [Intel 80386 PRM XCHG](https://pdos.csail.mit.edu/6.828/2005/readings/i386/XCHG.htm)
and [AMD APM vol. 3 rev. 3.19, XCHG pp. 316-317](https://kib.kiev.ua/x86docs/AMD/AMD64/24594_APM_v3-r3.19.pdf).

Expanded the production-source probes to cover 8/16/32-bit operands, both
address widths, high-byte aliases, all register/register pairings, flag
preservation and injected decode/read/write faults. The original handlers
failed both the address regression and the first byte-alias case. Fixed
handlers pass all 384 added cases and the original address regression.

```powershell
wsl --exec python3 /mnt/c/Work/r36sx_disasm/homebrew/pico_286/tests/audit_cpu_helpers.py --output-dir /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/x86-audit
```

Full suite: 9 groups pass, 3 still fail for the separately tracked signed BT
index and REP addr16 wrap bugs. GCC/UBSan compiles the verbatim handler slices;
memory and exception services remain test stubs, not an integrated CPU run.
Temporary artifacts are deleted. No downloaded tools, new ROMs or image edits.
The user requested MSVC instead of Zig while this fix was in progress; the
Windows compiler migration and its integration build are a separate change.

## 2026-09-27 X86-02: IDIV32 overflow and dividend construction

Added the INT64_MIN/-1 guard before host division, and changed the F7 /7
EDX:EAX concatenation to unsigned shifting followed by signed interpretation.
This fixes both UBSan-reproduced errors without using 128-bit arithmetic in
the emulator. The tests alone use a 128-bit oracle on the WSL host.

Reference: Intel 80386 PRM IDIV and AMD APM vol. 3 revision 3.19, IDIV
pp. 162-164, linked in the X86-01 entry and the audit TODO. Only their shared
16/32-bit legacy semantics are applied.

Verification command:

```powershell
wsl --exec python3 /mnt/c/Work/r36sx_disasm/homebrew/pico_286/tests/audit_cpu_helpers.py --output-dir /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/x86-audit --case idiv16_overflow --case idiv16_boundaries --case idiv32_overflow --case idiv32_boundaries --case idiv32_dividend_assembly --case conditions --case adc_sbb8
```

All seven groups pass, including 100,680 IDIV32 helper/opcode cases and the
IDIV16 regressions. Both IDIV32 overflow and negative-shift probes failed before
the fix. Temporary local probe artifacts were removed; no tools were downloaded.

The first Windows build attempt hit Zig global-cache `AccessDenied`; the retry
uses a workspace-local cache. Full output is in the patch diagnostics directory
at `x86-audit/build-idiv32.log` (not staged).

```powershell
$env:ZIG_GLOBAL_CACHE_DIR = 'C:\Work\r36sx_disasm\homebrew\pico_286\build\zig-cache'
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
```

Retry succeeded (debug/O2, x86-64 PE), with existing source warnings and
nullability warnings while populating Zig's new runtime cache.
`build/pico_286_win.exe`: 976384 bytes, SHA256
`ace6094b0b2baa2d3d79dff5b801fd30891a7137eabb68d237c833339715eaca`.
No new antivirus scan was performed on this local build. No patch EXE,
configuration or disk-image changes; remaining CPU audit items stay open.

## 2026-09-27 X86-01: IDIV16 host-overflow guard

Fixed `op_idiv16` to report guest #DE before evaluating INT32_MIN / -1 in C.
The quotient range and guest error helper are unchanged. Added selectable
audit probes and 1,376,256 dividend/divisor checks, including zero divisors,
signed remainders, quotient limits and unchanged AX/DX on failure.

References: [Intel 80386 PRM, IDIV](https://pdos.csail.mit.edu/6.828/2005/readings/i386/IDIV.htm)
and [AMD APM vol. 3, revision 3.19, IDIV pp. 162-164](https://kib.kiev.ua/x86docs/AMD/AMD64/24594_APM_v3-r3.19.pdf).
AMD was used only for the common legacy operand behavior, not later CPU features.
The current AMD download URL returned HTTP 404, so the AMD-authored archived
manual was consulted instead. No executable tools were downloaded.

Commands:

```powershell
wsl --exec python3 /mnt/c/Work/r36sx_disasm/homebrew/pico_286/tests/audit_cpu_helpers.py --output-dir /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/diagnostics/x86-audit --case idiv16_overflow --case idiv16_boundaries --case conditions --case adc_sbb8
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -NoPatchCopy
```

The new boundary probe first reproduced the UBSan division error. After the
fix all four selected groups pass with GCC `-O2 -fsanitize=undefined
-fno-sanitize-recover=undefined`. WSL initially required sandbox escalation
(`E_ACCESSDENIED`); the authorized run succeeded. Temporary probes were removed.

Windows debug/O2 build succeeded with pre-existing warnings in FPU, audio,
redirector and pragma/inline declarations. Output is x86-64 PE executable
`build/pico_286_win.exe`, 976384 bytes, SHA256
`1c5871102eb133091b9aafb7760428515e8650acbbf82f1769aa2124dd82239a`.
No new antivirus scan was performed on this local build. No patch executable,
configuration or disk image was modified. X86-27 (#DE return IP by CPU model)
and the remaining audit items are not closed by this fix.

## 2026-09-05 x86 source audit and component probes

Audited integer opcode handlers and shared CPU helpers at `28c46e23` against
Intel's 80386 Programmer's Reference Manual. Findings, source locations,
documentation links, review scope and follow-up tests are recorded separately
in [TODO_X86_SOURCE_AUDIT.md](TODO_X86_SOURCE_AUDIT.md).

Ran `tests/audit_cpu_helpers.py` using installed WSL Python/GCC with
`-std=c11 -O2 -fsanitize=undefined -fno-sanitize-recover=undefined`.
Compilation succeeded. Two groups passed (conditions and ADC/SBB8); six
probes reproduced five outstanding findings (IDIV16/32 host overflow, signed
BT memory indexes at two widths, XCHG address aliasing and REP addr16 wrap).
Exit status 1 is the expected failing regression baseline, not a build error.
The audit document contains the exact repeatable command.

Only temporary locally generated C/native probe files were built and then
removed. No emulator binary, ROM, FAT image or patch configuration was changed;
no new tools were downloaded. Windows/MIPS emulator builds and integrated ROM
tests were not run in this documentation/review task.

## 2026-08-01 VGA/VBE conformance pass

Reviewed VGA Attribute Controller, Graphics Controller write modes, and VBE
ModeInfoBlock behavior against FreeVGA/OSDev-compatible VGA references and the
VESA VBE Core Functions standard.

Code changes:

- Kept Attribute Controller palette registers separate from DAC RAM and routed
  16-color planar rendering through AC palette -> DAC index -> RGB565 shadow.
- Rebuilt the first 64 DAC entries as an EGA-compatible palette for standard
  16-color VGA/EGA modes.
- Reset VGA register state for BIOS text modes `00h`/`01h`.
- Corrected VGA write mode `2` to use documented per-plane color expansion.
- Made VBE mode info match the implemented banked window model: window A only,
  no window B, no linear framebuffer.

Verification:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- Build completed with warnings only; no compiler errors.

## 2026-08-01 80386 paging conformance pass

Reviewed the paging model against Intel and AMD system-programming references:

- Intel 80386 Programmer's Reference Manual, sections 6.4, 9.8.14, and 5.2.
- Intel 64 and IA-32 Architectures SDM, Volume 3A paging/protection notes.
- AMD64 Architecture Programmer's Manual Volume 2, system programming.

Code changes:

- Added named #PF error-code bits and a shared 80386 page-access helper.
- Kept strict 80386 behavior: CPL 0..2 supervisor accesses ignore page R/W, and
  modern CR0.WP / reserved-bit / instruction-fetch #PF bits are not generated.
- Matched the debug page translator with the main translator's PDE/PTE
  permission checks.
- Fixed 32-bit hardware task-switch CR3 ordering: the incoming TSS image is
  read through the old task page tables first; the new CR3 becomes active before
  loading LDTR and visible segment descriptors for the incoming task.

Verification:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- Build completed with warnings only; no compiler errors.

## 2026-06-27 diagnostics directory routing

Moved generated diagnostic files out of the Pico-286 run directory and into a
single configurable diagnostics directory.  `[debug] diagnostics_dir` defaults
to `diagnostics`; relative debug-control response paths and artifact paths are
resolved under that directory.  Existing configs with
`debug_control_artifact_dir=.` now use the diagnostics root instead of the
application root.

Covered outputs:

- `diagnostics/pico_286.log`
- `diagnostics/pico_286_fallback.log`
- `diagnostics/pico_286_debug.out`
- `diagnostics/memory_dump_NNN/`
- `diagnostics/emergency_dump_NNN/`
- `diagnostics/test386-ee-output.txt`
- debug-control binary dump files from `mem`, `vmem`, `vram`, and `screen`

Verification:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
python homebrew\pico_286\tools\pico286_debug_client.py --timeout 5 ping
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\.tmp\pico_286_diagnostics_dir_mips
```

The Windows debug build completed and copied `pico_286_win.exe` to the active
patch directory.  A short live smoke test returned `ok 1`/`pong` and produced
`diagnostics/pico_286.log`, `diagnostics/pico_286_debug.out`, and
`diagnostics/pico_286_fallback.log` under the patch directory.

The WSL/GCC MIPS release build also completed into `.tmp` to verify the device
compat header path.  `.gitignore` now ignores the new patch-copy
`diagnostics/` directory plus legacy root-level `memory_dump_*`,
`emergency_dump_*`, and `pico_286_debug.out` runtime files.

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- Size: 977,920 bytes
- SHA256: `D14B8C9839C7F75740007CA3D1CCF13C4FF10B0D523CFA1A13A97B5BABBD2B27`
- Build completed with warnings only; no compiler errors.
- Defender scan: found no threats in both the build output and patch copy.
- MIPS verification output: `.tmp/pico_286_diagnostics_dir_mips`
- MIPS size: 710,204 bytes
- MIPS SHA256: `990935B9EA207ADB49B5721EEE1C709277872B2E0C3F163F51484C53D338EDFC`
- MIPS Defender scan: found no threats.

## 2026-06-27 single-loop Windows debug build

Built the current `single-loop` branch after merging recent emulator work into
that branch.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- Size: 974,336 bytes
- SHA256: `84C278C3E726C17492D42A65F70CC15C6C40274865DB9BC0078EAA7CEEF9C5B4`
- Build completed with warnings only; no compiler errors.
- Defender scan: found no threats in both the build output and patch copy.

## 2026-06-14 Protected-mode state in emergency dumps

Extended Pico-286 emergency memory dumps so `registers.txt` includes special CPU
state needed to debug DOS memory-manager and protected-mode failures:

- control registers `CR0`, `CR2`, and `CR3`;
- debug registers `DR0..DR7` and test registers `TR0..TR7`;
- `GDTR`, `IDTR`, `LDTR`, and task-register selectors;
- visible segment values and cached descriptor base/limit/access/flag state for
  `ES`, `CS`, `SS`, `DS`, `FS`, `GS`, `LDTR`, and `TR`;
- protected/v86 mode, native protected-mode cache state, CPL, and IOPL.

Verification:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\.tmp\pico_286_dump_pm_state_mips
```

The Windows debug build completed and copied `pico_286_win.exe` to the active
patch directory. The WSL/GCC MIPS release build completed into `.tmp`. A live
debug-control `dump` smoke test against a temporary patch-copy run created
`memory_dump_001/registers.txt` with the new `control_registers`,
`debug_registers`, `descriptor_tables`, and `descriptor_cache_*` lines.

## 2026-06-14 FreeDOS menu regression check

Investigated a regression where the active Windows patch build no longer showed
the FreeDOS memory-manager boot menu. The failing build had included an
uncommitted experimental BIOS `INT 13h` vector trap that intercepted execution
at `F000:E82E` before opcode fetch and manually popped an interrupt frame after
calling `diskhandler()`. The log showed repeated `BIOS INT13 vector trap`
entries and the guest reached the JemmEx/default boot path without the menu
being visible.

Removed that experimental trap from the working tree and rebuilt:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result:

- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
  was rebuilt at `2026-06-14 13:48:20`.
- Live debug-control framebuffer captures showed BIOS POST at 0.5s, the
  FreeDOS memory-manager menu at 2.0s, and the same menu still counting down at
  6.0s.
- The new log no longer contains `BIOS INT13 vector trap`.

## 2026-06-14 Live debug-control mailbox

Added a file-mailbox debug-control interface for live Pico-286 diagnostics.
Debug builds poll `pico_286_debug.cmd` from the config directory, remove it
after reading, and write `pico_286_debug.out` with `ok 1` or `ok 0`.

Supported commands:

- `ping`
- `regs`
- `mem <address|seg:off> <length> [file]`
- `vram [offset] [length] [file]`
- `screen [file]`
- `key`, `keydown`, `keyup`
- `dump`, `stopdump`, `help`

The helper client is `homebrew/pico_286/tools/pico286_debug_client.py`.

Verification:

- Windows debug build succeeded and was copied to the active patch directory.
- Live smoke test against `pico_286_win.exe` returned `ok 1` for `ping`,
  returned live CPU registers for `regs`, and read BIOS bytes from
  `mem F000:FFF0 16`.
- WSL/GCC MIPS release build succeeded to `.tmp/pico_286_debug_control_mips`.

## 2026-06-14 Copy Volkov Commander to hdd2_1gb

Copied the `VC` directory from the active patch `hdd.hdd` image to
`hdd2_1gb.hdd` using WSL `mtools`, without loop-mounting either image.

Source image:

- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd`
- FAT partition offset: `32256`
- Source path: `::/VC`

Target image:

- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2_1gb.hdd`
- FAT partition offset: `16384` (MBR start sector `32`)
- Target path: `::/VC`

Commands used:

```powershell
wsl mcopy -s -m -i /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 ::/VC /mnt/c/Work/r36sx_disasm/.tmp/vc_from_hdd_to_hdd2_1gb_preserve/
wsl mcopy -s -m -o -i /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2_1gb.hdd@@16384 /mnt/c/Work/r36sx_disasm/.tmp/vc_from_hdd_to_hdd2_1gb_preserve/VC ::/
```

Verification:

- `mdir ::/VC` on `hdd2_1gb.hdd@@16384` shows 25 files.
- Total copied file size: `434779` bytes.
- File timestamps were preserved with `mcopy -m`; the directory timestamp is
  the copy time.

Follow-up serial update:

- Command:
  `wsl mlabel -N 20260614 -i /mnt/c/Work/r36sx_disasm/patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2_1gb.hdd@@16384 ::FREEDOS2025`
- Verified with `mdir`: label remains `FREEDOS2025`, volume serial is now
  `2026-0614`, distinct from the source `hdd.hdd` serial `2026-0529`.

## 2026-06-14 HMA dump and ATA reset diagnostics

Investigated the remaining FreeDOS/JemmEx `COMMAND.COM` failure from the latest
patch screenshot and memory dump. The on-screen failure happens after JemmEx
loads and DOS allocates disk buffers in HMA; the captured registers show
execution at `FFFF:1CB7` (`0x101CA7`), but the previous dump only wrote
conventional `ram.bin`, so the active HMA/XMS code bytes were not available.

Memory dumps now include `xms.bin` and `hma.bin`, and `registers.txt` records
the A20 state plus configured XMS/HMA byte counts. Ctrl+R also resets the new
PATA task-file state after disk config reload, so direct ATA port users cannot
inherit a stale DRQ/command phase from the previous guest session.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result: Windows debug build completed and copied `pico_286_win.exe` to the
active patch directory. Existing warnings remain in FPU, audio, VGA, and
redirector sources.

Artifact verification:

- SHA256:
  `A6478AA732EA4A837BE53D13CC1FD213DC7F0E499448D550B65D88FACFA383AB`

## 2026-06-14 PATA task-file port emulation

Built the Windows debug emulator with `build_pico_286_windows.ps1 -DebugLog`
after adding host-side primary and secondary ATA task-file I/O ports for
Pico-286 hard-disk images. The build completed and copied `pico_286_win.exe`
to the active patch directory.

## 2026-06-14 Complete Ctrl+R machine reset state

Tightened the Pico-286 soft reset path so Ctrl+R no longer inherits stale CPU
or host-side state from the previous guest run.

Reset now clears the interpreter's general registers, visible segment
registers, segment base/cache arrays, LDTR/TR descriptor caches, FLAGS,
prefix/ModRM scratch state, pending exception/debug state, and x87 state via
`OpFinit()`.  The existing emulator BIOS bootstrap contract remains
`FFFF:0000`; moving 286/386 models to their architectural high reset vectors is
left as a separate BIOS mapping change.

Soft reset also resets HOSTRPC stream/session state and closes the network
redirector's host files and find handles, so a new DOS boot cannot see stale
host resources after guest memory was cleared.

Rebuild command:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result: Windows debug build completed and copied `pico_286_win.exe` to the
active patch directory. Existing warnings remain in FPU, audio, and redirector
sources.

Artifact verification:

- SHA256:
  `9A973458B0C4941F9093EFF1FD2BE76C54A0026FE14F852132512A1A436FCAB3`
- Microsoft Defender scan via `tools/scan-download.ps1`: no threats found.

## 2026-06-14 Disk-read failure and reset A20 state

Investigated the recurring "disks stop reading / COMMAND.COM not found"
symptom in the active patch log:

- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.log`

The current host disk layer did not report `fread`, `fwrite`, `fseek`, invalid
CHS/LBA, or out-of-range failures. The attached hard disks were mounted with
auto geometry matching their image layout in this test:

- `hdd0=images/hdd2_1gb.hdd`: `1024,64,32`
- `hdd1=images/hdd.hdd`: `65,16,63`

The failure instead followed a soft reset after a memory manager had enabled
A20. The second boot reached the same protected-mode setup code but then
faulted on `0F 00 D0` (`LLDT AX`) and spiraled into repeated INT 6/triple-fault
diagnostics. Reset now clears the emulated 8042 output-port A20 gate and the
CPU interpreter protected-mode cache bit so Ctrl+R starts DOS from the same
power-on A20 state. The A20 behavior was cross-checked against the XMS
specification note that HMA access depends on enabling A20, and against the
IBM PC/AT-compatible convention that BIOS leaves A20 disabled before handing
control to DOS.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result: build succeeded and copied the Windows debug executable to
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`.
Existing warnings remain in FPU, audio, and network redirector sources.

Artifact verification:

- SHA256:
  `1ADF2BDCD82216386D5BA732F60FFF935268AD9A44181F4F40FEEFAC918C3376`
- Microsoft Defender scan via `tools/scan-download.ps1`: no threats found.

## 2026-06-14 JemmEx HMA/INT13 Diagnostics

Investigated the remaining full FreeDOS boot failure shown in:

- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/screenshots/pico_286_win_20260614_103241_1e56ef20_000.bmp`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/screenshots/pico_286_win_20260614_103251_1e56ef20_001.bmp`

The failing screen appears after `JemmEx loaded` and after FreeDOS reports
`Diskbuffers = ... in HMA`, then DOS cannot load
`C:\FreeDOS\BIN\COMMAND.COM`.  That makes the first suspect the interaction
between XMS/HMA/A20 state and disk reads into DOS-managed buffers rather than
the image file itself disappearing.

Reference checked: Microsoft/Lotus/Intel/AST, *eXtended Memory Specification
(XMS), version 2.00*, July 19, 1988.  The spec defines HMA as the first
64 KB of extended memory, officially `FFFF:0010h..FFFF:FFFFh`, and notes that
disk I/O directly into HMA is not recommended.  The new diagnostics therefore
log both XMS/HMA ownership and INT 13h transfer destinations.

Changes:

- Added `R36SX_DEBUG_XMS_TRACE` and `R36SX_DEBUG_DISK_TRACE`, enabled by
  `DEBUG=1`.
- Added XMS trace lines for version, HMA request/release, A20 enable/disable
  and query, EMB allocation/free, and EMB move requests.
- Fixed XMS Query A20 to return `BL=00h` on a successful state query, matching
  the XMS success/error convention instead of leaving stale `BL` state.
- Added INT 13h CHS/LBA trace lines with drive, sector location, guest transfer
  buffer, destination memory class (`ram`, `hma`, `xms`, `a20-wrap`, etc.),
  path (`bulk` vs `mapped`), A20 state, and image offset.
- Moved the shared `XMS_PSRAM_OFFSET` definition to `emulator.h` and made the
  device/swap HMA memory backends treat HMA as offset 0 inside XMS, matching the
  host/Windows memory backend.
- Reset now clears the configured XMS backing memory on the host/butter path,
  instead of clearing only the first HMA-sized slice.

Build commands:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\.tmp\pico_286_mips_hma_debug_test
```

Result: Windows debug build completed and copied `pico_286_win.exe` to the
active patch directory.  WSL/GCC MIPS release test build completed into `.tmp`.
Both builds still emit the existing warning set in unrelated FPU/audio/
redirector/helper code.

## 2026-06-14 Configurable PS/2 Mouse Interface

Added a `mouse_type` config setting with `serial` and `ps2` values.  The default
remains `serial`, preserving the existing COM1 Microsoft serial mouse path.
When `mouse_type=ps2`, host mouse events are routed through an emulated 8042
auxiliary PS/2 mouse channel on ports `60h/64h`.

Implemented the 8042 pieces needed by DOS PS/2 mouse drivers:

- controller configuration byte read/write commands `20h/60h`;
- auxiliary-port enable/disable/test commands `A8h/A7h/A9h`;
- controller self-test and first-port test commands `AAh/ABh`;
- controller output-port read/write `D0h/D1h` retained for A20;
- `D4h` "next byte to second PS/2 port" command;
- status bit 0 for output full and bit 5 for second-port mouse data;
- generic PS/2 mouse ACK/reset/identify/status/defaults/enable/disable,
  set-sample-rate, set-resolution, stream/remote/read-data commands;
- 3-byte generic PS/2 mouse packets delivered through IRQ12 when enabled by the
  controller config byte.

References checked:

- OSDev `I8042 PS/2 Controller`, especially ports `60h/64h`, status bits,
  controller commands, configuration byte, output port, and second-port `D4h`.
- OSDev `PS/2 Mouse`, especially generic packet bits and mouse command set.
- Wikipedia `PS/2 port` for IBM PS/2 origin and electrical/protocol overview.

Note: a directly usable public IBM/Intel command table was not found during this
pass, so the implementation follows the OSDev PC-compatible 8042/PS/2 summaries.

Builds:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\homebrew\pico_286\pico_286
```

The first Windows build attempt caught a local typo in the PS/2 reset path
(`r36sx_ps2_mouse_buttons` vs `ps2_mouse_buttons`).  After fixing it, both
Windows and MIPS/GCC release builds succeeded with the existing upstream warning
sets.

Artifacts:

- `homebrew/pico_286/build/pico_286_win.exe`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- `homebrew/pico_286/pico_286`

Hashes:

```text
E05AE5C9DF27C184D7548F6558B1188E2B9CB7ECECC0470122CC70345D6B822B  pico_286_win.exe
1BF7BAEF90919D4A3DEAF9AD4184999C8DEB8A0A468A359C8C92FE865FEEF26F  pico_286
```

Microsoft Defender scans found no threats in the Windows build executable, the
patch-copy Windows executable, or the MIPS executable.

## 2026-06-14 Intel 386 Double-Fault Classification

Changed protected-mode exception delivery to follow Intel 80386 PRM
Section 9.8.8, Tables 9-3 and 9-4.  Nested exception delivery now classifies
the active and nested exceptions as benign, contributory, or page fault before
deciding whether to deliver the nested exception serially or convert it to
`#DF`.  Exceptions while invoking the double-fault handler still latch a
triple fault.

Changed files:

- `homebrew/pico_286/r36sx_port/r36sx_cpu_80286_interrupts.inl`

Verification:

```powershell
git diff --check -- homebrew/pico_286/r36sx_port/r36sx_cpu_80286_interrupts.inl
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result: Windows debug build completed and copied `pico_286_win.exe` to the
active patch directory.  The build still emits existing warnings in unrelated
FPU/audio/redirector code.

## 2026-06-14 Explicit BIOS Write Protection

Split BIOS read presence from write protection.  `r36sx_bios_rom_contains()`
continues to describe externally supplied readable ROM bytes such as the FDPT
and test BIOS images, while the new `r36sx_bios_rom_write_protected()` models
the system BIOS ROM window as write-protected for all BIOS modes.  All memory
write backends now consult the write-protection helper before writing RAM/UMB
storage, so guest x86 writes to `F0000h-FFFFFh` are explicitly ignored instead
of relying on gaps in the memory dispatch.

Changed files:

- `homebrew/pico_286/r36sx_port/r36sx_bios_rom.c`
- `homebrew/pico_286/r36sx_port/r36sx_bios_rom.h`
- `homebrew/pico_286/pico-286/src/emulator/memory.c`

Verification:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result: Windows debug build completed and copied `pico_286_win.exe` to the
active patch directory.  The build still emits existing warnings in unrelated
FPU/audio/redirector code.

## 2026-06-13 FDPT F000 JemmEx retest

Rebuilt the Windows debug executable with the fixed-disk parameter table
relocated from the UMB range to the system BIOS range (`F000:0000`) and copied
the result to the active patch directory:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Then ran the patch copy `pico_286_win.exe`, waited 45 seconds, requested a
Windows UI memory dump, and captured a screenshot:

- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/memory_dump_001/`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/screenshots/pico_286_win_20260613_220433_d543b28f_000.bmp`

Result: FreeDOS with JemmEx still stops at `Bad or missing Command Interpreter:
C:\FreeDOS\BIN\COMMAND.COM ...`. The JemmEx warning changed from the previous
split `c000-dfff` plus `e100-efff` shape to one continuous `c000-efff` range,
confirming that the old FDPT placement at `E0000h` did create a visible ROM/RAM
overlap in UMB space, but that overlap is not the only cause of the remaining
`COMMAND.COM` failure.

## 2026-06-13 Windows RTC host-time default

Changed the Windows build's RTC default so `rtc_start_time` in `pico_286.conf`
no longer freezes guest time unless `rtc_use_system_time=0` is explicitly set.
`rtc_use_system_time` defaults to `1` for `_WIN32` builds and `0` for
MIPS/device builds, preserving the fixed config-driven clock on handhelds.

Rebuild command:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- SHA256:
  `A74432447D432F82C63D600DCA1869EBE446493D4CAA56305A3EC634A7C1F81F`
- Verification: F12 screenshot after launch was saved as
  `pico_286_win_20260613_214433_f8cf083c_000.bmp`, confirming that the Windows
  build used the host system date instead of the configured
  `rtc_start_time=2026-06-03 00:00:00`.

## 2026-06-13 Windows full FreeDOS protected-mode boot crash

Investigated a Windows-only hard close while booting a full FreeDOS install from
the patch copy.  The first reproduced failure exited with `0xC00000FD`
(`STATUS_STACK_OVERFLOW`).  A Windows crash handler/minidump path now writes
`pico_286_crash.txt` and `pico_286_crash.dmp` next to the patch executable when
the host process faults.

The minidump and `pico_286.log` showed recursive protected-mode exception
delivery:

```text
INT 21h from CPL3/DPMI code -> IDT read -> #PF err=00000005 -> #DF -> triple fault
```

Checked the current Intel 64 and IA-32 SDM page, whose system programming guide
covers memory management, protection, task management, and interrupt/exception
handling:

```text
https://www.intel.com/content/www/us/en/developer/articles/technical/intel-sdm.html
```

The fix separates normal guest linear accesses from CPU-internal system table
accesses.  Guest loads/stores still derive the page U/S check from current CPL,
while descriptor-table, IDT gate, TSS, task-switch, and I/O-permission-bitmap
accesses use supervisor/system paging semantics.  A guarded double/triple-fault
path was also added so a real unrecoverable exception delivery failure produces
an emergency dump instead of recursing until the Windows stack overflows.

Rebuild command:

```powershell
powershell -ExecutionPolicy Bypass -File homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -Out .\homebrew\pico_286\build\pico_286_win.exe
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- Build succeeded with the existing `network-redirector.c.inl` unused-variable
  warnings.
- Smoke run of the patch Windows executable stayed alive for 45 seconds and was
  killed by the test timeout: `timeout_killed exit=-1`.
- No new `pico_286_crash.txt` update and no new `emergency_dump_*` directory
  were produced.
- Fresh log lines show the previous failing `INT 21h` now reads a valid
  protected-mode gate and is handled:
  `IDT[21] ... sel=0008 ... valid=1`, followed by
  `software INT 21 handled=1`.

## 2026-06-05 C0000-EFFFF upper memory

Freed the PC address range `C0000h..EFFFFh` for DOS upper memory blocks.  VGA
memory remains reserved at `A0000h..BFFFFh`, and BIOS/test ROM code remains
reserved at `F0000h..FFFFFh`.

The old Lo-tech EMS page frame used `C0000h..CFFFFh`, so this build disables
the first-megabyte EMS page-frame window while keeping the backing EMS/XMS
storage code available.  That avoids overlapping an EMS window with the new UMB
range.

Memory layout changes:

- UMB allocator range: `C0000h..EFFFFh`
- `upper_kb` maximum: `192`
- `upper_kb` default in configs: `192`
- With `total_memory_kb=16384`, the physical RAM above 1 MB is `15360 KB`.
  UMBs are carved from the first megabyte and do not increase that limit.

Rebuild command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -HostRpcTrace -Out .\homebrew\pico_286\build\pico_286_win.exe
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- Output SHA256:
  `B502C4DA6109C96D0E2E7545CF45EB52DD2AB205F87AEC2539FB9C507A5E8552`
- Patch copy SHA256:
  `B502C4DA6109C96D0E2E7545CF45EB52DD2AB205F87AEC2539FB9C507A5E8552`
- Build succeeded with the existing upstream/debug warnings.

## 2026-06-05 Windows drive LED busy-state

Enabled the drive LED for the Windows debug renderer and moved disk activity
from an event pulse to an explicit busy lifetime.  The shared host disk I/O
layer now calls `r36sx_pico286_disk_activity_begin()` immediately before
`fseek`/`fread`/`fwrite`/`fflush` and
`r36sx_pico286_disk_activity_end()` immediately after the host I/O completes.
This covers CHS/LBA HDD/FDD transfers and BIOS boot-sector reads through the
same path.

The Windows renderer draws the same lower-right red LED as the device MiniFB
renderer.  Real disk I/O keeps it solid while the operation is in progress; the
older timed blink remains only as a fallback for any legacy event-style caller.

Rebuild command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -HostRpcTrace -Out .\homebrew\pico_286\build\pico_286_win.exe
```

Result:

- Output: `homebrew/pico_286/build/pico_286_win.exe`
- Patch copy: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286_win.exe`
- SHA256: `089AAE686EFDD24DCA24D04B52403EBCB48B61AF620BA538DC951C2655C0B5CB`
- Build succeeded with the existing `network-redirector.c.inl` unused-variable
  warnings from debug tracing.

## 2026-06-05 hdd2 FAT16 rebuild

Investigated failed guest-to-host copies where Volkov Commander printed
`Run chkdsk: Bad FAT I/O: 0x000000dd` while copying from the guest `D:` disk.
The HOSTRPC log showed the destination host file was created successfully, but
no HOSTRPC `WRITE` request followed, so the failure happened while DOS was
reading the source guest disk.

External `mtools` reproduced the source-disk problem:

```bash
MTOOLS_SKIP_CHECK=0 mdir -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2.hdd@@16384 ::/
```

The old `hdd2.hdd` partition boot sector was FAT16 with 4 sectors per cluster
on a 200 MB partition.  That produces about 102,183 data clusters, which is too
many for FAT16.  A temporary read-only FAT16 parser recovered the existing
files without warnings:

```text
recovered files=445 dirs=25 bytes=48696665 warnings=0
```

The image was rebuilt with the same MBR/partition size, but a valid FAT16
layout using 8 sectors per cluster:

```bash
cp patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2.hdd .tmp/hdd2_new.hdd
mkfs.fat -F 16 -s 8 -S 512 -f 2 -r 512 -h 32 -n "R36SX HDD2" --offset=32 .tmp/hdd2_new.hdd
MTOOLS_SKIP_CHECK=0 mcopy -s -o -i .tmp/hdd2_new.hdd@@16384 .tmp/hdd2_recovered/* ::/
```

Verification:

```bash
dd if=.tmp/hdd2_new.hdd of=.tmp/hdd2_new_part.img bs=4M skip=16384 iflag=skip_bytes status=none
fsck.fat -vn .tmp/hdd2_new_part.img
MTOOLS_SKIP_CHECK=0 mcopy -n -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2.hdd@@16384 ::/SUPAPLEX/ADLIB.SND /tmp/r36sx_adlib_final.snd
```

Result:

- Old corrupted-image backup: `.tmp/hdd2_corrupt_backup.hdd`
- Old SHA256: `7C72965E5EDBEF367678BBB8D508C842FDE098CE9E0F223901EDDF5DE5EA4550`
- New patch image: `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd2.hdd`
- New SHA256: `5DF281B26FEC5F86ED1F227EEEE721C97EEA219F75CC7F422D5CA0A05E8E75AE`
- `SUPAPLEX/ADLIB.SND` SHA256 after reading from the rebuilt image:
  `c4fe7865157ee8f98282a847f055ef8ff5b75a729aed82b49913220a8fb5cf44`
- `fsck.fat -n`: no filesystem errors; 51,141 data clusters.

## 2026-06-05 HOSTDRV SHSUCDX-style find state marker

Compared HOSTDRV's find-first/find-next DTA/SDB state with SHSUCDX.  SHSUCDX
stores the first search-data byte as zero-based drive number with the high
network-state bits set (`drive_number | C0h`), not as an ASCII drive letter.
HOSTDRV now writes and checks the same marker shape through `dta_drive_marker`.

Rebuild command:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -i.\homebrew\pico_286\pico-286\tools\ -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated `HOSTDRV.COM` inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified SHA256:

```text
cdc6c0e3b47ab1932380adcec4fd4cde10307a4870fcbd370b3b22fda32af39b  HOSTDRV.COM
```

## 2026-06-05 HOSTDRV chained INT 2Fh register restore

Compared HOSTDRV's `INT 2Fh/AH=11h` path with SHSUCDX's `New2F`/`Main2F`
dispatch.  SHSUCDX restores the original caller register set before chaining a
redirector callback to the previous `INT 2Fh` handler.  HOSTDRV now mirrors that
behavior for `redir_chain`: it saves original `AX/BX/CX/DX/DI` on entry,
discards them on handled callbacks, and restores them only when the callback is
not for the mapped HOSTRPC drive/SFT/DTA.

Rebuild command:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -i.\homebrew\pico_286\pico-286\tools\ -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated `HOSTDRV.COM` inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified SHA256:

```text
5aba4082b28f0f185c12a247b09c0586bfb39953112e74b7776774d298992325  HOSTDRV.COM
```

## 2026-06-05 HOSTRPC shared NASM include

Moved the guest-side HOSTRPC port ABI constants out of `hostdrv.asm` into
`homebrew/pico_286/pico-286/tools/hostrpc.inc`.  `hostdrv.asm` and
`hostrpc_test.asm` now include the same file for port numbers, request layout,
command ids, magic/version fields, and request flags.

Rebuild commands:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -i.\homebrew\pico_286\pico-286\tools\ -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -i.\homebrew\pico_286\pico-286\tools\ -f bin .\homebrew\pico_286\pico-286\tools\hostrpc_test.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostrpc.com
```

Updated both COM files inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostrpc.com ::/HOSTRPC.COM
```

Verified SHA256:

```text
a4c4131fb995365001846d90ed2ea3933c84e651ac60e70d6f59fb4f81519124  HOSTDRV.COM
884792e0a6405bee9d4f4939a32183e68ad5186f0da10db6f59999db5de748a5  HOSTRPC.COM
```

## 2026-06-05 HOSTDRV process cleanup

Closed the HOSTDRV TODO item for safe DOS process cleanup.  `HOSTDRV.COM` now
keeps a small resident sidecar table that maps HOSTRPC file handles back to the
SFT entries it opened, plus a count of live find handles.  `AX=1122h` and
`AX=111Dh` only issue `CMD_CLOSE_ALL` when HOSTDRV actually owns live host
resources, then clear the sidecar state and chain to the previous redirector.

Rebuild command:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated `HOSTDRV.COM` inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified SHA256:

```text
a4c4131fb995365001846d90ed2ea3933c84e651ac60e70d6f59fb4f81519124  HOSTDRV.COM
```

## 2026-06-05 HOSTDRV chdir state

Closed the HOSTDRV TODO item for mapped-drive current-directory state.
`HOSTDRV.COM` now sends `CMD_CHDIR` to HOSTRPC instead of accepting CHDIR as a
no-op.  HOSTRPC verifies that the target is a host directory, stores a
normalized current path for the mapped drive, and applies it to later relative
guest paths.

Rebuild commands:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -HostRpcTrace -Out .\homebrew\pico_286\build\pico_286_win.exe
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Updated `HOSTDRV.COM` inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified SHA256:

```text
e6fc2b2422f732ee875033a821fd70890cf3d45e23d0f3265b466d586b9d104a  HOSTDRV.COM
c5d41c4defa8e146c9f3e46dd88ce0f1556f7ddd5f43215e8873240c17053abe  pico_286
```

## 2026-06-05 HOSTRPC real DOS metadata

Closed the HOSTDRV TODO item for real host metadata.  HOSTRPC now translates
host `stat()` data to DOS attribute bits and packed DOS local date/time.  Find
results carry real timestamps, while GETATTR/open responses return DOS time in
the request block `reserved` word and DOS date in the low word of `bytes_done`.
HOSTDRV now copies those values into GETATTR `CX/DX` and SFT time/date fields.

Rebuild commands:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -HostRpcTrace -Out .\homebrew\pico_286\build\pico_286_win.exe
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Updated `HOSTDRV.COM` inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified SHA256:

```text
bb3ec3a6acbc582b3de8ad8cc5003ee1c3393245d0e81f59c1ee93ea6de105a5  HOSTDRV.COM
45da93dd6a9da55b195a372b232e0e74dd346fc2e3f8b8089f6d24e4bfff366b  pico_286
```

## 2026-06-05 HOSTDRV not-for-us redirector chaining

Closed the HOSTDRV TODO item for redirector ownership checks.  Path callbacks
now inspect explicit `X:` prefixes in the SDA filenames, SFT callbacks verify
HOSTDRV's `SFT_DEVICE_INFO` marker, and find-next checks the hidden DTA/SDB
owner marker before touching HOSTRPC.  Non-HOSTDRV callbacks restore the saved
registers and continue through the previous `INT 2Fh` handler.

Rebuilt and updated `HOSTDRV.COM` in the patch and inside `hdd.hdd`:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified SHA256:

```text
9637ca2a1fea4761ee27d6ed5ee878112a9602b10a26873ed6540c86169abb28  HOSTDRV.COM
```

## 2026-06-05 HOSTDRV clear request segment fix

Fixed the final `HOSTDRV_TODO.md` audit item: `clear_request` now sets `ES=CS`
before clearing the resident request block with `rep stosw`.  DOS redirector
callbacks may enter with `ES` pointing at caller-owned SFT/DTA data, so the
helper now saves and restores `ES` explicitly.

Rebuilt the DOS driver:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated `HOSTDRV.COM` inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified patch copy and in-image copy:

```text
8f8ba977805140d2c408ca762f82babb287933031b90e6c2d342b95c895b6a0b  HOSTDRV.COM
```

## 2026-06-05 HOSTRPC port pair layout

Reordered the private HOSTRPC I/O ports to make 16-bit guest I/O more natural:

```text
E360/E361  signature bytes R/H
E362       command write port, version readback
E363       status
E364-E367  request-block physical address
E368-E369  last RPC result
```

The emulator-side decoder now executes commands from `PORT_BASE+2` instead of
`PORT_BASE+8`; `HOSTDRV.COM` and `HOSTRPC.COM` were rebuilt with the same
layout.  The address ports remain little-endian and can be written as two
16-bit words at `E364h` and `E366h`.

Rebuild commands:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostrpc_test.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostrpc.com
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -HostRpcTrace -Out .\homebrew\pico_286\build\pico_286_win.exe
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Updated the DOS files inside `hdd.hdd` with WSL `mtools`:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostrpc.com ::/HOSTRPC.COM
```

Verified by copying both files back out of the image:

```text
3982c5d4179623d3dc37c2fb9761477ed17b66e0c83eb0cabecedad4fbfdb1e7  HOSTDRV.COM
884792e0a6405bee9d4f4939a32183e68ad5186f0da10db6f59999db5de748a5  HOSTRPC.COM
3c610d67737f1659256c5aa2750c0f1c12d36b181e96687769d63557d24b4f6c  pico_286
```

## 2026-06-05 HOSTDRV close reference count

Implemented the fourth `HOSTDRV_TODO.md` item: `INT 2Fh AX=1106h` now follows
the DOS SFT reference-count contract.  If several DOS handles still reference
one SFT, HOSTDRV decrements `SFT_TOTAL_HANDLES` and leaves the HOSTRPC handle
open.  The host-side handle is closed only when the SFT reaches its final
reference, then the SFT count is marked free with `FFFFh`.

Rebuilt the DOS driver:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated `HOSTDRV.COM` inside
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd` using
WSL `mtools`, no loop mount required:

```bash
MTOOLS_SKIP_CHECK=1 mcopy -o -i patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd@@32256 patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hostdrv.com ::/HOSTDRV.COM
```

Verified the image copy by reading it back with `mcopy`:

```text
d8168595a450f76b292680cff249a6cc343ef340374ea8d1385422380200a0c0  HOSTDRV.COM
```

## 2026-06-05 HOSTDRV extended open/create

Implemented the third `HOSTDRV_TODO.md` item: `hostdrv.asm` now handles
`INT 2Fh AX=112Eh`, the DOS 4+ extended open/create redirector callback used
by `INT 21h AX=6C00h`.  The handler reads action/mode/attribute words from the
DOS 4+ SDA, probes file existence through HOSTRPC `GETATTR`, then reuses the
existing SFT fill path for open/create/truncate and returns the documented
`CX = 1/2/3` opened/created/replaced status.

Rebuilt the DOS driver:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated `HOSTDRV.COM` inside the FAT16 partition in
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd` through
WSL loop mount at partition offset `32256` bytes, then verified the in-image
file against the patch copy:

```text
8e709fa372246742f15d1f788e29a801fd3ae4ccb4e210761e4e971d43e37365  HOSTDRV.COM
```

## 2026-06-05 HOSTDRV guest-to-host copy I/O error pass

Reviewed `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.log`
from a guest-to-host copy attempt.  The host side created
`H:\ARK2\DOH.CFG` successfully, but no `WRITE` callback followed in the log,
which pointed back to the SFT state returned by the DOS-side redirector.

Two fixes were applied:

- `hostdrv.asm` now clears the DOS 4+ SFT `unk0` dword at offsets `+7..+10`,
  matching the old emulator-owned redirector before it publishes the host file
  handle at offset `+11`.
- HOSTRPC now maps common filesystem conditions such as `EEXIST`, `EISDIR`,
  `ENOTEMPTY`, and `EINVAL` to conventional DOS error codes instead of the
  generic read/write fault.  In the supplied log `_rmdir("host\\ARK")` returned
  `errno=41`, which was being shown to DOS as error `29` / I/O error.

Rebuilt the Windows debug executable with HOSTRPC tracing and rebuilt
`HOSTDRV.COM`; the DOS driver was also copied into the FAT16 partition inside
`patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd`.

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286_windows.ps1 -DebugLog -HostRpcTrace -Out .\homebrew\pico_286\build\pico_286_win.exe
```

Verified in-image `HOSTDRV.COM`:

```text
f220bcad7e704ca284bbfb1bf9045279300a3a694dc141eaa522f114c22ad887  HOSTDRV.COM
```

## 2026-06-05 HOSTDRV 111Dh launch crash workaround

Analyzed the patch log from `HOSTDRV.COM` startup.  The crash happened right
after `HOSTRPC CLOSE_ALL` from the `INT 2Fh AX=111Dh` redirector callback:
the CPU returned to `0000:0017`, i.e. into the interrupt-vector table, and then
raised invalid opcode on IVT bytes.  RBIL describes `111Dh` as the
abort/close-all callback used after process termination, and DOS reaches it
while the TSR install path is still sensitive.

Temporarily removed the guest-side `111Dh` handler from `hostdrv.asm`; normal
open/read/write/close/find callbacks remain handled by HOSTDRV.  Rebuilt and
deployed the DOS driver:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\hostdrv.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hostdrv.com
```

Updated the copy inside `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/images/hdd.hdd`
by mounting the FAT16 partition at offset `32256` through WSL as root.  Verified
the in-image file:

```text
25946856284d9a3e40a5ba3d983d84809a349394195284f5c49bba22ec8a5607  HOSTDRV.COM
```

## 2026-06-03 DPMI disabled fallback invalid-opcode confirmation

Reviewed the new `C:/Temp/pico_286.log` run and screenshots from MK/SEA and the
DOS Benchmark Pack with `dpmi_host_enabled=0`.  The failure sequence is now
clear:

- the DOS program probes DPMI with `INT 2Fh AX=1687h`;
- because the built-in host is hidden, it then probes VCPI with
  `INT 67h AX=DE00h`, which is also not present;
- it enters protected mode itself through `LGDT`, `LIDT`, and `LMSW`;
- it still calls DPMI services (`INT 31h AX=0006h` and `AX=8002h`), which fail;
- after leaving protected mode it executes bytes from an error text block
  (`63 61 6C 20...`, ASCII `"cal Error..."`) and raises `INT 6`.

So the visible "Invalid Opcode" is not a normal missing instruction in the
benchmark code.  It is the no-DPMI fallback path falling through into data after
DPMI/VCPI startup failed.  The default config now leaves
`dpmi_host_enabled=1`; set it to `0` only when deliberately testing no-DPMI
fallback behavior.

## 2026-06-03 DPMI host config gate

Analyzed `C:/Temp/pico_286.log` from the failing `mk.exe` run.  The important
sequence was:

- `INT 2Fh AX=1687h` DPMI installation probe at `1750:6D83`.
- No protected `INT 31h` service calls before the crash.
- `INT 6` at `0084:20F0`, where the 256-byte context dump starts with data-like
  bytes `FF FF FF 00 00 FF FF FF`.

That pointed to a bad path chosen after the DPMI probe rather than a missing
ordinary 8086 opcode.  At this checkpoint the built-in DPMI host was hidden
behind `dpmi_host_enabled=0`; the newer entry above supersedes that default and
ships `dpmi_host_enabled=1` for extender testing.

The startup log now includes `dpmi_host=on/off` next to the CPU and x87 status.

Rebuilt with debug logging enabled:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -DebugLog -Strip -Out homebrew\pico_286\pico_286.debug
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.debug
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286.debug`
- Size: 469,420 bytes
- SHA256: `DE0A90C8B8DBEFE55C116B94B6F733A92B170AB300F176F745FEABA1D9CE9587`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-06-03 DPMI debug-log build

Enabled extra protected-mode and DPMI diagnostics for tracking DOS/4GW and
other extender failures.  The debug path now records DPMI service failures,
real-mode bridge start/done/timeout events, and protected-to-real interrupt
reflection results.  The counters are capped so a tight failure loop cannot
fill the log immediately.

Logs are written to:

- `/mnt/sdcard/MIPS_NATIVE/pico_286/pico_286.log`
- fallback: `/mnt/sdcard/pico_286.log`

Useful search markers in the log:

- `[PM] DPMI fail`
- `[PM] DPMI bridge start`
- `[PM] DPMI bridge done`
- `[PM] DPMI bridge timeout/fail`
- `[PM] reflect INT`

Rebuilt with debug logging enabled.  `-DebugLog` defines `DEBUG=1`; debug
builds intentionally use `-O2` instead of the release `-O3`.

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -DebugLog -Strip -Out homebrew\pico_286\pico_286.debug
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.debug
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286.debug`
- Size: 468,584 bytes
- SHA256: `9D278CC4E1CE3424CCADB56DC01FCD1ECD3ACD9FA287EB70A09CB0CB2DFD4F29`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-06-03 DPMI real-mode bridge

Implemented the first useful DPMI real-mode translation services:

- `INT 31h AX=0300h` now simulates a real-mode interrupt from the DPMI
  register block.
- `INT 31h AX=0301h` now calls a real-mode procedure that returns with `RETF`.
- `INT 31h AX=0302h` now calls a real-mode procedure that returns with `IRET`;
  `RETF 2` is also accepted for the documented flags-word discard case.
- Protected-mode software interrupts now try installed DPMI protected vectors
  first, then fall back to default real-mode reflection before raw protected
  IDT delivery.

`AX=0303h..0306h` are handled explicitly but still return unsupported until
real-mode callback stubs and raw mode-switch entry points are implemented.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip
```

## 2026-06-03 386 real-to-protected entry fix

Audited the Intel 80386 real-to-protected transition path against the Intel
80386 Programmer's Reference Manual and DPMI 0.9 entry rules while investigating
DOS/4GW hangs with only a blinking cursor.

Fixed two entry-path issues:

- Real-mode CS hidden-cache entries are now modeled as executable while CR0.PE
  has just been set and before the mandatory protected far transfer reloads CS.
  Intel documents that after setting PE the segment registers still point to the
  same linear addresses and CPL starts at zero.
- The DPMI real-to-protected entry now enables PE through `r36sx_cpu_set_cr0()`
  instead of directly setting the bit.  This switches the interpreter to the
  protected memory path before the entry stub returns through protected `RETF`
  and pops from a selector-based stack.
- `INT 2Fh AX=1687h` now returns the DPMI version in `DH:DL`; `SI` remains the
  zero-sized host private data area.  The previous `DX=0` made the host look
  like DPMI 0.0 even though `INT 31h AX=0400h` reports DPMI 1.0.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip
```

## 2026-06-03 strict 8086 address space and AT-memory gating

Audited the `cpu_model=8086` path against Intel 8086/8088 documentation and
AMD second-source 8086/8088 material.  The documented 8086 opcode set remains
enabled, while 80186/80286/80386 opcode gates continue to reject later
instructions in 8086 mode.

Fixed two capability leaks that were not plain opcodes:

- Real-mode address translation now enforces the original 8086/8088 20-bit
  physical address wrap.  `FFFF:0010` maps to physical `00000h`, and 16/32-bit
  accesses crossing `0FFFFFh` are split byte-wise so they wrap correctly.
- AT/286 memory services are hidden from `cpu_model=8086`: BIOS
  `INT 15h AH=87h/88h` now reports unsupported, and XMS installation checks
  through `INT 2Fh AX=4300h/4310h` no longer expose an XMS entry point.

Reference documents used for the audit:

- Intel, *The 8086 Family User's Manual*, October 1979.
- AMD, *Am8086/Am8088 16-Bit HMOS Microprocessors* data-sheet/manual material.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

- size: `567528` bytes
- SHA256:
  `6158F7B471800C286BC5297C0D4FD509CB88D7F2038732760D8989B17A265DAE`

## 2026-06-03 strict documented 8086 opcode filtering

Audited the `cpu_model=8086` decoder against Intel's documented 8086/8088
instruction set and the later 80186 additions.  The generation gates were
already present for the main 80186+ opcodes (`PUSHA/POPA`, `BOUND`,
`PUSH imm`, immediate `IMUL`, `INS/OUTS`, `ENTER/LEAVE`, `C0/C1` shifts) and
for 80386 prefixes/opcodes (`FS/GS`, `66h/67h`, and the `0Fh` extended map).

Tightened invalid ModR/M forms that were still accepted:

- `8D mod=3` (`LEA` requires a memory addressing form).
- `8F /1..7` (`POP Ev` is only `/0`).
- `C4/C5 mod=3` (`LES/LDS` require a memory far pointer).
- `C6/C7 /1..7` (`MOV r/m,imm` is only `/0`).
- `D6h`, `F6/F7 /1` undocumented compatibility aliases.
- `FE /2..7` (`INC/DEC byte` are only `/0` and `/1`).
- `FF /7`, plus far `CALL/JMP` with register ModR/M operands.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

- size: `567456` bytes
- SHA256:
  `A14013A8B176F11F20A428C8468E57EDDF938C12FEC674E57E83E4D1FA47165A`

## 2026-06-03 runtime x87 coprocessor switch

Added a runtime-configurable x87 math-coprocessor presence flag:

- `pico_286.conf` now writes `[cpu] x87_enabled=1` by default.
- The disk menu now has an `X87  ON/OFF` row.  Left/Right or A/Y toggles it.
- Saving an X87 change requests a soft reset, matching BIOS/CPU model changes,
  because most DOS software probes for a math coprocessor at startup.
- When X87 is disabled, `WAIT/FWAIT` behaves as no-op and ESC opcodes
  `D8h..DFh` only decode their ModR/M/displacement bytes without touching FPU
  state or memory.  This lets DOS probes see a machine without a coprocessor.
- Startup debug logging now includes `x87=on/off`.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

- size: `567248` bytes
- SHA256:
  `B351EE887D9EC1D9090F47638FC21ECC54419B38C38D53F145A1B1EF9F595573`

## 2026-06-03 disk menu frequency row cleanup

Removed the old visual decrement/increment markers from the disk menu frequency
row. The row now shows only the current value, for example
`FREQUENCY  20MHZ`; Left/Right still decrease/increase `cpu_mhz` in 1 MHz
steps.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

- size: `564128` bytes
- SHA256:
  `5528A16B21DF119C2C5F978CE0DCF97DDF2CE276BAD197C88A0A53ABC23B1C34`

## 2026-06-03 disk menu CPU and frequency controls

Added CPU controls to the Pico-286 disk menu.  The menu now includes:

- `CPU`: cycles between `8086`, `80286`, and `80386`.
- `FREQUENCY`: shows the current value, for example `20MHZ`, and edits
  `cpu_mhz` from 1 to 30 MHz in 1 MHz steps.

`OK` writes the selected values back to `pico_286.conf`.  CPU model changes
request a soft reset so opcode gating and BIOS startup use the new model.
Frequency-only changes update the runtime `exec86()` quantum without restarting
the app.  The config API now exposes setters for CPU model and whole-MHz
frequency, and the main loop refreshes the CPU timing cap when those values
change.

Rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Build succeeded.  Remaining warnings are the existing FPU/VGA/XMS/audio
warnings; the new disk-menu signed-compare warning was fixed before this build.

- `homebrew/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
- size: `564128` bytes
- SHA256:
  `5528A16B21DF119C2C5F978CE0DCF97DDF2CE276BAD197C88A0A53ABC23B1C34`

## 2026-06-03 real/protected interpreter memory split

Split the hot x86 interpreter memory model into separate real-mode and
protected-mode include files:

- `homebrew/pico_286/r36sx_port/r36sx_cpu_80386_real.inl`
- `homebrew/pico_286/r36sx_port/r36sx_cpu_80386_protected.inl`

`exec86()` is now a small router.  It calls the real-mode interpreter entry
while `CR0.PE=0`, and the protected-mode entry while PE is set.  The real-mode
path translates `segment:offset` directly as `segment << 4` and uses the
physical memory backend, avoiding descriptor-limit and paging checks for normal
DOS/BIOS execution.  The protected path keeps descriptor access checks, VM86
handling, and paging translation.  `r36sx_cpu_set_cr0()` updates the active
interpreter memory model immediately when guest code changes PE during an
instruction stream.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
```

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- `pico_286` size: `562468` bytes
- `pico_286` SHA256:
  `E9D19700FDDE4EC583E9BAC76D64FCED92F2E8A0DA9AA0ED5633CC519D14ED45`
- WSL/GCC build succeeded.  The compiler still reports the existing warning
  set in FPU, XMS, renderer, audio/helper code, and the old dispatch `res8`
  maybe-uninitialized warning.

## 2026-06-03 screenshot shared object and static archive

Moved screenshot file encoding out of the main Pico-286 executable into one
common runtime shared object, then added the same encoder as a static archive
for projects that want to link it directly:

- `homebrew/common/r36sx_screenshot_module.h`
- `homebrew/common/r36sx_screenshot_module.c`
- `homebrew/common/build_screenshot_so_wsl.sh`
- `homebrew/common/build_screenshot_a_wsl.sh`
- `homebrew/common/screenshot.so`
- `homebrew/common/screenshot.a`

`r36sx_screenshot.c` keeps filename generation and directory fallback, then
loads `screenshot.so` lazily with `dlopen()` and passes the requested format to
`r36sx_screenshot_write_rgb565(path, pixels, width, height, format)`.  Format
`0` writes BMP and format `1` writes PNG.  BMP still has a small built-in
fallback if the module is missing.

Runtime lookup order:

1. `R36SX_SCREENSHOT_SO` environment variable.
2. `/mnt/sdcard/MIPS_NATIVE/common/screenshot.so`.
3. `./screenshot.so`.
4. `screenshot.so` through the dynamic loader path.

This removes zlib from the main `pico_286` ELF.  `readelf -d` now shows zlib
only on `screenshot.so`:

- `pico_286`: no `NEEDED libz.so.1`.
- `screenshot.so`: `NEEDED libz.so.1`, `NEEDED libc.so.6`.
- `screenshot.a`: exports `r36sx_screenshot_write_rgb565`; static users must
  link the target zlib when PNG output is enabled.

Rebuild commands:

```powershell
bash homebrew/common/build_screenshot_a_wsl.sh
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
wsl bash -lc "cd /mnt/c/Work/r36sx_disasm && ./homebrew/shell/build_shell_wsl.sh --strip --install"
```

Patch copy commands:

```powershell
New-Item -ItemType Directory -Force .\patches\disk_image_patch_pico_286\MIPS_NATIVE\common
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\common\screenshot.so -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\common\screenshot.so -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\common\screenshot.so -Destination .\disk_image\MIPS_NATIVE\common\screenshot.so -Force
```

Result:

- `pico_286` size: `557824` bytes
- `pico_286` SHA256:
  `6D235F5CC1189B635C2DE6729318E91CE831E7836D01A1009672D8CDC83BEBC3`
- `screenshot.so` size: `6232` bytes
- `screenshot.so` SHA256:
  `FA4DC587DB3788B67AFAAFD53AE8B2C612D057BAEA0CC8C0F5DF097BC86D267E`
- `screenshot.a` size: `4178` bytes
- `screenshot.a` SHA256:
  `7A1D0128C816ED5681CB80E61F01BE1B21B7E62999B546BD5171D9CC1549D6CC`
- `shell` size: `58700` bytes
- `shell` SHA256:
  `D9E619E2C406334E9BAF4082FDCC00412686416D0F3D6BFEF684797F9B88435A`
- Pico and Shell WSL/GCC builds succeeded.  Pico still reports the existing
  warning set in FPU, XMS, renderer, and audio/helper code.

## 2026-06-03 shared screenshot helper

Moved RGB565 screenshot saving into the shared homebrew helper:

- `homebrew/common/r36sx_screenshot.h`
- `homebrew/common/r36sx_screenshot.c`

Pico-286 now uses that helper for screenshot directory fallback, timestamped
filenames, optional build-hash filename suffixes, BMP output, and PNG output.
The Pico-specific screenshot preview/toast UI remains in `r36sx_minifb.c`.
Shell now uses the same helper for BMP screenshots.

Rebuild commands:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
wsl bash -lc "cd /mnt/c/Work/r36sx_disasm && ./homebrew/shell/build_shell_wsl.sh --strip --install"
```

Result:

- `pico_286` size: `558496` bytes
- `pico_286` SHA256:
  `D2325F9C5DDA123ABAE4050EB2F090EF530AE8AA1146A0E8883BA970E8E5A6CC`
- `shell` size: `58668` bytes
- `shell` SHA256:
  `EC78C89301F0070812D5BF2F70061A28DA55227D99A5EF82E178FA19193CFD59`
- Pico patch copy and Shell patch/install copies were updated with the same
  binaries.
- WSL/GCC builds succeeded.  Pico still reports the existing warning set in
  FPU, XMS, renderer, and audio/helper code.

## 2026-06-03 BIOS RTC date/time services

Fixed DOS-visible RTC time by replacing the old hardcoded BIOS `INT 1Ah`
date/time stubs with values from the emulated CMOS/RTC counter.

Implemented:

- `INT 1Ah AH=02h`: read RTC time as packed BCD `HH:MM:SS`.
- `INT 1Ah AH=03h`: set RTC time from packed BCD.
- `INT 1Ah AH=04h`: read RTC date as packed BCD `CC:YY:MM:DD`.
- `INT 1Ah AH=05h`: set RTC date from packed BCD.
- Shared RTC setter used by both BIOS calls and CMOS writes, so DOS and CMOS
  port access update the same emulated clock state.

Config updates:

- Source and patch `pico_286.conf` now use
  `rtc_start_time=2026-06-03 09:07:02`.
- Built-in fallback RTC start time is now `2026-06-03 00:00:00`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `557696` bytes
- `pico_286` SHA256:
  `4819842F9B274A1034EE3B82D15DC057EC62FA97752F89CB9001C49B7EF86F69`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-03 DPMI entry, vectors, and memory services

Extended the DPMI scaffold into a working real-to-protected entry path and added
the next group of `INT 31h` services checked against DPMI 1.0.

Follow-up audit of the 386 real-to-protected path found that protected interrupt
vectors installed through `INT 31h AX=0205h` were stored but ignored by normal
protected-mode `INT xx` delivery.  Software interrupts now dispatch an installed
DPMI protected interrupt handler before falling back to the raw protected IDT.
This matches the DPMI interrupt chain rule and avoids bypassing DOS extender
handlers after the client enters protected mode.

Implemented:

- `INT 2Fh AX=1687h`: installation check now reports the host and returns a
  magic far-call entry point.  The entry switches the client to protected mode,
  creates initial CS/SS/DS/ES selectors, converts the PSP environment pointer,
  and returns through the normal protected `RETF` path.
- Protected-mode `INT 31h` dispatch is now intercepted before IDT delivery, so
  DPMI calls work after the mode switch.
- `AX=000Dh/000Eh/000Fh`: allocate specific selector and get/set multiple raw
  descriptors.
- `AX=0200h..0205h` plus `AX=0210h..0213h`: real-mode vector get/set, protected
  interrupt vector get/set, and exception vector storage.
- `AX=0500h..0503h`: committed linear memory info, allocate, free, and resize
  blocks using a small first-fit allocator over the configured XMS-backed linear
  memory area.
- `AX=0604h`: page size query, currently `4096` bytes.

Still not a full DPMI 1.0 host: real-mode interrupt/procedure simulation
(`0300h..0302h`), real-mode callbacks (`0303h/0304h`), raw mode switch
addresses/state save-restore (`0305h/0306h`), DOS memory block services
(`0100h..0102h`), locking/page mapping APIs, and full protected interrupt
reflection remain in the protected-mode TODO.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `555024` bytes
- `pico_286` SHA256:
  `03FA997F3A6A56A7B746161AA468D3FFCDEBFB62CD7E8D2FF388628E4946DF09`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 DPMI raw descriptor services

Extended the DPMI descriptor scaffold with additional DPMI 1.0 selector
services:

- `AX=0002h`: map a real-mode segment to a descriptor.
- `AX=000Ah`: create a data alias descriptor.
- `AX=000Bh`: copy a descriptor into an 8-byte client buffer.
- `AX=000Ch`: copy an 8-byte client buffer into a DPMI descriptor.

The implementation converts between the emulator's descriptor cache and Intel's
raw descriptor layout, and keeps all descriptors in the internal DPMI LDT-style
pool added by the previous step.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `546792` bytes
- `pico_286` SHA256:
  `B9B575D8C929320ABBC28BDBF4F4FC8608042E617FB6F65FEC332FBC863DDE80`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 DPMI LDT descriptor services

Added the first DPMI LDT-style descriptor pool and wired it into the protected
CPU descriptor decoder.  This step follows the DPMI 1.0 LDT descriptor services
and keeps the real-mode `AX=1687h` installation check disabled until a real
mode-switch entry exists.

Implemented `INT 31h` functions:

- `AX=0000h`: allocate one or more LDT descriptors.
- `AX=0001h`: free an LDT descriptor.
- `AX=0006h`: get segment base address.
- `AX=0007h`: set segment base address.
- `AX=0008h`: set segment limit with 386 page-granularity validation.
- `AX=0009h`: set descriptor access rights with DPMI DPL/type checks.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `544768` bytes
- `pico_286` SHA256:
  `9F7A2F69385CCAA8F23F22909557F7FD97F30C0B2A3177FC4B056A9F3857374D`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 DPMI INT 31h version scaffold

Added the first protected-mode `INT 31h` services checked against the DPMI
Committee Version 1.0 specification:

- `AX=0003h`: get selector increment value.
- `AX=0400h`: get DPMI version, host flags, CPU type, and IRQ bases.
- `AX=0401h`: get capabilities and vendor information string.

The real-mode `INT 2Fh AX=1687h` installation check still reports no host
because the protected-mode entry point is not implemented yet.  This keeps DOS
extenders from attempting a DPMI switch before the entry code and client state
block exist.

Reference checkpoints used:

- DPMI 1.0 descriptor selector increment service.
- DPMI 1.0 version/capabilities service return registers.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `541420` bytes
- `pico_286` SHA256:
  `4E4CAFB77756F6231A8101DD461E0520276AF05FF11F48BDE0CA31B1D3C3E9E3`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 DPMI probe and dispatcher groundwork

Created the first DPMI host scaffold against the DPMI Committee Version 1.0
specification.  `INT 2Fh AX=1686h/1687h` is now routed through a named DPMI
multiplex helper, and `INT 31h` has a separate dispatcher stub.  The host still
reports not installed for `AX=1687h` because there is no protected-mode entry
point yet; the `INT 31h` stub returns the DPMI 1.0 unsupported-function error
shape (`CF=1`, `AX=8001h`) and is ready for service-by-service expansion.

Reference checkpoints used:

- DPMI 1.0 client initialization and `INT 2Fh AX=1687h` entry discovery.
- DPMI 1.0 Appendix B error reporting, including unsupported function
  `8001h`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `540304` bytes
- `pico_286` SHA256:
  `85628D655471201CE2D2843BE17FD8C0BDF349A2D8E77C5075EC3E7ACC87DB54`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 VM86 rejects protected descriptor instructions

Descriptor-management and selector-validation instructions now distinguish
native protected mode from virtual-8086 mode.  `ARPL`, `LAR`, `LSL`, and the
`0F 00` group (`SLDT`, `STR`, `LLDT`, `LTR`, `VERR`, `VERW`) now raise invalid
opcode in VM86 instead of treating VM86 as normal protected mode.  This matches
the Intel rule that these protected-mode instructions are not recognized in
real-address or virtual-8086 mode.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `540744` bytes
- `pico_286` SHA256:
  `CC195A27C9B704E53EE499EEB7B5CB805305A73CE8F14CDEEB7676DDE684795E`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 VM86 LOCK IOPL trap

The `LOCK` prefix is now checked during prefix decoding in virtual-8086 mode.
When a VM86 task executes `LOCK` with `IOPL < 3`, Pico-286 raises `#GP(0)` at
the prefix address instead of silently accepting it.  This completes the
currently implemented set of Intel 80386 VM86 IOPL-sensitive opcodes around
flags, software interrupts, interrupt returns, `CLI`/`STI`, and `LOCK`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `539872` bytes
- `pico_286` SHA256:
  `A98F25789BED6C46F896CB9C4C351A046C2206EE59AF6FBB91C4B1CD630A0AFD`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 VM86 IOPL-sensitive flag and interrupt opcodes

Virtual-8086 mode now treats `PUSHF`, `POPF`, `INT imm8`, `IRET`, and `IRETD`
as IOPL-sensitive instructions.  If a VM86 task runs with `IOPL < 3`, these
opcodes now raise `#GP(0)` at the faulting instruction so a protected-mode
monitor can emulate or reflect them.  `CLI` and `STI` already used the shared
IOPL check, while `LOCK` is covered by the following build entry.  `INT3` and
`INTO` remain on their existing interrupt path, matching the 80386 behavior
that only `INT n` is intercepted this way.

Reference checked while implementing this: Intel 80386 Programmer's Reference
Manual, section 15.4, "Additional Sensitive Instructions".

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `540704` bytes
- `pico_286` SHA256:
  `09948F41345D0E032277F3ED1BF43FADADBC0839FDD9AC012E61295AD6FD96CF`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 protected software INT gate checks

Software interrupt opcodes (`INT3`, `INT imm8`, and `INTO`) now enter the
protected interrupt path with a software-interrupt flag.  In protected mode the
IDT gate DPL is checked against CPL, and a denied software interrupt raises
`#GP` with an IDT-style error code.  Hardware interrupts and CPU exceptions keep
using the non-software path, so their delivery is not incorrectly blocked by
gate DPL.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `540268` bytes
- `pico_286` SHA256:
  `EEFB97563D7565BECDD7EC722BC7BA20356B0D26DF1EBA880A4C563054F6AC7C`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 protected interrupt VM86 frames

Protected-mode interrupt/trap gates now switch to an inner-privilege stack
from the current TSS when the target handler runs at a numerically lower CPL.
Interrupts delivered while the guest is in VM86 mode now build the 386 VM86
interrupt frame: `GS`, `FS`, `DS`, `ES`, outer `SS:ESP`, `EFLAGS`, `CS`, and
`EIP`, plus an optional error code.  The handler entry clears `VM`/`RF`, clears
the VM86 data-segment caches, and enters the protected target `CS:EIP`.

`IRETD` with `EFLAGS.VM=1` can now consume that extended frame from ring 0 and
restore the VM86 task's real-mode-style visible segments and stack.  This is
still not a full VM86 monitor; software interrupt reflection and virtual
interrupt-flag semantics remain follow-up items.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `539712` bytes
- `pico_286` SHA256:
  `DC37C17D464E6A803F25D5A5241A70F0568322F67D142DFCB4A7C52563CDB989`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 386 TSS I/O permission bitmap

Added 80386 I/O permission checks for `IN`, `OUT`, `INSB`, `INSW`, `OUTSB`,
and `OUTSW`.  When protected code runs with `CPL > IOPL`, or when VM86 mode
is active, the emulator now checks the current 32-bit TSS I/O permission
bitmap at offset `66h`.  A set bit, missing 32-bit TSS, too-short bitmap, or
word access past the 16-bit I/O-port space raises `#GP(0)`.

`CLI` and `STI` still use the stricter IOPL-only helper because they are not
port I/O instructions.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `488664` bytes
- `pico_286` SHA256:
  `C9B1D05D1CCB895A2D636CA16947C70A51ED85189F0BC1FBBA85AA6790EA710A`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 initial VM86 task entry

Added the first virtual-8086 task-entry support for the 80386 protected-mode
path.  A 32-bit TSS whose saved `EFLAGS` has `VM=1` now loads `CS`, `SS`,
`DS`, `ES`, `FS`, and `GS` as real-mode segment values instead of validating
them as protected descriptors.  In VM86 mode, segment linear addresses use
`selector << 4`, segment reloads cache real-mode bases, and the effective CPL
reported to paging and privilege helpers is 3.

This is intentionally not a complete VM86 monitor yet.  I/O bitmap checks,
interrupt reflection, and full DOS-extender services still need their own
follow-up items.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `535908` bytes
- `pico_286` SHA256:
  `2314D0DA5972D8DAC6C02F5CE8D62311DD2B9380989701057FF405B2DCEF323B`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio/helper code.

## 2026-06-02 hardware task switching

Implemented the first hardware task-switching layer for 286/386 protected
mode.  `LTR` now marks the loaded TSS descriptor busy.  Far `CALL`/`JMP` can
target 16-bit or 32-bit TSS descriptors and task gates.  IDT task gates now
switch tasks instead of being rejected.  `IRET` with `NT` follows the current
TSS backlink.  Task switches save and restore the 16-bit/32-bit TSS register
images, update descriptor busy bits, set backlink for task `CALL`/interrupt
switches, clear the outgoing busy bit for task `JMP`/nested-task `IRET`, load
`LDTR`/`CR3`, and set `CR0.TS`.

The 16-bit and 32-bit immediate far `JMP` decoders now advance `IP/EIP` past
the selector before the protected transfer, so a task switch saves the address
after the full instruction.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Out .\homebrew\pico_286\pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `538512` bytes
- `pico_286` SHA256:
  `E1B3348B6402002390736455B81AB8405808C4F3D485C9103FB18BABBC16B3FF`
- Patch copy was updated with the same binary.
- WSL/GCC build succeeded with the existing warning set in FPU, XMS, renderer,
  and audio helper code.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 FWAIT and CPU-specific FLAGS masks

Implemented the `WAIT/FWAIT` opcode path and tightened `FLAGS`/`EFLAGS`
masking by configured CPU model.  `FWAIT` now checks `CR0.MP && CR0.TS` for
`#NM`, synchronizes the emulated x87 status word, and raises the x87 error
exception when an unmasked pending x87 fault is latched.  `PUSHF`, `POPF`, and
`IRET` now use explicit 8086/80286/80386 masks so 80286 real mode cannot
inherit stray 386-only bits.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `484632` bytes
- `pico_286` SHA256:
  `B704FF27A5D29755E62315AABF74E55F1937EF8B80838D0602A6A773D85DB22E`
- Embedded screenshot `HASH8`: `83c6c3d8`.
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 14:25:50`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 divide-error fault IP

Fixed the x86 `#DE` path for `DIV`, `IDIV`, and `AAM 0`.  These faults are
detected after the decoder has already fetched operands, so the CPU core now
restores IP to the start of the faulting instruction before calling interrupt
0.  The fix covers 8-bit, 16-bit, and 32-bit divide helpers.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `483248` bytes
- `pico_286` SHA256:
  `8C727096F86F44FDE82250F423CDE552FC638B692EC335B05407D8E56CF5CE1F`
- Embedded screenshot `HASH8`: `6c74c964`.
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 13:48:47`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 R2 physical Alt for on-screen keyboard

Added a third held physical modifier while the on-screen keyboard is visible:
`R2` now sends PC `Alt` down while the trigger is held and releases it on
trigger release, matching `L` for Shift and `R` for Ctrl.  The Alt keys on the
keyboard also highlight while physical `R2` is held, and the fit-height header
hint now includes `R2=ALT`.  Latched Shift/Ctrl/Alt no longer release an
equivalent physically held modifier, so holding `R2` cannot be cancelled by a
latched Alt keypress.  The context-menu key label was also expanded from `MNU`
to `MENU`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `483120` bytes
- `pico_286` SHA256:
  `968045A4CFDE3464566F86D1B3AD14CB4D84F2579F7149E7301766F5FBC2A356`
- Embedded screenshot `HASH8`: `b46f459c`.
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 13:39:49`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 neutral on-screen modifier labels

Changed the shared on-screen keyboard renderer so side-specific modifier keys
are drawn with neutral PC-style labels: `SHIFT`, `CTRL`, and `ALT`.  The
underlying key entries still keep their assignment labels (`LSHIFT`,
`RSHIFT`, `LCTRL`, `RCTRL`, `LALT`, `RALT`), so the key preset picker can still
save side-specific modifiers.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `482928` bytes
- `pico_286` SHA256:
  `D94D4F01C1FFB4D4B64DF9486BB5B2806F4D24CE6E68BE097C7691FAEE6EFD4A`
- Embedded screenshot `HASH8`: `1d6d1704`.
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 13:24:20`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 screenshot build hash filenames

Added `screenshot_build_hash` to `[screenshot]` in `pico_286.conf`.  When it
is `1`, screenshots include the first 8 hex digits of the embedded build
commit-object SHA-256:

```text
pico_286_YYYYMMDD_HHMMSS_HASH8_NNN.png
```

The current build embeds `c93853b3` as `HASH8`.  Set
`screenshot_build_hash=0` to keep the older timestamp-only name.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `482832` bytes
- `pico_286` SHA256:
  `FD3DD2C638D413FD900E3CF507F9BF39E68FE9D6A020B7BA54F0E475EE992C61`
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 13:17:46`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 CPU MHz throughput multipliers

Changed the `cpu_mhz` speed knob so it no longer maps one emulated x86
instruction to one host-side "cycle" at 1 MIPS/MHz.  Pico-286 now converts
`cpu_mhz` to `exec86()` instruction budgets with model-specific, round
historical throughput estimates:

- `8086`: `75,000` instructions/sec per MHz.
- `80286`: `150,000` instructions/sec per MHz.
- `80386`: `300,000` instructions/sec per MHz.

These round values are based on common period-performance figures: 8086 around
`0.75 MIPS @ 10 MHz`, 80286 around `1.5 MIPS @ 10 MHz`, and 386-class
systems around `11.4 MIPS @ 33 MHz`.  The parser stores the numeric MHz value
and recalculates `exec_loops` whenever either `cpu_model` or `cpu_mhz` changes,
so config key order no longer changes the result.

Reference pages used while choosing the rounded multipliers:

- https://www.microelec.patricklecoq.fr/guide/8086.html
- https://svho.omeka.net/items/show/2058
- https://www.dosdays.co.uk/topics/cpus.php

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `481852` bytes
- `pico_286` SHA256:
  `75420D3EAC08C84D2010CAA7A7F6857E1D50273D5AD49A8B991C22082D029A90`
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 13:07:26`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 screenshot RTC timestamp fix

Changed screenshot filename timestamps to use Pico-286's emulated RTC counter
instead of the Linux host clock.  The screenshot backend now calls
`r36sx_pico286_rtc_current_time_unix()`, which initializes CMOS/RTC state if
needed and then returns the same emulated time base that DOS reads through the
RTC ports.  Screenshot names keep the existing
`pico_286_YYYYMMDD_HHMMSS_NNN` format.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `481468` bytes
- `pico_286` SHA256:
  `187B8AD2D50664D4A7398084BEC2D074B10685BF63F83136906FF1FA3BC9C348`
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 12:54:34`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 BOUND register operand fix

Fixed the 80186+ `BOUND` instruction handling in the native Pico-286 CPU core.
The ModR/M `mod=11b` register-operand case is now named
`R36SX_MODRM_MOD_REGISTER` and rejected as an invalid opcode, because Intel
`BOUND` requires a memory bounds table.  Bounds failures now reset IP to the
start of the instruction before raising `R36SX_EXCEPTION_BOUND`, so INT 5 saves
the faulting instruction address instead of the IP after ModR/M decoding.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `481080` bytes
- `pico_286` SHA256:
  `E3DE5792CB365F3509B0D723546B56AAD0DA208C070E72B3B54E74973E580646`
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 12:46:43`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 ENTER nesting frame fix

Fixed the 80186+ `ENTER imm16, imm8` implementation in the native Pico-286
CPU core.  The nesting level is now masked to five bits, and nested ENTER
copies saved frame-pointer words from the caller's frame chain instead of
pushing BP addresses.  Plain `ENTER n,0` keeps its previous behavior, while
nested block-structured stack frames now match Intel's 16-bit ENTER semantics.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `480920` bytes
- `pico_286` SHA256:
  `9C01097017292A334D01D244837642D10ED8C2F6EA63B7D7A29F57B0C02FA21E`
- Patch config `[rtc] rtc_start_time` updated to `2026-06-02 12:35:04`.
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 active combo key preset switching

Changed native input handling so physical buttons with complex key preset
bindings are mutually exclusive.  If `Ctrl+A` is held and another physical
button mapped to `Alt+S` is pressed, Pico-286 now releases `Ctrl+A` before
pressing `Alt+S` instead of merging them into `Ctrl+Alt+A+S`.  Single-key
bindings still combine normally with other held single keys.  Side-specific
Shift/Ctrl/Alt keys were also marked non-repeatable.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath 'homebrew\pico_286\pico_286' -Destination 'patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286' -Force
```

Result:

- `pico_286` size: `480892` bytes
- `pico_286` SHA256:
  `6F67F1ACCE6D0E4169C6187E4CC42BB94D1B63BA6F169F709B15270AC025A806`
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 side-specific key preset modifiers

Added distinct on-screen keyboard picker keycodes for left/right modifiers:
`LSHIFT`, `RSHIFT`, `LCTRL`, `RCTRL`, `LALT`, and `RALT`.  The normal keyboard
still treats those visible modifier keys as latched Shift/Ctrl/Alt keys, while
the key preset picker can now save the side-specific labels into
`keypresets.conf`.  Pico-286 maps right Ctrl and right Alt through `E0`
extended scancodes.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `479036` bytes
- `pico_286` SHA256:
  `2A305B44DC1D75AD6DC3860A7A1EB3B0FE5F9EA886ADF4BF0D160AC0C7CF0723`
- Microsoft Defender scan: no threats found in the main and patch copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 debug builds force O2

Updated the WSL GCC build scripts so any `DEBUG=1`/debug-log build forces
`-O2`.  This applies both to the Windows wrapper and to the WSL shell script,
so an accidental `-DebugLog -OptLevel O3` or `--debug-log --opt-level O3`
is downgraded to `O2` before compilation.  Release builds can still use `O3`.

Verification command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --debug-log --opt-level O3 --strip --out .tmp/pico_286_debug_o2_test
```

Result:

- Build succeeded.
- The script printed: `Debug build requested; forcing --opt-level O2 instead of O3`.
- The normal release `homebrew/pico_286/pico_286` binary was not rebuilt by this
  change.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 host-drive commit and write-error handling

Fixed the DOS network redirector path used by `MAPDRIVE.COM` when copying from
an image-backed DOS drive to the host `H:` directory.

- `INT 2Fh AX=1107h` is now a real commit operation: it flushes the host file
  but keeps the SFT handle open. The old code shared the close path with
  `AX=1106h`, which could close a destination file while DOS still expected to
  keep writing it.
- Remote writes now treat short `fwrite()` results and `fflush()` failures as
  DOS errors instead of reporting success. This should surface SD-card full or
  host I/O failures as destination-write errors instead of letting DOS continue
  with inconsistent state.
- Successful remote writes now keep the SFT file size in sync with the updated
  file position.
- Error-only redirector log messages were added for failed remote read/write,
  commit, close, and flush paths. They are emitted only when the build uses
  `DEBUG=1`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

- `pico_286` size: `468844` bytes
- `pico_286` SHA256:
  `F7BB9242D3E92303EA4AB51358EF0832F2CAAB44C4456765DDF8CD2562ADFD7E`
- Microsoft Defender scan: no threats found in the main, patch, and
  `disk_image` copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 on-screen keyboard Scroll Lock LED

Added a small green lock-state LED to the on-screen `SL` key in the
cursor/system-key block. It reuses the Caps Lock LED renderer, stores the
`scroll_lock` state in the shared keyboard object, toggles that state when
`SL` is emitted, excludes Scroll Lock from key repeat, and includes the flag in
the Pico-286 MiniFB overlay cache signature.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

- `pico_286` size: `467716` bytes
- `pico_286` SHA256:
  `88F69DF93A51D391A769748F9156085996B7D65931CD9F620D8632F124E124B0`
- Microsoft Defender scan: no threats found in the main, patch, and
  `disk_image` copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 parameterized MAPDRIVE.COM

Updated `homebrew/pico_286/pico-286/tools/mapdrive.asm` so the DOS mapper
accepts an optional drive-letter argument.  `MAPDRIVE.COM` still defaults to
`H:`, but `MAPDRIVE G:` and `MAPDRIVE G` now register the same host directory
under another DOS drive letter.  Invalid arguments print a short usage message.
Pico-286 was also rebuilt because the generated `pico_286.conf` host-drive
comments are compiled string literals in `r36sx_disk_config.c`.

MAPDRIVE build command:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\mapdrive.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\mapdrive.com
```

- `mapdrive.com` size: `445` bytes
- `mapdrive.com` SHA256:
  `1E13203134903B01E7C131D4A0B366F45336F519AA6A42BEC4D5B245AE76FA0E`
- The rebuilt `.COM` was mirrored to
  `disk_image/MIPS_NATIVE/pico_286/mapdrive.com`.
- Microsoft Defender scan: no threats found in the patch and `disk_image`
  copies.

Pico-286 rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
```

- `pico_286` size: `467716` bytes
- `pico_286` SHA256:
  `12B3F725F87E2F9A9D374E49EB1F5CFA8101F90568EFB55545482E55F3DFA4F0`
- Microsoft Defender scan: no threats found in the main, patch, and
  `disk_image` copies.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-02 remove embedded host-drive mapper launch

Removed the R36SX-only embedded MAPDRIVE trampoline from Pico-286.  The disk
menu no longer has a `CONNECT DISK H:` action, the CPU core no longer injects a
COM stub at `9000:0100`, and the private `INT F1h` return path was removed.
Drive `H:` is now registered only by running the standalone `MAPDRIVE.COM`
inside DOS.  The `host_drive_path` config and `INT 2Fh/11h` network redirector
remain in place as the backend used by that DOS command.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
```

- `pico_286` size: `467652` bytes
- `pico_286` SHA256:
  `E86895862817FA229CEC141E259103E6453C1AA5EE702125E80D4F6E68D50A04`
- Microsoft Defender scan: no threats found in the main binary and patch copy.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 move on-screen keyboard F5-F8 group

The on-screen keyboard function-key row now moves the `F5`-to-`F8` block one
pixel to the right while keeping the `F9`-to-`F12` block in place.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `471108` bytes
- `pico_286` SHA256:
  `8BE6C8DA6E707415F4E66D792EA93B16AEC6D2AB15D4A049C2B550FF86BC93B8`
- Microsoft Defender scan: no threats found.

## 2026-06-01 fake on-screen keyboard navigation cells

The on-screen keyboard navigation grid now treats the visual gap between
`Esc` and `F1` as another `Esc` cell, and the gap between `F8` and `F9` as
another `F8` cell.  This keeps vertical movement predictable without adding a
separate redirect rule.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `471108` bytes
- `pico_286` SHA256:
  `1A349F9FCB7C4AEAA391705A261BD01D0DACEB8585D061C4E94D3BEFE51F7565`
- Microsoft Defender scan: no threats found.

## 2026-06-01 remember on-screen keyboard height mode

The on-screen keyboard now keeps its expanded/compact height choice across
close/open cycles.  `Select` still toggles the mode while the keyboard is
visible, but closing it no longer resets the choice.  The first open still
defaults to the expanded/full keyboard.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `471108` bytes
- `pico_286` SHA256:
  `268D8387EC0A4D1F531B9527E1836581EC2C8D141B1CC5D7FBADFCBF3D1BB721`
- Microsoft Defender scan: no threats found.

## 2026-06-01 shorter on-screen keyboard system-key labels

Shortened the on-screen keyboard cursor/system block labels: Scroll Lock now
draws as `SL`, and Pause Break now draws as `P/B`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `471108` bytes
- `pico_286` SHA256:
  `404F89A9C23A13E4AE93A1F62484600F85D5F182FC0C0BD3F86E6B5ACDAC31D7`
- Microsoft Defender scan: no threats found.

## 2026-06-01 on-screen keyboard navigation grid

The on-screen keyboard now uses the provided `key-map.csv` style 6x18
navigation grid instead of plain row/column index movement.  Repeated adjacent
cells model wide keys such as Backspace, Enter, Shift, Space, Menu, and Ctrl.
Horizontal movement skips over repeated cells and `empty` holes; vertical
movement starts from the wide key's middle cell, choosing the left-middle cell
when the width is even.  Hidden cursor-block keys are treated like empty cells.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `471108` bytes
- `pico_286` SHA256:
  `F9FAB2346903264F63C3976CE9AFF6CB33ECC2E17B5ED2380A0318110D4189EA`
- Microsoft Defender scan: no threats found.

## 2026-06-01 disk menu host-drive connected state

The disk menu now mirrors the emulator-side MAPDRIVE state.  Before `H:` is
connected the row reads `CONNECT DISK H: HOST/`; while the trampoline is
pending it reads `DISK H: CONNECTING TO HOST/`; after a successful MAPDRIVE
completion it reads `DISK H: CONNECTED TO HOST/` and repeat presses no longer
start another trampoline.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `469748` bytes
- `pico_286` SHA256:
  `75A00B846C9499BC03D698461E19829FE0F00D0193A5CFFE7999AABD7DFE6726`
- Microsoft Defender scan: no threats found.

## 2026-06-01 remove host-drive interrupt-depth gate

Removed the guest interrupt-depth gate from the disk menu `CONNECT DISK H:`
path.  That gate could keep the MAPDRIVE request pending forever at a normal
DOS prompt, because COMMAND.COM and DOS console input can wait inside an
`INT 21h` handler.  The connection path is back to the direct embedded
trampoline behavior, while retaining the unrelated repeated-press guard:
after a successful `H:` connection, later connect requests are ignored until
the VM is reset.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `468068` bytes
- `pico_286` SHA256:
  `19FD8A33A3B917E0E8D87951078F0EE85AA3A3E5EE2CD057BE7AA123CA89A77E`
- Defender CLI scan: found no threats in the main binary.  The patch and
  `disk_image` copies are bit-identical to the scanned binary.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 safer host-drive connect requests

Hardened the disk menu `CONNECT DISK H:` path against two edge cases:

- if the button is pressed while the emulated CPU is inside a guest interrupt
  handler, the MAPDRIVE trampoline request now stays pending and starts only
  after the corresponding real-mode `IRET` returns the interrupt depth to zero;
- after a successful connection, repeated `CONNECT DISK H:` presses are ignored
  instead of running the redirector registration again.

The guest interrupt depth is incremented only when `intcall86()` falls through
to the real-mode IVT path and decremented by real-mode `IRET`.  VM reset clears
the depth counter, pending request, in-progress marker, and connected flag.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `468196` bytes
- `pico_286` SHA256:
  `CC2E8CF295FCBBC60C628C5C21A4577ACC63965AA8EEF145810E03BE0601289B`
- Defender CLI scan: found no threats in the main binary.  The patch and
  `disk_image` copies are bit-identical to the scanned binary.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 disk menu action button spacing

Moved the disk menu `OK`/`Cancel` action row so it is anchored to the last menu
row instead of the bottom of the screen.  The action row now sits 58 pixels
below `EXIT APP`, matching the current gap between the last key preset binding
row and the `OK`/`Cancel` buttons in the key preset editor.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `467972` bytes
- `pico_286` SHA256:
  `0BDE17425438F4D9E41BFAEC21FD9A2BDA72805636A2F354B24467973B9C2925`
- Defender CLI scan: found no threats in the main binary.  The patch and
  `disk_image` copies are bit-identical to the scanned binary.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 disk menu host-drive connector

Updated the disk image menu to match the key preset editor layout more closely:
drive/config rows use the same compact row height and gap, the bottom action
row now has side-by-side `OK` and `Cancel` buttons, and the old `SAVE/APPLY`
row is replaced by `OK`.  Added a `CONNECT DISK H:` row after `HDD1 D:`.

`CONNECT DISK H:` no longer needs a separate `MAPDRIVE.COM` file copied into
the DOS disk.  Pico-286 now embeds a tiny MAPDRIVE-compatible COM trampoline in
the native executable, backs up RAM at `9000:0000`, copies the trampoline to
`9000:0100`, runs it in real mode, catches a private `INT F1h`, restores the
previous CPU/RAM scratch state, and leaves DOS's CDS/redirector changes in
place.  The command is refused if protected mode is active, if the scratch
segment is outside conventional RAM, or if DOS has not installed an `INT 21h`
vector yet.  `CONFIG.SYS` still needs `LASTDRIVE=H` or higher.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `467972` bytes
- `pico_286` SHA256:
  `1AB5A08924450FC5DA85239A68E8306EB1B791AF78C47A40B1F38B7CF92D81E4`
- Defender CLI scan: found no threats in the main binary.  The patch and
  `disk_image` copies are bit-identical to the scanned binary.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 compact 386 condition-code helper

Rewrote the shared 386 `Jcc`/`SETcc` condition helper so it evaluates the
eight even x86 condition predicates and applies the low opcode bit as the
standard inverse selector.  The comments now name the paired mnemonics
(`O/NO`, `B/NB`, `Z/NZ`, `LE/G`, and so on), which keeps the compact form
readable while avoiding 16 nearly duplicated switch cases.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `466180` bytes
- `pico_286` SHA256:
  `183D55AE623785F7DA6DF08BDFF7D37C5431B17AA959ACDF2A6EE70D63255FB1`
- Defender CLI scan: found no threats in the main binary.  The patch and
  `disk_image` copies are bit-identical to the scanned binary.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 debug invalid-opcode hex dump

Added a debug-only 256-byte code-context dump to the shared invalid-opcode
handler.  When `DEBUG` is enabled and the CPU trips INT 6, the log now prints
the usual register snapshot followed by 16 hex rows of 16 bytes from `CS`,
centered around the faulting opcode.  The byte at the faulting `IP/EIP` is
marked with `^`, which makes it easier to see the surrounding instruction
stream when DOS programs hit an unsupported opcode.

Validation and rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --debug-log --opt-level O3 --strip --out .tmp/pico_286_debug
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- Debug-log build succeeded; the new `DEBUG` path compiles.
- Release `pico_286` size: `466756` bytes
- Release `pico_286` SHA256:
  `D10CD2D26A83E7F735EA3E7FB2C9072903155E5B8876F6CA6C2022F42A790866`
- Defender CLI scan: found no threats in the main binary.  The patch and
  `disk_image` copies are bit-identical to the scanned binary.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 CPU physical memory width fast path

Changed the CPU core's paging-aware physical memory helpers to use the existing
native fast 16-bit and 32-bit memory accessors when `R36SX_NATIVE_FAST_MEMORY`
is enabled.  This avoids splitting every word/dword CPU memory access into
multiple byte backend calls for normal RAM while keeping byte fallback behavior
for unaligned/non-fast paths.  The optimization benefits many opcode paths at
once: `MOV`, stack operations, far control transfers, string operations, and
386 dword instructions all pass through these helpers.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `466756` bytes
- `pico_286` SHA256:
  `D10CD2D26A83E7F735EA3E7FB2C9072903155E5B8876F6CA6C2022F42A790866`
- Defender CLI scan: found no threats in the main binary, patch copy, and
  `disk_image` copy.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 protected far control transfers

Changed protected-mode `CALL FAR`, `JMP FAR`, `RETF`, and `IRET` handling so
the CPU core no longer just loads a new `CS:IP`.  Immediate and indirect far
forms now decode protected descriptors, accept 16-bit and 32-bit call gates,
check `CPL`/`DPL`/`RPL`, validate target code descriptors and offsets, and use
the current TSS `SSn:SPn/ESPn` entries for inter-privilege call-gate stack
switches.  Protected `RETF`/`IRET` now validate return selectors and restore an
outer `SS:SP/ESP` when returning to a less privileged ring.  Hardware task
switching through task gates/TSS descriptors is still intentionally rejected
with a protected fault and remains a separate TODO.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `467012` bytes
- `pico_286` SHA256:
  `66A75F6CB6B79E3B949E149F33CD1AA1864E9B434FEA2247417FB152A91BE2F8`
- Defender CLI scan: found no threats in the main binary, patch copy, and
  `disk_image` copy.
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 protected-mode segment access checks

Changed the CPU core so `getmem*` and `putmem*` go through protected-mode
segment limit/type checks instead of directly doing `segbase + offset`.
The REP MOVS/STOS RAM fast path now validates the whole source/destination
span before using the block-copy shortcut, and the remaining direct `ea`
reads for BOUND, LES/LDS, 386 far CALL/JMP, and memory bit-test operations are
guarded by the same segment access helper.

## 2026-06-01 stats Q glyph fix

Fixed the compact statistics overlay font by adding a 3x5 `Q` glyph.  The
`QPS` row no longer loses its first letter when the `Fn` + D-pad `Down`
statistics overlay is visible.

## 2026-06-01 app statistics QPS

Added `QPS` to the `Fn` + D-pad `Down` statistics overlay.  It counts main-loop
quanta per second, i.e. how many host `while (running)` loop passes completed
per second.  The overlay now shows five rows: `X86`, `QPS`, `READ`, `WRITE`,
and `FPS`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `461352` bytes
- `pico_286` SHA256:
  `7AEF3381E8430036DF134D6EE5925E164E86200C738BA0AEC4A428D2DE53DB8D`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard Caps LED and Backspace label

Adjusted the `CAPS` key label/LED layout: the green Caps Lock LED moved one
pixel left, and the `CAPS` text is centered between the key's left edge and the
LED's left edge.  Backspace now uses the same left-arrow glyph as the cursor
block before the `BS` label.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `462100` bytes
- `pico_286` SHA256:
  `B7FB1F62C4FDA67DE2D46B31240145B03EECFC6CAE8C1695D6E509FFE2AF1490`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard bottom-row alignment

Adjusted the PC-style on-screen keyboard bottom row so its visual guide
columns match the rows above: `WIN` is now 1.5 units wide and ends under `A`,
the spacebar ends under comma, and `MNU` starts under the `=`/`F10` guide
column.  The row remainder is split between the spacebar, right Alt, and right
Ctrl instead of putting all extra pixels into one key.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `462100` bytes
- `pico_286` SHA256:
  `0A4A6C2E0D489CD15B49C24280530B0BB658EBD21566D60C13750BC1F36DF418`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard default fit-height compact 80

The on-screen keyboard now opens in fit-height mode by default, just tall
enough to show all key rows.  Select collapses it to an 80 px compact panel and
toggles back to fit-height mode.  The compact panel hides the header hints so
the fixed 80 px area is used for keys and scrolling; fit-height mode still
shows the button hints in the header.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `462100` bytes
- `pico_286` SHA256:
  `103BB2C61FCDF47AD007FC75864E21B6BDD9B75ABC2C9B20A6C49714A23C1689`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard header spacing

Removed the `DOS KBD ABC` / `DOS KBD SYM` prefix from the on-screen keyboard
header.  The header now shows only the physical-button hints, with double
spaces between each hint so the labels are easier to scan.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `462100` bytes
- `pico_286` SHA256:
  `69EA74C2893E6F49E527D6D3A812B870E1C20535289E702785DFA8D1423450AC`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard fit-height toggle

Select now toggles the on-screen keyboard between the compact 96 px panel and a
fit-height panel instead of closing the keyboard.  The expanded panel is only
tall enough to show all six key rows at once; it is not full-screen, and keeps a
one-pixel key-area gap above and below the keys.  Fn tap remains the show/hide
shortcut.

The Pico-286 overlay path now allocates keyboard overlay buffers for the
maximum fit-height panel and stores the exact saved overlay rectangle before
restoring it, so switching panel height cannot restore the wrong rows.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `462100` bytes
- `pico_286` SHA256:
  `EDF4B2D97354206AA1153B197510758B9C0ABA955589BCBA74825994A8DE0D66`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard Caps Lock LED

Added a small green Caps Lock indicator to the right side of the on-screen
`CAPS` key.  The keyboard module now tracks Caps Lock state, uses it when
choosing uppercase/lowercase labels, and excludes Caps Lock from key repeat so
holding the physical confirm button does not toggle it repeatedly.  Pico-286's
keyboard overlay cache signature now includes Caps Lock state so the LED and
labels refresh correctly in overlay mode.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `461920` bytes
- `pico_286` SHA256:
  `4404F86A95107A1AAC20822A130EFB8D4FFA331BDBFB6DFE392E2DA8E9C900DB`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard bottom row cleanup

Removed the on-screen `CLS` key from the bottom keyboard row.  The bottom row
now ends as `ALT MNU CTRL`; `MNU` is a wider context-menu key, and `SPC` uses a
6.5-unit base width plus the row remainder so the visible gaps stay consistent
with the upper rows.  Closing the keyboard remains available through `Select`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `457840` bytes
- `pico_286` SHA256:
  `38D53E9AD44F517882AF3078E1C8A8320AA42FEF45C0D631FB2D2D8367815F80`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard header hints

Restored compact physical-button hints in the on-screen keyboard header.  The
header now keeps the `ABC`/`SYM` mode label and also shows:
`A/START=TYPE B=BACK Y=ENTER X=ESC L=SHIFT R=CTRL SEL=CLOSE`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `457856` bytes
- `pico_286` SHA256:
  `F25ABAD146132C1EF5F29A61F162AA55E4B7CB9A8CB1EB4357315332DD04DA02`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 cursor-block navigation

Fixed vertical navigation in the optional right-side cursor/navigation block.
The selector now searches the next key in the same physical column and skips
empty rows instead of snapping to the nearest key on the immediate row.  This
makes Left Arrow + Up select `DEL`, and `DEL` + Down select Left Arrow again.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `457840` bytes
- `pico_286` SHA256:
  `2D30081FA9979BE97F75FA41101BEDD9AD6696E33F026DBF3E7D68E5627A9BDC`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard bottom row spacing

Adjusted the bottom keyboard row so the row-width remainder is applied to the
spacebar instead of the right `CTRL` key.  This keeps the visible gaps around
`CTRL`, `WIN`, `ALT`, `SPC`, `MENU`, and `CLS` consistent with the upper rows
while preserving the aligned right edge.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `457840` bytes
- `pico_286` SHA256:
  `E1AE608C8AA8D86A6F2E6EF0EB49DD6C7B3AB9CC4226BC15107297D91A1ACB38`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard right edge alignment

Adjusted the shared on-screen keyboard geometry so the right edge is visually
even across `F12`, Backspace, `\`, Enter, right `SHIFT`, and right `CTRL`.
The F1-F4 group is nudged one pixel to the right while the gap before F5 is
reduced by the same amount, keeping the later function-key groups in place.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `457840` bytes
- `pico_286` SHA256:
  `8C168A641D8528DCE7915537B7599179322F2CC33460C84F89BB8586C21060DE`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 key preset combinations

Added combo bindings to the full-screen key preset editor.  A preset entry can
now be a single key label such as `ENTER` or a modifier combo such as
`CTRL+S`, `SHIFT+A`, or `CTRL+ALT+DEL`.  Existing single-key configs remain
valid.  In key-picker mode, physical `L` toggles Shift, `R` toggles Ctrl, and
`L2` toggles Alt before A/Y accepts the highlighted key.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `457840` bytes
- `pico_286` SHA256:
  `CCEF18294841D693E6FD7C4588C2F65EE416BB283251E42EE970CFC3422426BF`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 on-screen keyboard left alignment

Updated the shared on-screen keyboard layout to better match a physical PC
keyboard:

- Main rows are now left-aligned, so `ESC`, `TAB`, `CAPS`, left `SHIFT`, and
  left `CTRL` share the same left edge.
- `SHIFT` is shown with its full label instead of `SHF`.
- Added `WIN` between left `CTRL` and left `ALT`.
- Added `MENU` between right `ALT` and `CLS`.
- Stretched `SPC` across the remaining bottom-row space.
- Nudged the function-key grouping so the `F10`/`F11` split aligns with the
  `=`/Backspace split.
- Added Pico-286 scancode emission for `WIN` (`E0 5B`) and context menu
  (`E0 5D`).  These keys are also available in the key-preset picker.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `454012` bytes
- `pico_286` SHA256:
  `29EEEADB7F8722ED6D8093107154CF71C66A9875EEC87D14B5D78F5024992D0F`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-06-01 VBE 640x480 modes and BIOS services

Expanded the minimal VBE implementation:

- Added banked VBE modes `101h` (640x480x8 packed pixel) and `111h`
  (640x480x16 RGB565), matching the console's native 640x480 panel.
- Kept `103h` (800x600x8) and `114h` (800x600x16) as downsampled modes.
- Mode info blocks now report the actual width, height, pitch, bank count,
  image pages, memory model, RGB565 masks, and 64 KiB bank granularity.
- `4F00h` reports the full mode list and the 8-bit DAC capability flag.
- Added `4F06h` logical scanline length, `4F08h` DAC width, and `4F09h`
  palette data services.
- The SVGA renderer now uses the active mode width, height, and pitch, so
  640x480 modes render 1:1 without downsampling.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `454156` bytes
- `pico_286` SHA256:
  `A6AAF2096D7229E4DD752FBFC62D8278C3FBEA568733A51B0DD2CD3A83CB4E7B`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-05-31 On-screen keyboard L/R modifiers

Changed the shared on-screen keyboard physical trigger behavior:

- While the normal DOS on-screen keyboard is visible, holding physical `L`
  now sends and holds PC `Shift`.
- Holding physical `R` now sends and holds PC `Ctrl`.
- The physical modifier state is included in the cached keyboard overlay
  signature, so the key labels and modifier highlighting update immediately
  when `L`/`R` are pressed or released.
- OSK key events now pass through the MiniFB key-state layer instead of calling
  `HandleInput()` directly, allowing global key release paths to release these
  held modifiers safely when the keyboard or a menu is closed.
- In the key-preset picker, pressing physical `L` selects `SHIFT`; pressing
  physical `R` selects `CTRL`.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `453160` bytes
- `pico_286` SHA256:
  `7294ABCE3B440F27D2ADF13AE0049135966221D4B9A01F6DDB917FB360F78E5B`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-05-31 On-screen keyboard row alignment

Updated the shared on-screen keyboard layout to use explicit key widths of
`1`, `1.5`, `2`, and `2.5` units:

- The function-key row now has a full gap between `ESC` and `F1`, plus smaller
  group gaps between `F4`/`F5` and `F8`/`F9`.
- Main keyboard rows are drawn right-aligned inside the keyboard block, so
  `F12`, `BS`, `\`, `ENT`, right `SHF`, and right `CTRL` land on the same
  right edge.
- The close key was moved before the right `CTRL` key on the bottom row so
  `CTRL` stays the rightmost key.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `453160` bytes
- `pico_286` SHA256:
  `05E30F223D37442D156F8172F0C016486DA9B269DEC1664B3EFAE47FC31AC584`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-05-31 Arial FreeType on-screen keyboard labels

Updated the shared `r36sx_screen_keyboard` renderer so virtual key labels use
FreeType and the firmware Arial font when available:

- FreeType is loaded lazily through `dlopen()` from the firmware paths under
  `/mnt/sdcard/cubegm`.
- The preferred font is `/mnt/sdcard/cubegm/Arial_en.ttf`, with `Arial_kr.ttf`,
  `font.ttf`, and `Tahoma.ttf` as fallbacks.
- Glyph bitmaps are cached by codepoint and pixel size; the old 5x7 bitmap font
  remains the fallback when FreeType or Arial cannot be opened.
- Internal cursor labels `0x11..0x14` are rendered as Unicode arrows
  `U+2190..U+2193` through the TrueType path.
- The WSL/GCC and legacy Windows/Zig build scripts now include
  `usr/include/freetype2` so `ft2build.h` is available at compile time.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `449560` bytes
- `pico_286` SHA256:
  `2CDA4DE1D09ED6A0E505DEB541C9A05E379804F4512FD96593029203F7D1CDEA`
- `readelf -d` still shows no `NEEDED` dependency on `libfreetype`; the font
  path is optional at runtime through `dlopen()`.
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-05-31 CPU interpreter source split

Split the R36SX CPU interpreter helpers out of the large `r36sx_cpu.c`
translation unit into logical include files:

- `r36sx_cpu_8086.inl` keeps 8086/80186-compatible arithmetic, flags, divide,
  and 16-bit group-op helpers used by the base interpreter.
- `r36sx_cpu_80286.inl` keeps protected-mode descriptor, selector, CR0/LMSW,
  and segment-cache helpers.
- `r36sx_cpu_80286_interrupts.inl` keeps protected-mode interrupt delivery and
  the current VCPI-facing stub.
- `r36sx_cpu_80386.inl` keeps 32-bit operand-size helpers, bit-test helpers,
  32-bit group ops, and the extended `0F` opcode dispatcher.

The main `r36sx_cpu.c` still includes these files into one translation unit so
GCC can inline the hot interpreter paths exactly as before.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
```

Result:

- `pico_286` size: `445420` bytes
- `pico_286` SHA256:
  `09564384CDA4E216723AECB087D0891B23BEA63F2117C1DE6CF03BE28BB0FD7B`
- Defender scan: found no threats in the main binary, patch copy, and
  `disk_image` copy
- DSP side builds remain paused and were not rebuilt.

## 2026-05-31 INT 13h EDD/LBA hard-disk support

Implemented basic Enhanced Disk Drive services in the R36SX native disk backend:

- `INT 13h AH=41h` reports packet-access and enhanced-parameter support for
  mounted hard disks.
- `INT 13h AH=42h` reads sectors by LBA from a Disk Address Packet at `DS:SI`.
- `INT 13h AH=43h` writes sectors by LBA from a Disk Address Packet at `DS:SI`.
- `INT 13h AH=48h` fills the extended drive parameter buffer with geometry,
  total sector count, and 512-byte sector size.

The legacy CHS path is still used for `AH=02h`, `AH=03h`, and `AH=08h`.  LBA
transfers go directly from the packet LBA to the raw image file offset and use
the existing bulk host-image I/O path when the guest buffer is ordinary RAM.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out homebrew\pico_286\pico_286
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Scan commands:

```powershell
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- `pico_286` size: `445420` bytes
- `pico_286` SHA256:
  `09564384CDA4E216723AECB087D0891B23BEA63F2117C1DE6CF03BE28BB0FD7B`
- Defender scan: found no threats

## 2026-05-31 shift-aware on-screen key labels

Updated the shared on-screen keyboard rendering so the visible key labels match
the latched Shift state:

- normal letter keys draw lowercase labels by default and uppercase labels
  when the on-screen Shift key is active;
- the number row changes from `1234567890` to `!@#$%^&*()` when Shift is
  active;
- shifted punctuation labels such as `_`, `+`, `{`, `}`, `|`, `:`, `"`, `<`,
  `>`, and `?` are shown when Shift changes the key that will be emitted;
- the tiny pixel font now has real lowercase glyphs instead of silently drawing
  all lowercase text as uppercase.

The input path is unchanged: the keyboard still emits the same PC scancodes and
uses the existing latched Shift modifier around the selected key.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
```

Result:

- `pico_286` size: `445420` bytes
- `pico_286` SHA256:
  `09564384CDA4E216723AECB087D0891B23BEA63F2117C1DE6CF03BE28BB0FD7B`

Verification: rebuilt only the normal WSL/GCC binary, copied it to
`disk_image` and the Pico-286 patch, and scanned all three `pico_286` copies
with `tools/scan-download.ps1`; Defender found no threats.  DSP side builds
remain paused and were not rebuilt.

## 2026-05-31 PC-style on-screen keyboard layout

Reworked the shared on-screen keyboard module toward a compact PC keyboard
layout:

- the first row now contains `Esc` and `F1` through `F12`;
- the normal keyboard uses wider modifier/space/enter/backspace keys;
- the right-side block is enabled for the DOS keyboard and contains
  `Print Screen`, `Scroll Lock`, `Pause`, `Insert`, `Home`, `Page Up`,
  `Delete`, `End`, `Page Down`, and cursor arrows;
- the panel keeps taller keys and larger labels, then scrolls the key rows
  vertically inside the fixed bottom keyboard area with a small scrollbar.

Added keycode/scancode support for Caps Lock, Insert, Home, Page Up, End,
Page Down, Scroll Lock, Pause, and Print Screen.  Print Screen and Pause send
their multi-byte PC set-1 sequences through the existing emulated keyboard
queue.  The key preset picker can now name and assign these new keys as well.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
```

Result:

- `pico_286` size: `440636` bytes
- `pico_286` SHA256:
  `A4B2683B4587D64A15882F90D9FEB838B5EB46A120E93AE914902B3099122F02`

Verification: rebuilt only the normal WSL/GCC binary, copied it to
`disk_image` and the Pico-286 patch, and scanned all three `pico_286` copies
with `tools/scan-download.ps1`; Defender found no threats.  DSP side builds
remain paused and were not rebuilt.

## 2026-05-31 protected-mode selector instructions

Added the missing 286/386 selector-validation instructions used by protected
mode software and DPMI clients:

- `ARPL Ew,Gw` (`63 /r`) adjusts the destination selector RPL in protected
  mode and updates ZF; it is rejected as invalid opcode in real mode and in
  the configured 8086 CPU model.
- `LAR Gv,Ew` (`0F 02 /r`) validates selector visibility/type and loads the
  descriptor access-rights mask when allowed; on failure it clears ZF and
  leaves the destination register unchanged.
- `LSL Gv,Ew` (`0F 03 /r`) validates selector visibility/type and loads the
  decoded segment limit when allowed; on failure it clears ZF and leaves the
  destination register unchanged.

`VERR`/`VERW` now use the same CPL/RPL/DPL visibility check so descriptor
probing is consistent across the selector-validation family.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
```

Result:

- `pico_286` size: `436284` bytes
- `pico_286` SHA256:
  `FEF529EA1CBD1DEFD09332FB1E02B53FFE3E61040EF1E03B1DC195E5B61E6109`

Verification: rebuilt only the normal WSL/GCC binary, copied it to
`disk_image` and the Pico-286 patch, and scanned all three `pico_286` copies
with `tools/scan-download.ps1`; Defender found no threats.  DSP side builds
remain paused and were not rebuilt.

## 2026-05-31 protected-mode paging and exception groundwork

Added the next protected-mode CPU layer against the Intel 80386 protected-mode
model:

- protected exceptions can now push Intel-style error codes through the
  protected IDT path;
- segment loads validate basic CPL/DPL/RPL privilege rules for CS, SS, and data
  segment registers;
- CR0 rejects `PG=1` while `PE=0` with a general-protection exception;
- CPU linear memory accesses now pass through a basic 80386 two-level paging
  translator when `CR0.PG` is set, using CR3, PDE/PTE present checks, CR2, and
  accessed/dirty bits;
- common `readrm*`/`writerm*` memory operands now perform segment type and limit
  checks before touching memory.

This is still not a complete protected-mode kernel model: call gates, task
gates, hardware task switching, ring-changing IRET, v86, and a DPMI host remain
future work.

Rebuild command:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
```

Result:

- `pico_286` size: `436136` bytes
- `pico_286` SHA256:
  `142F9C8EF68F17AA16917C37330EB24D09E5A4D017A079DBF911A0C4623649FE`

Verification: rebuilt only the normal WSL/GCC binary, copied it to
`disk_image` and the Pico-286 patch, and scanned all three `pico_286` copies
with `tools/scan-download.ps1`; Defender found no threats.  DSP side builds
remain paused and were not rebuilt.

## 2026-05-31 DSP side build paused

The experimental MIPS DSP Rev2 side build is paused.  From this point, normal
Pico-286 rebuilds should update only `pico_286`; do not rebuild, copy, refresh,
or scan `pico_286.dsp` together with the regular executable unless DSP testing
is explicitly requested.

No binaries were rebuilt for this policy update.

## 2026-05-31 HMA request/release support

Implemented real High Memory Area state in the XMS handler.  `REQUEST_HMA`
now checks whether configured XMS memory is large enough to expose HMA,
rejects a second request with the XMS "HMA in use" error, marks HMA allocated,
and enables A20 so `FFFF:0010..FFFF:FFFF` reaches the physical area above
1 MB.  `RELEASE_HMA` now rejects release without a prior allocation and frees
the reservation.  While HMA is allocated, XMS free-memory queries reserve
64 KB for it.

The physical HMA bytes are the first part of the XMS-backed extended memory
range introduced earlier; this change makes the XMS API ownership semantics
match that mapping.

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Result:

- `pico_286` size: `440048` bytes
- `pico_286` SHA256:
  `E5AE18EA8706D342362819F3860008E433659F7B54B2D5C4513C72226ACFFDA4`
- `pico_286.dsp` size: `432928` bytes
- `pico_286.dsp` SHA256:
  `24D28BDE0836A412C82DFC24A56BB12136F66F6D6A9856F513C367CA404B2CF0`

Verification: rebuilt both WSL/GCC binaries and scanned the homebrew,
`disk_image`, and patch copies with `tools/scan-download.ps1`; Defender found
no threats.

## 2026-05-31 16 MB memory limit

Raised the R36SX Pico-286 memory ceiling to 16 MB of usable emulated RAM.  The
compiled XMS backing buffer is now 15568 KB, so `total_memory_kb=16384` can be
split into 640 KB conventional RAM, 176 KB upper/UMB RAM, and 15568 KB
XMS/extended RAM.  The default config still uses `total_memory_kb=4912` until
the user explicitly increases it.

Updated `pico_286.conf` comments and config save output to allow:

- `total_memory_kb`: `64..16384`
- `xms_kb`: `0..15568`
- `extended_kb`: `0..15568`

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Result:

- `pico_286` size: `440048` bytes
- `pico_286` SHA256:
  `89F6B4BC77469D3943BE714399612E351E59AC5A74414100B9FFBC07ABEEE375`
- `pico_286.dsp` size: `432704` bytes
- `pico_286.dsp` SHA256:
  `3CD0DC8CD56EBC46919A898EE62D72D6B111F8D315C406D45CE83D068D9EC158`

Verification: rebuilt both WSL/GCC binaries and scanned the homebrew,
`disk_image`, and patch copies with `tools/scan-download.ps1`; Defender found
no threats.

## 2026-05-31 total memory auto layout and flat extended RAM

Added `total_memory_kb` to `pico_286.conf`.  When only the total is set, the
runtime maps conventional and upper/UMB memory inside the first 1 MB PC address
space, then maps XMS/extended memory above the 1 MB boundary.  Explicit
`conventional_kb`, `upper_kb`,
`xms_kb`, or `extended_kb` lines still override the automatic split.

The R36SX memory backend now maps linear physical addresses from `0x100000`
through the configured XMS size to the same XMS backing array.  That means
flat 386 protected-mode descriptors can read and write configured RAM above
1 MB instead of receiving `0xFF`/no-op accesses.  `extended_kb` defaults to
the effective `xms_kb` value unless explicitly configured, keeping INT 15h
and the XMS handler consistent for the default setup.

## 2026-06-02 physical total memory accounting

Fixed `total_memory_kb` auto-layout so the first megabyte is treated as the PC
physical address space rather than only the sum of conventional RAM and UMB RAM.
With `total_memory_kb=8192`, automatic XMS/extended memory is now `8192 - 1024`
= 7168 KB instead of `8192 - 640 - 176` = 7376 KB.  This prevents FreeDOS
`MEM` from reporting the extra 208 KB that came from ignoring the reserved
`A0000h..FFFFFh` area.

## 2026-06-02 MAPDRIVE.COM NASM build

`test386.bin` is built with the local NASM 3.01 toolchain.  `tools/mapdrive.asm`
was originally documented for FASM, but only the `NET|PHY` constant expression
was not NASM-compatible.  Replaced that expression with the already-computed
`0C000h` value so the same NASM executable can build it:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -f bin .\homebrew\pico_286\pico-286\tools\mapdrive.asm -o .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\mapdrive.com
```

The generated `mapdrive.com` is 265 bytes and was copied to the Pico-286 patch
folder and local `disk_image` copy.  Microsoft Defender scan found no threats.

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Result:

- `pico_286` size: `440036` bytes
- `pico_286` SHA256:
  `849F3E5EF5AD38CFCF918F16A34B7D8CAC8DAE1B72D5462B54E4E97B73952EFC`
- `pico_286.dsp` size: `432656` bytes
- `pico_286.dsp` SHA256:
  `EF33EFCD2607D445FA3378355714CE51513DD0669D5EE9B4940D66F7623B7408`

Verification:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Defender reported no threats for all six scanned files.

## 2026-05-31 Shadow Palette RGB565 updates

Added explicit Shadow Palette comments and moved dynamic palette conversion out
of the per-frame renderer path.  The emulated VGA/TGA RGB888 palette arrays
remain the authoritative hardware state for DAC reads.  The R36SX renderer now
keeps RGB565 shadow arrays in sync when the original palette is reset or
updated, so normal frame rendering uses preconverted colors.

The DSP build also routes batch `RGB888 -> RGB565` conversion through the
existing MIPS DSP helper for two-color palette updates where that path is used.

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Result:

- `pico_286` size: `422640` bytes
- `pico_286` SHA256:
  `9C718E6C34219EB52FA7D938E28CB6335F7557CBE67F075F015689F9C8C334F5`
- `pico_286.dsp` size: `414880` bytes
- `pico_286.dsp` SHA256:
  `ABB8068DCF5FCC2BB830E8B73E0C418530E089A5AAA4F99E9AF702524F2D8F1A`

Verification:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Microsoft Defender reported no threats for all rebuilt binaries and patch
copies.  WSL `objdump` confirmed that `pico_286.dsp` still contains MIPS DSP
instructions including `addu.qb`, `addu.ph`, `shrl.ph`, and `shll.ph`.

## 2026-05-31 DSP RGB565 screenshot conversion helpers

Extended `r36sx_mips_dsp.h` with batch `RGB565 -> RGB24/BGR24` helpers used by
the screenshot writers.  The normal build keeps the scalar fallback.  The DSP
build aligns the RGB565 source row and converts two pixels per iteration with
MIPS DSP halfword shifts (`shrl.ph` / `shll.ph`).  The assembly probe now also
emits a byte-lane `addu.qb` instruction so the DSP binary clearly shows both
packed byte and packed halfword DSP coverage in `objdump`.

This path was deliberately limited to screenshot export because the active
frame renderer already runs in RGB565.  A later Shadow Palette update moved
dynamic palette conversion out of the frame renderer and added a DSP-assisted
batch `RGB888 -> RGB565` helper for palette initialization/update paths.

Rebuild commands:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\homebrew\pico_286\pico_286
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -EnableMipsDsp -Strip -Out .\homebrew\pico_286\pico_286.dsp
```

Result:

- `pico_286` size: `418436` bytes
- `pico_286` SHA256:
  `637193DE3D0CCD038AE1B2C9E5C5EF95E0CCF0DFAB1F0594B9D4BA816F43921C`
- `pico_286.dsp` size: `414436` bytes
- `pico_286.dsp` SHA256:
  `5BEA04BE036B91D9C30F16C3B8D255EFF2E6924984A682A40D81B0B6B1C77B97`

Verification:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
```

Microsoft Defender reported no threats for both files.  WSL `objdump`
confirmed that `pico_286.dsp` contains `addu.qb`, `shrl.ph`, and `shll.ph`,
while the normal binary contains none of those DSP instructions.  The
`disk_image` and patch copies are byte-identical by SHA256.

## 2026-05-31 test386 VGA breadcrumbs

Added direct VGA text-memory breadcrumbs to the R36SX `test386.asm` BIOS
payload.  The ROM now writes short markers to `B800:0000` while running the
early `POST 01` branch/loop diagnostics:

- `JCC8`
- `JCC16`
- `LOOP`
- `LOOPZ`
- `LOOPNZ`

The active breadcrumbs use only `MOV` stores into VGA text memory, so they do
not call BIOS services or DOS.  Finer-grained Jcc breadcrumbs are left compiled
out because inserting bytes inside the upstream Jcc macro changes the rel8
branch distances being tested.  If the test ROM stops at `POST 080:01`, the
top-left VGA marker narrows the failure to the last displayed subtest.

Rebuild command:

```powershell
.\homebrew\pico_286\tests\rebuild_cpu_tests_disk.ps1
```

Result:

- `test386.bin` size: `65536` bytes
- `test386.bin` SHA256:
  `CD75263B4D856EF0AC03FC2B9718A0D2C51290DD98B080E8AC48B29F989E7F66`
- `images/cpu_tests.img` size: `1474560` bytes
- `images/cpu_tests.img` SHA256:
  `1B3B5B663E7B7D03BCC24E002052A52B22573A5EB1D09F3EF229B0309106F81E`

Verification:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\test386.bin
.\tools\scan-download.ps1 .\homebrew\pico_286\images\cpu_tests.img
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 unified MIPS DSP helper build

Renamed the experimental MIPS DSP build switch to a project-wide define and
added a tiny assembly probe object:

- PowerShell wrapper: `-EnableMipsDsp`
- Shell script: `--enable-mips-dsp`
- compiler flags/defines: `-mdspr2`, `R36SX_MIPS_DSP=1`
- probe object: `r36sx_mips_dsp_probe.S`

`r36sx_mips_dsp.h` now owns the `R36SX_MIPS_DSP` / `R36SX_MIPS_DSP_ENABLED`
logic and provides portable fallbacks for every helper.  The first accelerated
paths cover hot 16-bit buffer operations:

- RGB565 framebuffer row copies and fills in `r36sx_minifb.c`
- audio mix/playback buffer copies in `r36sx_linux_audio.c`
- audio queue copies in `r36sx_port/r36sx_linux-main.cpp`

The DSP path aligns pointers, operates on two 16-bit values per 32-bit word,
and uses packed-halfword `addu.ph` as the first hardware compatibility probe.
The normal build compiles the same helpers to the portable C path and contains
no `addu.ph` instruction.

Primary non-DSP rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\homebrew\pico_286\pico_286
```

Experimental DSP rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -EnableMipsDsp -Strip -Out .\homebrew\pico_286\pico_286.dsp
```

Result:

- `pico_286` size: `418436` bytes
- `pico_286` SHA256:
  `F5F3CDB962223B5997834BD45A29A3320B9F65F8A38E1BF6E1ADA5A46EC048E5`
- `pico_286.dsp` size: `412276` bytes
- `pico_286.dsp` SHA256:
  `AD8FDA75D9278FEC176BE692F5E0DD25D77D31F77165886B02B3C4DAC5715257`

Verification:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
```

Microsoft Defender reported no threats for both files.  WSL `objdump`
confirmed that the DSP binary contains `addu.ph` instructions and that the
normal binary contains none.  The `disk_image` and patch copies are
byte-identical by SHA256.

Reference notes:

- GCC documents `-mdsp` / `-mdspr2` for MIPS DSP ASE; `-mdspr2` implies
  `-mdsp` and defines `__mips_dsp` / `__mips_dspr2`.
- The MIPS 74Kc datasheet describes DSP ASE Rev2 support, but the runtime
  still needs testing on this exact console SoC.

## 2026-05-31 BIOS VGA mode reset and GCC primary build

Moved the active Pico-286 rebuild path to WSL/GCC.  The deployed
`homebrew/pico_286/pico_286` binary is now produced by the Linux
`mips-mti-linux-gnu-gcc` toolchain with `-march=mips32r2 -mtune=74kc -O3` and
stripped by `mips-mti-linux-gnu-strip`.

The BIOS `INT 10h AH=00h` set-video-mode handler now calls
`vga_set_standard_mode()`.  That routine loads standard VGA register tables for
text mode `03h` and graphics modes `0Dh`, `0Eh`, `0Fh/10h`, `11h`, `12h`, and
`13h`: Misc Output, Sequencer, CRTC, Graphics Controller, Attribute Controller,
DAC state, default VGA palette, start address, and derived cache flags are
reset together.  This mirrors the way VGA BIOS mode setting reprograms the
controller instead of leaving tweaked registers from the previous program.

This specifically targets the Supaplex/SPFIX -> SuperScape/3DBENCH sequence:
Supaplex can leave nonstandard VGA/CRTC state behind, and a later mode set must
restore a complete standard mode before rendering the next program.

Build command from repository root:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\homebrew\pico_286\pico_286
```

Result:

- `pico_286` size: `418356` bytes
- `pico_286` SHA256:
  `627130BAAC6ABF8FA39015A5C328340BDF1B20620D7A4761B7D7080440638784`

ELF check:

```text
ELF32, little-endian MIPS, executable, o32, mips32r2, hard-float, stripped
interpreter: /lib/ld.so.1
needed: libpthread.so.0, libdl.so.2, libm.so.6, libz.so.1,
        libstdc++.so.6, libgcc_s.so.1, libc.so.6
```

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 WSL GCC O3 build trial

Added an explicit optimization-level switch to the WSL/GCC build scripts:

- `build_pico_286_wsl.ps1 -OptLevel O3`
- `build_pico_286_wsl.sh --opt-level O3`

The default remains `O2`; this keeps the normal WSL build stable while allowing
performance experiments with `O3`, `Os`, or other GCC levels.

Build command from repository root:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1 -OptLevel O3 -Strip -Out .\homebrew\pico_286\pico_286.gcc.o3
```

Result:

- `pico_286.gcc.o3` size: `416032` bytes
- `pico_286.gcc.o3` SHA256:
  `9B9FD752574DB3C81BDBA304A31F6CC0AC1FBCAB495192B42D0CB3303B31BA08`

ELF check:

```text
ELF32, little-endian MIPS, executable, o32, mips32r2, hard-float, stripped
interpreter: /lib/ld.so.1
needed: libpthread.so.0, libdl.so.2, libm.so.6, libz.so.1,
        libstdc++.so.6, libgcc_s.so.1, libc.so.6
```

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.gcc.o3
```

Microsoft Defender reported no threats.  This binary was left as a separate
experimental artifact and was not copied over the normal deployed `pico_286`
binary.  GCC emitted existing warnings in the emulator sources, including
sequence-point warnings in renderer pixel writes; those should be fixed before
treating `O3` as the default build.

## 2026-05-31 lower-left POST-code overlay

Moved the optional POST-code overlay from the upper-right corner to the lower
left corner and enlarged it by drawing the `font8x8` text at 2x scale.  The
save/restore rectangle used by direct-present frames now covers the larger
lower-left box, so overlay cleanup remains aligned when the DOS frame is not
rerendered.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1433476` bytes
- `pico_286` SHA256:
  `22058A510063091ECAED3F83014C97609061E0C2E7A0D8ED3ED728D6761CB396`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 WSL GCC build path

Added an alternate Pico-286 build path for WSL using the Linux
`mips-mti-linux-gnu-gcc` / `g++` toolchain already present in the SF3000 SDK.

- New script: `homebrew/pico_286/build_pico_286_wsl.sh`.
- New Windows wrapper: `homebrew/pico_286/build_pico_286_wsl.ps1`.
- The WSL/GCC build uses `-march=mips32r2 -mtune=74kc`.
- The default output is `homebrew/pico_286/pico_286.gcc`, so this experimental
  build does not overwrite the normal deployed `pico_286` binary.
- The normal Windows/Zig build remains `-march=mips32r2` only.  Zig/LLVM 0.16
  rejects `-mtune=74kc` with `unknown CPU: '74kc'`, while the Codescape GCC
  toolchain accepts it.

Build command from repository root:

```powershell
.\homebrew\pico_286\build_pico_286_wsl.ps1
```

Equivalent direct WSL command:

```powershell
wsl bash -lc "cd /mnt/c/Work/r36sx_disasm && bash homebrew/pico_286/build_pico_286_wsl.sh"
```

Result:

- `pico_286.gcc` size: `377660` bytes
- `pico_286.gcc` SHA256:
  `006265EEB65F26A76CCD250B66BFB990B908AEAA5F5EA8CB691124CFFDA04078`

ELF check:

```text
ELF32, little-endian MIPS, executable, o32, mips32r2, hard-float
interpreter: /lib/ld.so.1
needed: libpthread.so.0, libdl.so.2, libm.so.6, libz.so.1,
        libstdc++.so.6, libgcc_s.so.1, libc.so.6
```

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.gcc
```

Microsoft Defender reported no threats.

## 2026-05-31 vendored inih config parser

Replaced Pico-286's hand-written config readers with the vendored `inih`
release `r62` source in `homebrew/common/inih`.

- `pico_286.conf` is parsed through `ini_parse_file()` in
  `r36sx_disk_config.c`.
- `keypresets.conf` is parsed through `ini_parse_file()` in
  `r36sx_key_presets.c`.
- The existing config file format and save paths remain unchanged.
- The build compiles `homebrew/common/inih/ini.c` with
  `INI_HANDLER_LINENO=1`, `INI_MAX_LINE=512`, and `INI_ALLOW_MULTILINE=0`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.  The rebuild still emits existing upstream warnings
from inherited emulator/audio sources.

Result:

- `pico_286` size: `1431956` bytes
- `pico_286` SHA256:
  `C5C3DA77147592CD380F04B61D227FF8EBA1DE2E572790CE58A35BBD8FA16290`

Scan commands:

```powershell
.\tools\scan-download.ps1 .tmp\inih-r62\ini.c
.\tools\scan-download.ps1 .tmp\inih-r62\ini.h
.\tools\scan-download.ps1 .tmp\inih-r62\LICENSE.txt
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 disabled audio de-click ramp

Removed the experimental 32-frame audio de-click ramp from `r36sx_linux_audio.c`.
The audio path still uses elapsed-time packet sizing, the four-buffer producer
queue, and the private playback buffer before `sound_driver_playframe()`.  This
build is intended to compare device behavior with raw packet boundaries while
keeping the timing/buffering fixes.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1424544` bytes
- `pico_286` SHA256:
  `E87616ABAEEDF0473E92CFAE425BE5818411594787892D39D3E959AE2A69EFE9`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 VBE 800x600 SVGA modes

Added minimal banked VBE/SVGA support for 800x600 output.

- `INT 10h AX=4F00h` now reports a VBE 2.0 info block with modes `103h` and
  `114h`.
- `INT 10h AX=4F01h` returns mode info for `103h` (800x600x8 packed pixel)
  and `114h` (800x600x16 RGB565 direct color).
- `INT 10h AX=4F02h` can set those two modes.  Linear framebuffer requests
  (`BX bit 14`) are rejected because this port currently implements the banked
  VGA window path only.
- `INT 10h AX=4F05h` switches/queries the 64 KB bank mapped at `A000:0000`.
- Added a 960 KB SVGA framebuffer and downsampled 800x600 rendering into the
  native 640x480 RGB565 output.  Mode `103h` uses the VGA DAC palette; mode
  `114h` reads RGB565 pixels directly.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.  A clean rebuild still emits existing upstream
warnings from FPU/audio helper sources; the final incremental rebuild after the
SVGA changes only reported the known objcopy failure.

Result:

- `pico_286` size: `1425620` bytes
- `pico_286` SHA256:
  `B34BDB7284498B790937B1D8C6526CE743F04833E2392AE422BE9C40239BE50B`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 elapsed-time audio packets

Changed Pico-286 audio packet sizing to follow real elapsed time.

- The audio source buffers now keep a per-packet frame count instead of using
  one fixed global block length.
- The producer queue was expanded to four source buffers.  Each buffer can hold
  up to 100 ms of source audio, enough for a 10 Hz packet cadence at 44.1 kHz.
- `target_fps` now sets the nominal audio packet cadence.  If the host loop is
  delayed, the packet sent to `driver.so` contains the number of samples that
  match the elapsed time since the previous audio packet, capped by the 100 ms
  buffer capacity.
- `linux_audio_init()` now receives the full buffer capacity so the resampling
  and shutter-mix path can handle the largest packet.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1411108` bytes
- `pico_286` SHA256:
  `F4C963069C0EEAEB204703DD24117CE29D172B331E3E8CE38C9AFF9AF9A7C8AC`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 audio frame de-clicking

Reduced audible clicks at Pico-286 audio block boundaries.

- The audio producer now uses two source buffers and the sound thread copies a
  completed block into a private playback buffer before calling `driver.so`.
  This prevents the tick thread from overwriting a block while it is being sent
  to `sound_driver_playframe()`.
- Audio block size is now derived from `target_fps`.  At the default 60 Hz and
  44.1 kHz output this produces about 735 stereo frames per block instead of
  the previous 100 ms chunk.
- `r36sx_linux_audio.c` applies a short 32-frame linear de-click ramp between
  consecutive blocks before passing audio to `driver.so`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1408448` bytes
- `pico_286` SHA256:
  `F73F874CF6868D3AD9F2B55A407B1B19CC1DC2EA5713824EC762F32EE89AB611`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 drive-type image extensions

Separated disk image selection by emulated drive type.

- Floppy drive rows accept `.img`, `.ima`, `.flp`, `.fdd`, `.vfd`, and `.dsk`.
- Hard-disk rows accept `.hdd`, `.hd`, `.hdi`, and `.raw`.
- `.img` remains floppy-only so the FreeDOS floppy images keep their original
  names.
- Bundled hard-disk images are now named `hdd.hdd` and `hdd2.hdd`.
- `.hdd` and other disk-image extensions were added to `.gitignore` so large
  raw images are not staged accidentally.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1406268` bytes
- `pico_286` SHA256:
  `3ACBCB6CF26D6FE424FB55EE6EF2CEC5AB8091C774C3069DD7C1460D41FD68E5`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 configurable image directory

Moved the Pico-286 disk image directory into `pico_286.conf`.

- Added `[disk_images] image_dir=images`.
- Drive bindings now store only file names such as `FreeDOS1.img`,
  `sopwith.img`, `hdd.img`, and `hdd2.img`.
- The disk menu scans only the configured `image_dir`; it no longer lists
  root-level legacy `.img` files.
- Short drive values are resolved through `image_dir`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.  The build also printed the existing upstream
audio/pragma warnings in `r36sx_ports.c` and included `.inl` sources.

Result:

- `pico_286` size: `1398776` bytes
- `pico_286` SHA256:
  `E5BE7E33C4858A223C1A89E3CCDD63376E94A6C069C462EAB5390DF25407F20C`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 delayed direct-overlay restore

Optimized the small-overlay present path to avoid full-frame copies.

- App statistics, POST-code overlay, disk LED, and overlay keyboard now draw
  directly into `SCREEN`.
- Before drawing, MiniFB saves only the covered rectangles: small fixed
  rectangles for stats/POST/LED and a `640x96` underlay buffer for the overlay
  keyboard panel.
- The saved pixels are restored at the start of the next `mfb_update()` after
  the next x86 execution slice.  If the DOS renderer already produced a dirty
  frame, the pending restore is discarded because `SCREEN` has already been
  regenerated.
- Plain DOS frames still go directly from `SCREEN` to `driver.so`; full-screen
  menus still draw directly into the output frame without DOS-frame
  composition underneath them.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1397156` bytes
- `pico_286` SHA256:
  `D50AC2DCE79CD8B2BC4058B8A18DBE7155797CB047C2AF93F154CC12D3640FE2`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 POST-code overlay and standard test ROM port

Added an optional on-screen POST-code overlay.

- `Fn` + D-pad `Right` now toggles a compact `POST port:code` display.
- Pico-286 captures standard BIOS POST writes to port `80h`.
- Pico-286 also keeps legacy support for the older R36SX test386 POST port
  `190h`.
- The embedded Turbo XT BIOS image was scanned for obvious `OUT 80h` patterns;
  none were found, so the normal BIOS may not emit POST values.
- The R36SX `test386.asm` build now uses `POST_PORT equ 0x80`; `OUT_PORT`
  remains `0x191`.
- `cpu_tests.img` was rebuilt so its `TEST386.BIN` payload matches the new
  ROM.

Rebuild commands:

```powershell
.\homebrew\pico_286\tests\rebuild_cpu_tests_disk.ps1
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped Pico-286 binary was kept.  The build also printed the existing
upstream audio/pragma warnings in `r36sx_ports.c` and included `.inl` sources.

Results:

- `pico_286` size: `1389532` bytes
- `pico_286` SHA256:
  `637792DF7404B28B93576CB4D84764FCD83719492DFDDFD096973700526C4029`
- `test386.bin` size: `65536` bytes
- `test386.bin` SHA256:
  `9BD72BB8ACC9FD8BDCB81E7DD9E5E756D16A5608B66CF8E44D6F26751107F67B`
- `images/cpu_tests.img` size: `1474560` bytes
- `images/cpu_tests.img` SHA256:
  `EEA493C9E526B8083F96F3FB4A93326459A4D425F28E8E4F4DF106C116D42447`

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\test386.bin
.\tools\scan-download.ps1 .\homebrew\pico_286\images\cpu_tests.img
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 stable direct-overlay present buffer

Fixed flicker in the direct-present overlay path.

- Small overlays no longer draw into `SCREEN` and restore it immediately after
  `video_driver_disp_frame()`.
- When the app statistics overlay, disk LED, or overlay keyboard is visible,
  MiniFB copies the current `SCREEN` into the stable output frame, draws the
  overlay there, and passes that stable frame to `driver.so`.
- Plain DOS frames still present `SCREEN` directly when no overlay is active.
- The overlay keyboard still uses its cached `640x96` panel, but no longer
  needs a separate underlay restore buffer.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1386804` bytes
- `pico_286` SHA256:
  `37CB2FD6156F8EE3E6270E6AE3BF0202D09D3484CC717C20CD5F78876A8DD9A5`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 fullscreen menu direct draw

Optimized the full-screen MiniFB menu path.

- The disk menu and key preset editor already fill the whole output frame.
- When either full-screen menu is visible, `mfb_update()` now skips
  `SCREEN` -> `base_frame` preparation and skips copying the cached DOS frame
  back into the output frame.
- The small overlay layers are not mixed over these menus; the menu draw owns
  the full frame for that present.
- Normal DOS frames and the cached overlay keyboard path keep their previous
  direct-present behavior.  Small overlays later changed to use a stable output
  buffer instead of save/restore inside `SCREEN`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1391064` bytes
- `pico_286` SHA256:
  `3258BA6D20AD2591F4E9F6D0F7827E6D17D8BF250BDE468DC7033CA5A332425D`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 cached overlay keyboard

Optimized `[video] keyboard_mode=overlay`.

- The on-screen keyboard no longer makes MiniFB use the full large-overlay
  composition path by itself.
- The keyboard panel is rendered into a dedicated `640x96` RGB565 cache.
- The cache is refreshed only when visible keyboard state changes: selection,
  modifiers, symbol mode, press animation, cursor block, or visibility.
- Present-time drawing blits the cached keyboard panel through the direct
  overlay path.
- If the keyboard cache buffers cannot be allocated, the old full composition
  path is used as a fallback.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1389944` bytes
- `pico_286` SHA256:
  `A8C42591D887C254D37E212EDC64557E4E745B1F9DAE9CBB4247F351486A1620`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 configurable on-screen keyboard mode

Added `[video] keyboard_mode` to `pico_286.conf`.

- `normal` keeps the previous behavior: when the on-screen keyboard is open,
  the DOS image is resized into the area above the keyboard.
- `overlay` draws the on-screen keyboard over the DOS image without resizing
  the underlying framebuffer.
- `scaling_filter` is still used only when resizing is needed.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1381244` bytes
- `pico_286` SHA256:
  `74B49EADAB77E66333D07D7E058FFDFE5514DB24E18A235B2546D81888922CB3`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 dirty video rendering

Added R36SX video dirty tracking so the expensive `VIDEORAM`/register/palette
to `SCREEN` renderer runs only after visible emulated video state changes.

- Visible video memory writes mark the frame dirty.
- VGA/CGA/Tandy port writes, DAC/palette updates, CRTC register writes, active
  page changes, cursor position/shape changes, BIOS text writes, and cursor
  blink toggles also mark the frame dirty.
- `ticks_thread` still follows the configured target FPS, but it only calls
  `renderer()` when the dirty flag was set since the last rendered frame.
- MiniFB overlays such as disk LED, screenshot toast, stats, keyboard, disk
  menu, and key presets still present through their existing overlay paths.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1374052` bytes
- `pico_286` SHA256:
  `27B016E967771004E0D489E9977A17B262A6E90CF718BBC60613E64004857D8D`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 configurable audio sample rate

Added runtime audio mixer rate selection to `pico_286.conf`.

- `[audio] audio_sample_rate` accepts `44100` and `22050`.
- The R36SX native default remains `44100` Hz stereo.
- `22050` Hz halves the internal Pico-286 mixer rate and duplicates samples
  back to 44.1 kHz before calling the stock `driver.so` output path.
- `SOUND_FREQUENCY` is now runtime-configurable for the R36SX build, so PC
  speaker, SN76489, MIDI, OPL, and the main audio tick rate use the selected
  value.
- `driver.so` is still initialized at 44.1 kHz through the existing
  `driver_audio.h` helper.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1368624` bytes
- `pico_286` SHA256:
  `29F5235670480F9B648267CC5A4FCA29AEB03D72C0864E05EE5F0CCB89759D91`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 configurable audio device mix

Added `[audio]` switches to `pico_286.conf` so non-PC-speaker playback
devices can be muted independently while keeping their emulated I/O ports
visible to DOS software.

- The built-in PC speaker/beeper remains always enabled.
- Configurable devices: AdLib/OPL2, Sound Blaster, CMS/GameBlaster,
  SN76489/Tandy PSG, MPU-401/MIDI, Disney Sound Source, and Covox Speech
  Thing.
- Disabled Sound Blaster and Disney Sound Source devices still tick their
  sample clocks for DMA/FIFO side effects, but contribute silence to the
  mixer.
- Other disabled devices are skipped in the mixer so they do not contribute to
  the final stereo stream.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1363884` bytes
- `pico_286` SHA256:
  `558284BB5DBC900280A412071ACE7049069C3AC1BAB8686D0560DE52B0019CFE`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 cached pixel-font stats overlay

Changed the `Fn` + D-pad `Down` statistics overlay to avoid full-frame
composition when it is the only overlay on screen.

- The statistics table now uses a small built-in pixel font instead of the
  regular 8x8 font path.
- The rendered stats block is cached in a small RGB565 buffer and refreshed at
  most once per second, matching the statistics sampling period.
- Direct-present frames save the covered `SCREEN` rectangle, blit the cached
  stats block, present through `driver.so`, and then restore the original
  pixels, matching the disk LED approach.
- Statistics no longer make `mfb_update()` enter the large-overlay composition
  path by themselves.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1350728` bytes
- `pico_286` SHA256:
  `D379B1E0CA43D28A40FB1E8A760E8DE4672514EBA27A9F2A44B6CCE64570D1B5`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 configurable scaling filter

Added a configurable scaling filter for cases where the DOS image is resized
by the R36SX MiniFB layer.

- `pico_286.conf` now has `[video] scaling_filter=nearest`.
- Supported values are `nearest` and `bilinear`.
- `nearest` is the default and keeps sharp pixel edges.
- `bilinear` blends neighboring source rows when the DOS image is compressed
  under large overlays such as the on-screen keyboard.
- `r36sx_pico286_save_config()` preserves the setting when rewriting config.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1337836` bytes
- `pico_286` SHA256:
  `0006C7F8D02D7F726CCEDEB8D7D2D1AD7853032B78BDFA85110A2D884C5C39E3`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 CRTC stride for tweaked VGA modes

Updated the R36SX renderer to respect VGA CRTC row layout for graphics modes.

- CRTC start-address writes (`0Ch`/`0Dh`) now preserve the other byte instead
  of partially resetting `vram_offset`.
- The renderer now uses CRTC Offset Register `13h` for planar and chunky VGA
  row stride.
- Mode `0Dh` keeps the normal 40-byte visible stride, but handles tweaked
  layouts such as Supaplex/SPFIX `3Dh` as 122-byte rows.
- Modes `0Eh`, `0Fh`, `10h`, `11h`, `12h`, and `13h` also use the CRTC offset
  instead of hard-coded 80/320-byte rows.

Line compare and pixel-panning behavior are still deferred.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1330908` bytes
- `pico_286` SHA256:
  `7A56639A52C887A0CF831BB97976B4C7418FD3978174DC50400CE1FF7570B9E2`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 DOSBox 386 CPU comparison fixes

Compared the local 386-related CPU code against DOSBox 0.74-3 and adopted a
small set of compatible semantics instead of importing the whole CPU core:

- `0F 00` group 6 (`SLDT`, `STR`, `LLDT`, `LTR`, `VERR`, `VERW`) now rejects
  real-mode execution, matching DOSBox's protected-mode-only behavior.
- `0F 06 CLTS` is implemented for 286+ CPU modes and clears `CR0.TS`.
- `LGDT`/`LIDT` now load a 24-bit base without `66h` and a full 32-bit base
  with `66h`, matching DOSBox's `prefix_0f` vs `prefix_66_0f` handlers.
- `MOV Rd,CR0` now reports 386-style reserved bits 4..30 set.
- CR3 writes/reads now keep only the page-directory-aligned upper bits.

Detailed notes: `CPU_386_DOSBOX_COMPARISON.md`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1332700` bytes
- `pico_286` SHA256:
  `46FB1C062F4400D0CC54CAA8B2586CDD8CE38667C8290436FC680AEAE29C3C10`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 raise minimum adaptive exec86 quantum

Raised `R36SX_EXEC86_MIN_LOOPS` from `100` to `1000` instructions.
This keeps the adaptive controller from shrinking a frame's emulated CPU work
into very tiny chunks under heavy host-side load.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1332160` bytes
- `pico_286` SHA256:
  `B5E9101584E255B90BA51C61EC094F8D4AB1CF680896292366BC0F2717B60681`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 keep overlay cost out of adaptive exec86 quantum

Changed adaptive quantum timing to measure only the `exec86()` call.

- The previous implementation measured the whole active host frame, including
  `mfb_update()` overlay composition.
- Opening the on-screen keyboard made the frame more expensive and caused the
  adaptive controller to reduce emulated x86 instructions even though the CPU
  core itself was not slower.
- The controller now compares `exec86()` elapsed time against the configured
  `target_fps` frame budget.  Keyboard, menu, screenshot, and other overlay
  rendering costs no longer reduce the CPU quantum.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1332176` bytes
- `pico_286` SHA256:
  `A4B62760CA64B10D8171D39A91EB64F8E97735731FD87B5CA8D2319941D89194`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 adaptive exec86 quantum and target FPS

Added adaptive main-loop CPU quantum control for the R36SX native build.

- `pico_286.conf` now has a `[timing]` section with `target_fps=60`.
- The main-loop frame budget is derived from `target_fps`, so the old 16.6 ms
  frame time is no longer a hard-coded magic value.
- The initial maximum quantum is still derived from `cpu_mhz`.
- If an active frame exceeds the target budget, the loop estimates the quantum
  that would fit and steps downward by at most one quarter of the current
  value.
- If an active frame has spare time, the loop grows the quantum by one quarter
  back toward the `cpu_mhz`-derived limit.
- The quantum is clamped to at least 100 `exec86()` instructions per frame.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.  The compiler emitted one pre-existing upstream
warning from `#pragma GCC optimize("Ofast")` in `xms.c`.

Result:

- `pico_286` size: `1332016` bytes
- `pico_286` SHA256:
  `4D8F4D8C89C6E5BDA4831D375B2449A4C246FF0702CB3084C994F960F6F71604`

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats.  The `disk_image` and patch copies are
byte-identical by SHA256.

## 2026-05-31 disk image directory migration

Moved Pico-286 disk images into an `images/` subdirectory so they no longer
mix with the executable, config files, ROMs, and logs.

- Default disk config paths now use `images/FreeDOS1.img`,
  `images/sopwith.img`, `images/hdd.img`, and `images/hdd2.img`.
- The disk menu scans `images/` first, while still listing legacy root-level
  `.img` files for compatibility.
- Legacy relative config values without a directory separator, such as
  `FreeDOS1.img`, resolve to `images/FreeDOS1.img` if the root file is absent.
- `rebuild_cpu_tests_disk.ps1` now writes
  `homebrew/pico_286/images/cpu_tests.img`.

Rebuild commands:

```powershell
.\homebrew\pico_286\tests\rebuild_cpu_tests_disk.ps1
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Result:

- `pico_286` size: `1325040` bytes
- `pico_286` SHA256:
  `23C2463906890A1DC830F0528E66E6C14AF29DBA86EB4384C9B1D4D32D7D0D7F`
- `test386.bin` size: `65536` bytes
- `test386.bin` SHA256:
  `7E91F03B910FE52508D28ADD2AC4CF4F73B3D23F5DB7B77A5315D6F0DD234497`
- `images/cpu_tests.img` size: `1474560` bytes
- `images/cpu_tests.img` SHA256:
  `C4A8CC49F87BD3BBFEDC77061B18065603BB5297E0D97BF13AA18B06F9A1C483`

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\images\cpu_tests.img
```

Microsoft Defender reported no threats for both files.  The `disk_image` and
patch copies are byte-identical by SHA256.

## 2026-05-31 BIOS mode menu switch

Added a configurable BIOS ROM provider for the native R36SX Pico-286 build.

- `pico_286.conf` now contains a `[bios]` section.
- `bios=normal` uses the embedded Turbo XT compatible BIOS.
- `bios=test386` loads the external 64 KB test BIOS from
  `test_bios_rom=test386.bin`.
- `test386.bin` is resolved relative to `pico_286.conf`.
- The disk image menu now has a `BIOS  NORMAL/TEST386` row.  Saving after a
  BIOS change requests a soft reset so the selected ROM starts immediately.
- In `test386` mode, memory reads from `F0000h-FFFFFh` come from the external
  ROM, and writes to that range are ignored like ROM.

The external ROM file is copied next to the native executable:

- `homebrew/pico_286/test386.bin`
- `disk_image/MIPS_NATIVE/pico_286/test386.bin`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/test386.bin`

Rebuild commands:

```powershell
.\homebrew\pico_286\tests\rebuild_cpu_tests_disk.ps1
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.  The compiler emitted only pre-existing upstream
warnings from `#pragma GCC optimize("Ofast")` and the EMS inline helper.

Result:

- `pico_286` size: `1322776` bytes
- `pico_286` SHA256:
  `18BDBBEF191F7A463EACF756B93F6F3A92D6EA5FEA7E2E31836159CE845A4016`
- `test386.bin` size: `65536` bytes
- `test386.bin` SHA256:
  `7E91F03B910FE52508D28ADD2AC4CF4F73B3D23F5DB7B77A5315D6F0DD234497`
- `cpu_tests.img` size: `1474560` bytes
- `cpu_tests.img` SHA256:
  `6FF84B315AF6235934DE90CB775C517CDB2909BF2C9DFB567625D86BFCBB2A06`

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\test386.bin
.\tools\scan-download.ps1 .\homebrew\pico_286\images\cpu_tests.img
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.  The disk-image
and patch copies are byte-identical by SHA256.

## 2026-05-31 test386.asm debug ROM payload

Downloaded `barotto/test386.asm` into `homebrew/pico_286/tests/test386.asm`
and kept it as a local source copy.  The downloaded source tree was scanned
with Microsoft Defender through `tools/scan-download.ps1`; no threats were
reported.

The R36SX build changes `src/configuration.asm` to use Pico-286 debug ports:

- `POST_PORT equ 0x190` at the time; a later build changed this to the
  standard `0x80`.
- `OUT_PORT equ 0x191`
- `DEBUG equ 1`

`r36sx_ports.c` now logs writes to those ports as `test386:` lines in
`pico_286.log`.  Port `190h` logged POST byte values at the time, and port `191h` collects
ASCII text until newline.

Downloaded official NASM 3.01 for Windows x86-64 from:

```text
https://www.nasm.us/pub/nasm/releasebuilds/3.01/win64/nasm-3.01-win64.zip
```

The ZIP archive, extracted NASM directory, and `nasm.exe` were scanned with
Microsoft Defender; no threats were reported.

Build command:

```powershell
.\homebrew\pico_286\tests\build_test386_r36sx.ps1
```

Equivalent NASM command:

```powershell
.\tools\nasm-3.01-win64\nasm-3.01\nasm.exe -i.\homebrew\pico_286\tests\test386.asm\src\ -f bin .\homebrew\pico_286\tests\test386.asm\src\test386.asm -w-all -l .\homebrew\pico_286\tests\test386.asm\build\test386.lst -o .\homebrew\pico_286\tests\test386.asm\build\test386.bin
```

ROM payload:

- `homebrew/pico_286/tests/test386.asm/build/test386.bin`
- Size: `65536` bytes
- SHA256: `7E91F03B910FE52508D28ADD2AC4CF4F73B3D23F5DB7B77A5315D6F0DD234497`

`test386.bin` was scanned with Microsoft Defender; no threats were
reported.

Rebuilt the CPU test floppy:

```powershell
.\homebrew\pico_286\tests\rebuild_cpu_tests_disk.ps1
```

The resulting `cpu_tests.img` contains:

- `ID.COM`
- `TEST386.COM`
- `TEST386.BIN`
- `CPUID.ASM`
- `ID.ASM`
- `README.TXT`

`TEST386.BIN` is the R36SX `test386.asm` build.  It is a 64 KB BIOS replacement
ROM, not a DOS `.COM` program, so the floppy stores it as a payload/reference;
executing it requires an emulator path that maps it at physical `F0000h` and
resets into its reset vector.

CPU test floppy:

- `homebrew/pico_286/cpu_tests.img`
- Size: `1474560` bytes
- SHA256: `6FF84B315AF6235934DE90CB775C517CDB2909BF2C9DFB567625D86BFCBB2A06`

The rebuilt floppy image was scanned with Microsoft Defender; no threats were
reported.  The same image was copied to:

- `disk_image/MIPS_NATIVE/pico_286/cpu_tests.img`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/cpu_tests.img`

Rebuilt Pico-286 so the debug ports are active:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1308684` bytes
- SHA256: `8C141C077990A7A8A6CD7A6BE6A3F96729280DE3ED2B2DF2138C6AFF36056FA0`

The homebrew and disk-image binary copies were scanned with Microsoft Defender;
no threats were reported.  The patch binary is byte-identical to those copies
by SHA256.

## 2026-05-31 VGA DAC palette handling

Fixed VGA DAC palette programming for mode 13h/VGA software that writes the
palette directly through ports `3C7h`, `3C8h`, and `3C9h`:

- `3C8h` write now resets the DAC write RGB component counter.
- `3C7h` write now resets the DAC read RGB component counter and switches the
  DAC state to read mode.
- `3C9h` write now masks incoming DAC components to 6 bits and expands them to
  RGB888 with `(value << 2) | (value >> 4)`.
- `3C9h` read now returns red, green, and blue sequentially and auto-increments
  the read palette index after blue.
- BIOS `INT 10h AX=1010h/1012h/1015h/1017h` uses the same DAC helpers.
  `AX=1012h` and `AX=1017h` now iterate exactly `CX` palette entries, so a
  full 256-color block starting at index 0 works correctly.

Reference behavior: standard VGA mode 13h palette programming writes the DAC
start index to `3C8h`, then writes 6-bit red/green/blue components to `3C9h`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The compiler still reports pre-existing warnings in upstream FPU/audio/pragma
code.  No new warnings came from the VGA DAC changes.  `zig objcopy
--strip-all` still returned `error: unimplemented`, so the unstripped binary
was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1308072` bytes
- SHA256: `61DE9B773E8814C44D1EDDF626C73B8B29D4BFA794E1EBBD883BAF9E8747B9CB`

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.

## 2026-05-30 compiler warning cleanup

Cleaned up the remaining Pico-286 compile warnings seen in the native R36SX
build:

- `network-redirector.c.inl`: `to_dos_name()` now accepts a raw DOS 8.3 output
  buffer and writes it as bytes, avoiding `char *` vs `unsigned char *`
  pointer-sign warnings for DTA `fname[11]`.
- `r36sx_cpu.c`: VGA DAC block palette loading now reads red, green, and blue
  bytes into temporaries before calling the `rgb()` macro, avoiding multiple
  unsequenced `memloc++` side effects inside one macro invocation.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The C/C++ compiler emitted no warnings.  `zig objcopy --strip-all` still
returned `error: unimplemented`, so the unstripped binary was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1128984` bytes
- SHA256: `F14EC8268BD4B4CFF86DB65BCB16FE70C0675353EF658FC49DC1EA6A285B9D10`

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.

## 2026-05-30 CHKDSK invalid-opcode investigation

The FreeDOS `CHKDSK.EXE` screenshot showed an `Invalid Opcode` trap while
checking drive C:.  The executable is UPX-packed, so the bytes shown by the DOS
exception handler are from the unpacked in-memory image rather than a direct
file offset in `CHKDSK.EXE`.

Added two CPU-core updates:

- debug builds now log the exact faulting `CS:IP`, the next 8 opcode bytes, key
  registers, and flags before raising `INT 6`;
- implemented the 80386 bit-test instruction family `BT`, `BTS`, `BTR`, and
  `BTC` for register and memory operands, including the `0F BA /4..7`
  immediate-bit forms.  These instructions are common in bitmap/FAT scanning
  code and were still missing from the 386 real-mode path.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1128748` bytes
- SHA256: `F8D3502B5D27E1ED9DA73EE624E20933C4E38AB7732DE5B962BF45ED39E2FCC9`

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.

## 2026-05-30 60 Hz main-loop frame pacing

Changed the native R36SX main loop to run on a fixed 60 Hz cadence.  Each loop
now targets a `16666 us` frame period and yields the remaining time to Linux
with `usleep()`.

The configured `cpu_mhz` value still maps to an execution quantum per
millisecond.  To avoid slowing the emulated CPU by the new 16 ms pacing, the
main loop scales it to a per-frame quantum before calling `exec86()`:

```c
cpu_exec_loops_per_frame =
    cpu_exec_loops_per_ms * R36SX_MAIN_LOOP_FRAME_US / 1000;
```

If a frame overruns, the loop skips the normal frame sleep.  If the emulated
CPU is also halted in that overrun state, it still performs the short HLT idle
sleep.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1126056` bytes
- SHA256: `B4AC18F1E4C0D75B16A5FD2BA8EFEDBC3034DDA9E75A9C4F190C9CA1BD8083C7`

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.

## 2026-05-30 sleep only while emulated CPU is halted

Changed the R36SX main loop so it no longer needs a fixed sleep/yield in every
iteration.  The emulated `HLT` instruction already sets `hltstate` and makes
`exec86()` return.  The CPU core now exposes:

```c
uint8_t r36sx_cpu_waiting_for_interrupt(void);
```

The function reports true only when the emulated CPU is halted and there is no
unmasked pending IRQ ready to wake it.  The Linux main loop checks it at the end
of each iteration and calls:

```c
usleep(R36SX_HLT_SLEEP_US); /* currently 1000 us */
```

only in that state.  Active DOS code still runs without a fixed per-loop sleep.
Timer IRQs from `ticks_thread()` wake the halted CPU on the next `exec86()`
call, matching the normal PC `HLT`/interrupt flow closely enough for this
single-process emulator.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1124696` bytes
- SHA256: `2F59AB363B2DAA1B28B07F86BC4415D3B5745B5913D090344714E69D084BDEC3`

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.

## 2026-05-30 80386 real-mode instruction coverage

Reviewed the current 386 path and filled in the practical real-mode gaps that
were still falling back to 16-bit execution or `INT 6`.

Implemented:

- 32-bit operand-size override forms for common `MOV`, ALU, immediate ALU,
  register `INC`/`DEC`, stack `PUSH`/`POP`, shifts, `TEST`, `XCHG`, `LEA`,
  `CBW/CWDE`, `CWD/CDQ`, `MOVSD`, `STOSD`, `LODSD`, `SCASD`, near
  `CALL`/`JMP`/`RET`, `MUL`/`IMUL`/`DIV`/`IDIV`, and group `FF` operations;
- 386 `0F xx` real-mode user instructions: near `Jcc`, `SETcc`, `PUSH`/`POP`
  `FS`/`GS`, `IMUL Gv,Ev`, `MOVZX`, `MOVSX`, `BSF`, and `BSR`;
- correct 32-bit carry/overflow flag handling for ADD/ADC/SUB/SBB/logical
  operations.

Still intentionally out of scope: full 386 protected-mode execution and
system-control `0F xx` instructions (`LGDT`, `LIDT`, `SMSW`, `LMSW`, `MOV CRx`,
task gates, privilege checks, descriptor cache, paging).

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still returned `error: unimplemented`, so the
unstripped binary was kept.

Updated binaries:

- `homebrew/pico_286/pico_286`
- `disk_image/MIPS_NATIVE/pico_286/pico_286`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Result:

- Size: `1124260` bytes
- SHA256: `C3D87363CBC3B75902E618C6D26857E76240D56C0F81D4DBFB39AC37F0567451`

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Microsoft Defender reported no threats for all three files.

## 2026-05-30 configurable DOS host drive H:

Implemented the R36SX side of Pico-286's upstream host filesystem passthrough.
The bundled network redirector still uses the DOS `INT 2Fh/11h` interface, but
its host base directory is now read from `pico_286.conf` instead of the
upstream Linux default `/tmp`.

New config section:

```ini
[host_drive]
host_drive_path=host
```

Relative paths are resolved next to `pico_286.conf`, so the default maps DOS
drive `H:` to `MIPS_NATIVE/pico_286/host` on the SD card.  The directory is
created on startup when possible.  DOS still has to run upstream
`MAPDRIVE.COM` after boot to mark `H:` as a network drive, and `CONFIG.SYS`
must set `LASTDRIVE=H` or higher.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,091,492 bytes
- SHA256: `43CBA5D04F6F62037B922EADA6E56D93B3724C2C4C406785A925B395D3941A11`
- Defender scan: found no threats in all three updated copies
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-31 protected-mode diagnostics

Implemented the first protected-mode TODO item: debug builds now log the main
startup probes used by 386 DOS extenders.  With `DEBUG=1`, the CPU core logs:

- DPMI detection probes through `INT 2Fh AX=1686h/1687h`.
- The first 32 `INT 31h` DPMI service calls.
- The first 32 VCPI-style `INT 67h AX=DE00h..DEFFh` calls.
- `LMSW`, `MOV CR0`, `LGDT`, `LIDT`, `LLDT`, and `LTR`.
- The first protected-mode fault/unsupported opcode, including bytes at
  `CS:EIP`, CR0/CR2/CR3, GDTR/IDTR, LDTR/TR, stack registers, and flags.

This is diagnostic-only: it does not add DPMI, VCPI, paging, privilege checks,
or missing protected-mode semantics yet.

Build command:

```powershell
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --debug-log --opt-level O3 --strip --out homebrew/pico_286/pico_286.debug
```

Scan command:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.debug
```

Result:

- `pico_286.debug` built successfully.
- Defender scan: found no threats.

## 2026-05-31 VCPI probe handling

Added an explicit VCPI handler for `INT 67h AX=DE00h..DE0Ch`.  The current
port does not claim VCPI availability because VCPI is normally provided by an
EMS/V86 control program such as EMM386, and Pico-286 still boots real-mode DOS
directly.  Reporting VCPI as present would make DOS extenders call into a
server interface that does not yet have V86 mode, paging, or a real VCPI
protected-mode entry point behind it.

Behavior:

- `INT 67h AX=DE00h` now returns `AH=80h`, `BH=0`, `BL=0` to report VCPI not
  present.
- `INT 67h AX=DE01h..DE0Ch` now returns `AH=80h` instead of falling through an
  unrelated interrupt vector.
- Unknown `INT 67h AX=DExxh` subfunctions return `AH=8Fh`.
- Debug builds log these probes with the existing protected-mode diagnostics.

References:

- RBIL VCPI installation check:
  `https://fd.lod.bz/rbil/interrup/dos_extenders/67de00.html`
- RBIL VCPI protected-mode interface:
  `https://fd.lod.bz/rbil/interrup/dos_extenders/67de01.html`
- RBIL VCPI switch-to-protected-mode summary:
  `https://files.mpoli.fi/unpacked/software/texts/computer/inter58d.zip/interrup.o`

Build commands:

```powershell
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Result:

- `pico_286` size: 440,048 bytes
- `pico_286` SHA256:
  `8C25DF78734B272D4BF5BECA081875B9B7BCFF4F6A09145F965CB2064512E5CC`
- `pico_286.dsp` size: 432,896 bytes
- `pico_286.dsp` SHA256:
  `48A60D02A8199F5AC132DCCAB8FCBA46EFD7B00F93F4885A549751DDB26D2F3F`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.dsp`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.dsp`

## 2026-05-31 protected-mode descriptor checks

Reviewed Intel 80386 protected-mode descriptor behavior and DOSBox-X CPU
source before updating the port.  The current `pico_286` and `pico_286.dsp`
binaries add `R36SX_ENABLE_PROTECTED_MODE=1` as a compile-time switch; passing
`-DisableProtectedMode` to the PowerShell build scripts or
`--disable-protected-mode` to the WSL shell script forces `CR0.PE` off.

The protected-mode path now supports LDT-backed selectors after `LLDT`, loads
`TR` through a TSS descriptor, validates code/data/stack descriptor types when
loading segment registers, and validates the target CS descriptor before
entering a protected-mode interrupt/trap gate.  This is still not a complete
386 protected-mode implementation: paging, privilege checks, task switching,
call gates, and full 32-bit `EIP` execution remain open.

References:

- Intel 80386 protected-mode descriptor tables:
  `https://www.ardent-tool.com/CPU/docs/Intel/386/manuals/prref386/s06_03.htm`
- DOSBox-X CPU source:
  `https://dosbox-x.com/doxygen/html/cpu_8cpp_source.html`

Build commands:

```powershell
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Result:

- `pico_286` size: 435,612 bytes
- `pico_286` SHA256:
  `AEE2FAD17D650E032FD6DAD60FDFFD2F7604C2E1081B1A7C3B7B9403F6969908`
- `pico_286.dsp` size: 427,564 bytes
- `pico_286.dsp` SHA256:
  `2F1EE781BAF4E3DAD76569658524861566FE22CC8528FB9D021CA5DE33D05657`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.dsp`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.dsp`

## 2026-05-31 32-bit protected-mode execution groundwork

Protected-mode DOS extenders such as the ones used by Doom need more than
GDT/IDT entry: they normally switch to 386 code descriptors where the CS D/B
bit makes operand and address size default to 32 bits, and the SS D/B bit makes
stack operations use `ESP`.  The current `pico_286` and `pico_286.dsp`
binaries now keep `CPU_IP` as a 32-bit `EIP`, mask it only for 16-bit code
segments, toggle effective operand/address size with `66h`/`67h`, use 32-bit
defaults from CS descriptors, and route `push`/`pop` through `ESP` when SS is a
32-bit stack segment.  The 32-bit opcode helper also no longer truncates near
and far 32-bit calls, jumps, returns, and protected interrupt target offsets to
16 bits.

This is still not enough to guarantee DOS/4GW or Doom compatibility.  Paging,
privilege transitions, task gates/TSS stack switching, call gates, DPMI/VCPI,
and missing 32-bit forms of less common opcodes remain likely blockers.

Build commands:

```powershell
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd C:\Work\r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Result:

- `pico_286` size: 437,392 bytes
- `pico_286` SHA256:
  `E36ABD32EDB0697687802E5B446AAF85CE48B64270FD4784BDFF40CEAE2A6651`
- `pico_286.dsp` size: 431,740 bytes
- `pico_286.dsp` SHA256:
  `8D27534FA936910F7114C7EEF06CB4312EDF693BD6823829EE523A1F88A51886`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.dsp`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.dsp`

## 2026-05-31 native fast memory path

Added `R36SX_NATIVE_FAST_MEMORY`, enabled by default in both Pico-286 build
scripts.  In the R36SX native build, CPU `getmem*`/`putmem*` now use inline
fast helpers for conventional RAM and fall back to the existing `*_ob` memory
map for video RAM, EMS, BIOS ROM, UMB, HMA, and A20 wrapping.  The old
function-pointer memory backend remains available with
`--disable-fast-memory` in the WSL build wrapper.

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Scan commands:

```powershell
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 -Path disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 -Path disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Result:

- `homebrew/pico_286/pico_286`
  - Size: 428,896 bytes
  - SHA256: `404C7D8D581EED25958640B34F06E3AFA333C08AB62FE55CABEBA9ABF7C248EF`
- `homebrew/pico_286/pico_286.dsp`
  - Size: 422,960 bytes
  - SHA256: `28D85715B02BFC4D400DD2A29690C598FE56C3EF0D96C59D8D0287AC718AF354`
- Defender scan: found no threats for the rebuilt binaries and their
  `disk_image` / `patches` copies.

## 2026-05-31 REP MOVS/STOS RAM block-copy path

Added a conservative fast path for repeated string operations in the R36SX
native build.  `REP MOVSB/MOVSW/MOVSD` now uses direct RAM block copies when
`DF=0` and both source and destination spans are entirely conventional RAM.
Overlapping forward copies are still handled byte/word/dword in x86 order, not
with `memmove`, so overlap semantics remain the same as the CPU instruction.

`REP STOSB/STOSW/STOSD` also bypasses per-byte `getmem`/`putmem` when the
destination is conventional RAM.  VGA, EMS, HMA, A20 wrapping, BIOS ROM, and
reverse-direction string ops continue to use the exact older memory path.

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Scan commands:

```powershell
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 -Path disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 -Path disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Result:

- `homebrew/pico_286/pico_286`
  - Size: 431,456 bytes
  - SHA256: `03802F2B799638D3B4DFA21518E26880961B27DC43C1EF66AC1AF3B4F026B12C`
- `homebrew/pico_286/pico_286.dsp`
  - Size: 424,224 bytes
  - SHA256: `6792F3E53E786690776A18CD61D37FB45022DFE02E1A933A6BCFDED8022A70F7`
- Defender scan: found no threats for the rebuilt binaries and their
  `disk_image` / `patches` copies.

## 2026-05-31 segment base cache

Added `R36SX_SEGMENT_BASE_CACHE=1` to both Pico-286 build scripts.  The R36SX
CPU now keeps a parallel selector/base cache for `ES`, `CS`, `SS`, `DS`, `FS`,
and `GS`.  `segbase(selector)` resolves current segment selectors through this
cache before falling back to the protected-mode descriptor lookup helper.

The effective-address hot path also tracks `useseg_base` next to `useseg`, so
default segments and segment override prefixes update both selector and base.
`getea()` and `LEA` no longer need to call `segbase(useseg)` on their common
paths.

Rebuild commands:

```powershell
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --strip --out homebrew/pico_286/pico_286
wsl.exe --cd /mnt/c/Work/r36sx_disasm bash homebrew/pico_286/build_pico_286_wsl.sh --opt-level O3 --enable-mips-dsp --strip --out homebrew/pico_286/pico_286.dsp
```

Scan commands:

```powershell
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286
.\tools\scan-download.ps1 -Path homebrew\pico_286\pico_286.dsp
.\tools\scan-download.ps1 -Path disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 -Path disk_image\MIPS_NATIVE\pico_286\pico_286.dsp
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 -Path patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286.dsp
```

Result:

- `homebrew/pico_286/pico_286`
  - Size: 435,548 bytes
  - SHA256: `DCF5FE101B11F4FF09FA1DE6492A434FA1F32F415C197845A12EFC68ACF74CC8`
- `homebrew/pico_286/pico_286.dsp`
  - Size: 427,724 bytes
  - SHA256: `6C68272A6461B994D18970A93279D89D597157CDB67D7159F9862761A34B59D1`
- Defender scan: found no threats for the rebuilt binaries and their
  `disk_image` / `patches` copies.

## 2026-05-30 PCjs CPU test floppy

Downloaded the PCjs CPU test sources with a sparse Git checkout:

```powershell
git clone --filter=blob:none --sparse https://github.com/jeffpar/pcjs.git internet_sources\pcjs_cpu_tests
git -C internet_sources\pcjs_cpu_tests sparse-checkout set software/pcx86/test/cpu
```

The ready DOS programs are in `software/pcx86/test/cpu/bin`:

- `ID.COM`
- `TEST386.COM`

Created `homebrew/pico_286/cpu_tests.img`, a 1.44 MB FAT12 floppy image, with:

- `ID.COM`
- `TEST386.COM`
- `CPUID.ASM`
- `ID.ASM`
- `README.TXT`

Build command:

```powershell
python tools\create_fat12_floppy.py --output homebrew\pico_286\cpu_tests.img --label CPUTESTS --file ID.COM=internet_sources\pcjs_cpu_tests\software\pcx86\test\cpu\bin\id.com --file TEST386.COM=internet_sources\pcjs_cpu_tests\software\pcx86\test\cpu\bin\test386.com --file CPUID.ASM=internet_sources\pcjs_cpu_tests\software\pcx86\test\cpu\cpuid.asm --file ID.ASM=internet_sources\pcjs_cpu_tests\software\pcx86\test\cpu\id.asm --file README.TXT=homebrew\pico_286\dos_files\cpu_tests_readme.txt
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\internet_sources\pcjs_cpu_tests\software\pcx86\test\cpu\bin\id.com
.\tools\scan-download.ps1 .\internet_sources\pcjs_cpu_tests\software\pcx86\test\cpu\bin\test386.com
.\tools\scan-download.ps1 .\homebrew\pico_286\cpu_tests.img
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\cpu_tests.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\cpu_tests.img
```

Result:

- Output: `homebrew/pico_286/cpu_tests.img`
- Size: 1,474,560 bytes
- SHA256: `8005293284DC5486E1268C495356B319EEBCE4F3ECB3CD76FE09CCC5DEDCF76D`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/cpu_tests.img`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/cpu_tests.img`

## 2026-05-30 experimental 386 protected mode core

Added the first usable protected-mode layer to the R36SX Pico-286 CPU core.
The guest still boots in real mode like a real PC, but it can now enter
protected mode through `LMSW` or `MOV CR0`, load `GDTR`/`IDTR`, and reload
segment descriptors through protected far control transfers.

Implemented pieces:

- `CR0`, `CR2`, `CR3`, `GDTR`, `IDTR`, `LDTR` selector, and `TR` selector
  state;
- hidden segment descriptor caches for `CS`, `DS`, `ES`, `SS`, `FS`, and `GS`;
- GDT descriptor decoding with base, limit, access byte, and granularity bits;
- protected-mode segment-base address calculation for normal memory operands;
- system opcode handlers for `0F 00`, `0F 01`, `0F 20`, and `0F 22`;
- descriptor-cache reloads for `MOV Sreg`, `POP Sreg`, `LES`, `LDS`, far
  `CALL`, far `JMP`, far `RET`, and `IRET`;
- basic protected interrupt/trap gate delivery through `IDTR`.

Known limitations remain: paging, privilege checks, call gates, task switching,
TSS stack switching, and full 32-bit `EIP` execution are not complete.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.  The remaining compiler warnings are the known upstream
FPU/pragma/audio-inline warnings; this change did not add warnings in
`r36sx_cpu.c`.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,304,904 bytes
- SHA256: `3FCAADC76A38CE59A854A75E0AF2D6664C04FA20CE0DA94915801CEBAFB5564A`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 default 80386 compatibility mode

The R36SX Pico-286 port now defaults to `cpu_model=80386` when no config file
or `cpu_model` key is present.  The shipped configs in `homebrew`, `disk_image`,
and `patches/disk_image_patch_pico_286` also set:

```ini
[cpu]
cpu_model=80386
cpu_mode=real
```

The config parser still accepts `8086`, `80286`, and `80386`.  The CPU decoder
uses that model to reject higher-generation instructions with `INT 6`: 80186+
opcodes remain blocked in `8086`, and 386-only prefixes/segment forms remain
blocked unless `80386` is selected.  The 386 real-mode path now also handles
operand-size overridden `PUSHFD`/`POPFD` and `PUSHAD`/`POPAD`, which are common
in DOS CPU detection code.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
powershell -ExecutionPolicy Bypass -File .\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,088,212 bytes
- SHA256: `D95AE71E8C14DE73AFA18D2FD0C684FFCB374916E73EC3B93F911C22F1E04F49`
- Defender scan: found no threats in all three updated copies
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 VGA register and memory model fixes

Applied the first pass of VGA model fixes from the register/memory audit.

Source changes were intentionally split into separate commits:

- `Route VGA register reads`: routed sequencer/graphics/attribute/DAC reads
  through `vga_portin()` and reset the Attribute Controller flip-flop when
  reading `0x3DA`.
- `Track VGA attribute registers`: stored Attribute Controller registers,
  used a 5-bit Attribute Controller index, and added minimal DAC mask and
  Misc Output register readback.
- `Fix VGA write mode 3 masking`: made write mode 3 use
  `(rotated_cpu_byte & bit_mask)` as the selector and Set/Reset as the source.
- `Respect VGA memory map selection`: honored Graphics Controller register 6
  memory map selection for `A000`, `B000`, and `B800` VGA windows.
- `Fix VGA chain4 mode 13 rendering`: corrected Sequencer Memory Mode chain-4
  bit handling and made unchained Mode 13h read the same packed plane-byte
  layout that the write path stores.
- `Apply VGA start address in graphics renderer`: made EGA/VGA graphics
  renderers apply CRTC Start Address (`vram_offset`) and wrap indexes inside
  the 64 KiB logical VRAM window.

The remaining larger VGA items are still intentionally deferred: full CRTC
Offset/stride timing semantics and VGA text font plane 2 rendering need a
separate, narrower test case because they can change many text and graphics
modes at once.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,085,216 bytes
- SHA256: `4DF6DF0894F39D2310F66E3819DACB2DC6C9C88004B6C1AAA4A69D1757022CE2`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 3DBENCH VGA Mode 13h rendering fix

Investigated `C:\Temp\3DBENCH.EXE` with Ghidra 12.0.4.  The DOS EXE is
self-relocating, so the default analysis only found the startup stub.  Added
`ghidra_scripts/DumpDisasmRanges.java` and dumped the relevant video ranges.

Findings:

- `3DBENCH.EXE` enters graphics with `MOV AX,0013h` / `INT 10h`, so it uses
  standard VGA Mode 13h, 320x200x256.
- It loads palette blocks with `MOV AX,1012h` / `INT 10h`.
- It clears and draws the screen with direct writes to `A000:0000`.
- No direct VGA sequencer/graphics-controller port programming was found in
  the inspected video setup path.

Fix:

- `vga_mem_read()` / `vga_mem_write()` / 16-bit variants now treat non-planar
  Mode 13h as linear 8-bit video memory: one emulated byte per
  `VIDEORAM[offset]` cell.
- The R36SX renderer no longer reads non-planar Mode 13h by casting
  `VIDEORAM` to `uint8_t *`; it reads the low byte from the logical
  `VIDEORAM[]` cell instead.

Ghidra commands:

```powershell
.\ghidra_12.0.4_PUBLIC\support\analyzeHeadless.bat .\ghidra_projects 3dbench_dos -import C:\Temp\3DBENCH.EXE -scriptPath .\ghidra_scripts -postScript ExportDisasmAndDecompile.java .\ghidra_exports\3DBENCH.EXE -deleteProject
.\ghidra_12.0.4_PUBLIC\support\analyzeHeadless.bat .\ghidra_projects 3dbench_disasm_ranges -import C:\Temp\3DBENCH.EXE -scriptPath .\ghidra_scripts -postScript DumpDisasmRanges.java .\ghidra_exports\3DBENCH.EXE\video_ranges.s 1000:3d8f 0x80 1000:3f50 0xd0 1000:40c8 0x40 1000:44c0 0x30 1000:69d8 0x30 -deleteProject
```

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,079,928 bytes
- SHA256: `DDD866F5E2550E4B9A046F44E1C3247257DDFF4B47C1BDD9E54644B70ED199C3`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 memory bounds hardening

Audited emulator memory access paths and fixed host-array boundary hazards:

- RAM/UMB/HMA/BIOS fast word and dword paths now use direct casts only when
  the whole access fits in the target region; boundary-crossing accesses fall
  back to byte reads/writes.
- A20-disabled high addresses wrap with a 20-bit mask instead of recursive
  subtract-and-retry.
- EMS page selectors are constrained to the configured EMS size, and EMS
  word/dword accesses are assembled from bounded byte operations.
- VGA planar 16-bit reads/writes wrap `0xffff + 1` inside the 64 KiB VGA
  window instead of taking `VIDEORAM[0x10000]`.
- Disk insertion/ejection rejects unsupported drive indices before indexing
  `disk[4]`.
- DOS network redirector SDA/SFT/DTA pointers are range-checked before direct
  `RAM[]` access.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,079,216 bytes
- SHA256: `89390CE019A88F8366E727D9FD18A151A4F182245BCA6D88195CB431B7ABA263`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 on-screen keyboard symbol layout

Added a second on-screen keyboard layout for DOS symbols and punctuation.

- `L` or `R` toggles between the normal keyboard and the symbol keyboard while
  the on-screen keyboard is visible.
- The symbol layout includes shifted DOS/US-keyboard characters such as `!`,
  `@`, `#`, `$`, `%`, `^`, `&`, `*`, `(`, `)`, `_`, `<`, `>`, `?`, `|`, and
  `~`.
- Added missing keycode/scancode support for the backtick/tilde key and the
  bracket keys (`[`, `]`, `{`, `}`).
- The key preset picker can also switch layouts with `L` or `R`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,062,020 bytes
- SHA256: `B85E15CF6EABF28C44E92F0563443627BBB92407B21B25DF4E37C35C5CCCFF80`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 emulator key auto-repeat

Added typematic-style auto-repeat for keys that are sent into the emulated PC:

- physical R36SX buttons mapped by the active key preset now send one PC make
  scancode on press, repeated make scancodes while held, and one break scancode
  on release;
- Shift, Ctrl, and Alt are not repeated;
- the on-screen keyboard now repeats emitted keys while holding A, Start, B, X,
  or Y, so Backspace/Escape/Enter and the highlighted virtual key can repeat;
- the existing on-screen keyboard D-pad navigation repeat is unchanged.

The repeat timing is currently fixed in code: 420 ms initial delay, then one
repeat about every 70 ms.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,058,080 bytes
- SHA256: `3C59964570128A81702E1645508CDC4694573ADCFE7F068A74AEB60B84525222`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 configurable 386 CPU model mode

Added a configurable CPU identity layer for the R36SX Pico-286 port:

- `cpu_model=8086`, `80286`, or `80386` can now be parsed from the `[cpu]`
  config section;
- `cpu_mode=real` or `protected` can now be parsed and logged;
- the build enables the existing `CPU_386_EXTENDED_OPS` code path;
- `FS`/`GS`, `66h`, and `67h` are now accepted only when `cpu_model=80386`;
- 80186+ opcodes are rejected with `INT 6` when `cpu_model=8086`;
- 386 address-size override handling was corrected to use real 32-bit ModR/M
  and SIB addressing;
- 32-bit memory operands now read/write full dwords instead of truncating
  memory reads to 16 bits.

Important limitation: full 386 protected-mode execution is not implemented
yet.  `cpu_mode=protected` is accepted so configs can express the requested
mode, but startup logs that the protected-mode CPU core is still WIP and boots
the normal real-mode path.  A real protected-mode implementation still needs
descriptor-table state, segment descriptor cache, CR0/CR3 handling, protection
faults, privilege checks, interrupt/task gates, and the 386 `0F xx` system
instruction subset.

Example config:

```ini
[cpu]
cpu_model=80386
cpu_mode=real
cpu_mhz=32.768
```

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,051,696 bytes
- SHA256: `D6CAC3199D3DD75CB883798743524786893D8C0D2531BB860BDA7A0CCBC470B0`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 80286 real-mode correctness fixes

Fixed several obvious 80286 real-mode CPU emulation mismatches found during
the ISA audit:

- enabled 80286+ shift/rotate count masking to the low 5 bits;
- made default invalid opcodes raise `INT 6` at the faulting instruction;
- rejected 386-only `FS`/`GS` segment prefixes and segment-register encodings;
- fixed `INSB`/`INSW` to update only `DI`, and `OUTSB`/`OUTSW` to update only
  `SI`;
- made opcode `D6h` a no-op compatibility hole instead of falling through into
  `XLAT`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,026,204 bytes
- SHA256: `786758A39DEC9DCF4D7D0EE86152640C3596C4C553FAF8F6FE0ECBEBEEBF24D3`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 realistic CGA status port timing

Moved CGA status port `3DAh` emulation out of the renderer path.  `cga_portin`
now calculates a simple CGA raster phase from a monotonic timer and reports:

- bit 0 during horizontal/vertical blanking, when VRAM access is safe;
- bit 3 during the vertical retrace window.

The renderer no longer writes `port3DA` while drawing rows, so programs that
poll `3DAh` for CGA snow avoidance are no longer limited by host frame
presentation.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,020,252 bytes
- SHA256: `B4C8B3C4AF8B2A893249ED1F8D6AC053141AE41AE28AEF5C8D355955B375536C`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 opcode 0F invalid-opcode handling

CPUID is intentionally not implemented for the emulated 286-class CPU.  The
bug was that opcode `0F` was routed to a no-op default path, so a CPU probe
executing `0F A2` did not get the expected invalid-opcode exception and then
mis-decoded `A2` as a standalone instruction.

The CPU core now routes opcode `0F` to a real handler in both switch and
computed-goto dispatch.  In non-8086 builds it restores `IP` to the faulting
opcode and raises `INT 6`, matching the behavior CPU detector programs expect
when probing for unsupported CPUID/386+ instructions.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,019,272 bytes
- SHA256: `04F7A40008CC059DFD9EA3FA7378F362480CF70A754CBDC883188225CEA70B39`
- Defender scan: found no threats in the updated deployed copies
- `homebrew/pico_286/pico_286` has the same SHA256 as the scanned deployed
  copies
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 configurable emulated memory sizes

Added a `[memory]` section to `pico_286.conf`:

```ini
[memory]
conventional_kb=640
upper_kb=176
extended_kb=64
xms_kb=4096
```

The values are runtime limits over the compiled-in maximum buffers.  The port
now uses them as follows:

- `conventional_kb`: written to the BIOS Data Area memory-size fields;
- `upper_kb`: limits the XMS UMB allocator from `D000:0000` upward;
- `extended_kb`: returned by `INT 15h AH=88h`;
- `xms_kb`: limits the built-in XMS handler's free/allocated memory reporting.

XMS allocations now track requested KB per handle and fail when the configured
XMS pool is exhausted.  XMS moves are also bounds-checked against the configured
pool.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,018,680 bytes
- SHA256: `14524A7A06ADB151CAD455BB42293D4165E6866075013B499E7FC935DB50446B`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 centered screenshot toast

The screenshot confirmation toast is now centered on the screen instead of
being anchored in the upper-right corner.  The preview remains in the same
toast box below the `SCREENSHOT SAVED` / `SCREENSHOT FAILED` message.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,009,420 bytes
- SHA256: `8738F3780244DAD130E7DAF70EA010AD6C10E9255FD49168CDD7D6330BB585B0`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 statistics x86 rate in K/s

The `X86` row in the on-screen statistics table now displays thousands of
decoded x86 instruction loops per second, matching the compact `K/s` style used
for disk read/write rates.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,009,336 bytes
- SHA256: `16F3DD7ED93EADB8557433A71EF576AE297F7F6C993110870BDA34FD58BE9FCF`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 lower-right statistics table

Changed the `Fn` + D-pad `Down` statistics overlay from a single top-left text
line to a compact two-column table anchored in the lower-right corner directly
above the disk activity LED.  Metric names now stay in one column and values in
the next column:

```text
X86    123K/s
READ   0K/s
WRITE  0K/s
FPS    60
```

The shared MiniFB 8x8 text helper now reads `font_8x8` with the same
least-significant-bit-left convention as the DOS text renderer, fixing the
per-character horizontal mirroring that was visible in the stats line.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,009,372 bytes
- SHA256: `ED98F6095FD5858A155A5AAA3131FB76D8FAC32D15327FB47E7CEEE38350CFDC`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 CGA raw video memory path

Sopwith still showed corrupted colored rows in the top HUD area even after the
CGA renderer itself was fixed.  The remaining issue was lower in the memory
backend: every write to the `0xA0000..0xBFFFF` video range was routed through
the VGA planar `vga_mem_write()` path.  That is correct for EGA/VGA modes
`0Dh..13h`, but CGA/text/Tandy/Hercules modes expect raw byte-addressable
video memory at `B800:0000` or adjacent ranges.

`memory.c` now routes video reads/writes through small helpers:

- EGA/VGA modes `0Dh..13h` keep the existing VGA planar path;
- CGA/text/Tandy/Hercules and other non-VGA modes store and read raw bytes from
  the low byte of the `VIDEORAM[]` cells.

This should stop CGA programs such as Sopwith from being affected by stale VGA
sequencer/graphics-controller state.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 1,007,400 bytes
- SHA256: `7E91BA0398575E9BE6B46F1C0AFC20F1F683B6FCD82FF3C113EF8C168B301709`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-30 Fn shortcut help overlay

Added `Fn` + D-pad `Left` as an on-screen help toggle.  The overlay lists the
active Fn shortcuts: keyboard toggle, help, screenshot, statistics, disk menu,
key presets, soft reset, TinyMC exit, and long-Fn emergency exit.  Opening the
on-screen keyboard, disk menu, key preset editor, or soft-resetting the VM hides
the help panel so it does not stack over full-screen controls.

## 2026-05-30 screenshot feedback

`Fn` + D-pad `Up` now gives immediate feedback when a screenshot is requested:
the R36SX audio backend mixes a short camera-shutter click into the normal
`driver.so` PCM stream, and the MiniFB compositor shows a half-second
`SCREENSHOT SAVED`/`SCREENSHOT FAILED` message with a 160x120 preview of the
captured frame.  The preview is drawn only as an overlay after the saved frame
has already been written, so the screenshot file itself does not include the
confirmation UI.

## 2026-05-30 on-screen app statistics

Added an optional on-screen runtime statistics overlay for Pico-286.  When
enabled in `pico_286.conf`, `Fn` + D-pad `Down` toggles a compact top-left
overlay with:

- decoded x86 instruction loop count per second;
- host disk image read KB/s;
- host disk image write KB/s;
- presented FPS.

The config option is:

```ini
[stats]
app_stats_enabled=1
```

Set `app_stats_enabled=0` to disable the feature and ignore `Fn` + D-pad
`Down`.  The overlay uses the normal compositing path only while visible.

## 2026-05-30 Select key preset row

Changed the key preset editor so the lower-left physical button slot shows the
actual `SELECT` assignment row instead of drawing the old `X/B CANCEL` label
over it.  The editor still has the visual `CANCEL` button at the bottom and
B/X still cancel the editor when no picker keyboard is open.

The default preset now maps physical `Select` to `Shift`:

```ini
select=SHIFT
```

## 2026-05-30 computed-goto opcode dispatch

Added an optional GNU labels-as-values dispatch table to the main `exec86()`
opcode decoder in `r36sx_cpu.c`.  The existing `switch (opcode)` body remains
as the fallback implementation, but the normal R36SX build now jumps directly
to the opcode handler label through a 256-entry table before the switch.

This removes one large switch dispatch from the hot path without rewriting the
individual opcode handlers.  Prefix opcodes that are handled before the main
decoder, and unavailable 286/386 opcodes in this build, still route to the
default handler.

Build options:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
.\homebrew\pico_286\build_pico_286.ps1 -DisableComputedGoto
```

Both commands were tested.  The first command is the optimized default build;
the second keeps the old switch-based decoder for comparison or fallback.

## 2026-05-30 grouped configuration sections

Grouped all `pico_286.conf` options under INI section headers.  The parser
continues to accept keys by name, but the default template and
`r36sx_pico286_save_config()` now write `[cpu]`, `[boot]`, `[screenshot]`,
`[disk_cache]`, `[profiling]`, `[floppy_drives]`, and `[hard_drives]`
sections so no option remains at top level.

## 2026-05-30 configurable screenshot format

Added `screenshot_format` to `pico_286.conf`.  Supported values are `png` and
`bmp`; `png` remains the default.  The screenshot shortcut keeps the same
`Fn` + D-pad `Up` binding and chooses the filename extension from the
configured format.

## 2026-05-30 PNG screenshots

Changed the `Fn` + D-pad `Up` screenshot writer from uncompressed 24-bit BMP
to compressed PNG.  The R36SX MiniFB backend now writes PNG chunks directly and
uses zlib `compress2()` for the `IDAT` stream, avoiding a libpng dependency
while still producing standard `.png` files:

```text
/mnt/sdcard/MIPS_NATIVE/pico_286/screenshots/pico_286_YYYYMMDD_HHMMSS_NNN.png
```

The build links the target `libz.so.1.2.11` explicitly because the SDK sysroot
does not provide an unversioned `libz.so` linker symlink.  The original disk
image already ships compatible `libz.so.1` libraries.

## 2026-05-30 direct-present video path

Optimized the R36SX MiniFB present path for the normal no-menu case.
`mfb_update()` now sends the emulator `SCREEN` buffer directly to
`driver.so` when the on-screen keyboard, disk menu, and key preset editor are
not visible.  This removes the extra full-frame `SCREEN` -> `base_frame` copy
from ordinary DOS/game frames.

The red disk activity LED originally used a small save/restore rectangle in
direct mode: the LED was drawn into `SCREEN` for the
`video_driver_disp_frame()` call, then the original pixels were restored
immediately.  Small overlays later changed to use a stable output frame instead
of restoring `SCREEN` right after handing the frame pointer to `driver.so`;
then later changed again to delayed rectangle restore to avoid full-frame
copies.

## 2026-05-30 runtime profiling option

Added an optional Pico-286 profiling helper, compiled by default and controlled
at runtime through `pico_286.conf`:

```text
[profiling]
profiling_enabled=0
profiling_log_ms=5000
```

When enabled, it writes periodic summaries to `pico_286.log` independent of
the normal `DEBUG` build flag.  It covers the main hot paths: `exec86()`,
pending disk flush checks, `mfb_update()`, keyboard ticks, timer IRQ
generation, DSS/Sound Blaster/audio sample generation, audio writes, renderer
time, and soft reset.  Each line includes calls, units, total milliseconds,
average microseconds, per-unit microseconds, and max microseconds.

The build script also accepts `-DisableProfiling`, which sets
`R36SX_ENABLE_PROFILING=0` so profiling macros compile out as no-ops.

## 2026-05-30 disk image I/O cache

Split the host disk-image operations into `r36sx_host_disk_io.c/.h`. The BIOS
INT 13h layer now keeps CHS/DMA validation in `disks-win32.c.inl`, while the
new helper owns host `FILE*` reads/writes, per-image stdio buffering, and dirty
flush policy.

The default config now enables:

```text
[disk_cache]
disk_cache_buffer_kb=64
disk_cache_flush_sectors=4
disk_cache_flush_ms=2000
```

Contiguous sector transfers into ordinary DOS RAM use bulk `fread()`/`fwrite()`
directly against `RAM[]`. Writes flush after 4 dirty sectors, after 2 seconds
without another write, on INT 13h reset, before boot-sector reads, when an image
is closed, during soft reset, and on emulator exit.

## 2026-05-30 Fn+Up screenshots

Added a native screenshot shortcut to the R36SX MiniFB backend. Holding `Fn`
and pressing D-pad `Up` now captures the currently presented 640x480 RGB565
frame and writes it as a 24-bit BMP file under:

```text
/mnt/sdcard/MIPS_NATIVE/pico_286/screenshots/
```

Screenshots are named `pico_286_YYYYMMDD_HHMMSS_NNN.bmp`. If the SD-card
absolute path is unavailable, the backend falls back to a local `screenshots`
directory. The capture is handled as an Fn chord, so it does not toggle the
on-screen keyboard or send the Up arrow to DOS.

## 2026-05-30 native RGB565 video buffer

Converted the R36SX Pico-286 video path from a 32-bit intermediate screen
buffer to native RGB565.  `r36sx_linux-main.cpp` now declares `SCREEN` as a
`uint16_t[640 * 480]`, keeps RGB565 shadow palettes for CGA/TGA/VGA renderer
output, and writes 16-bit pixels directly.  `r36sx_minifb.c` now treats the
MiniFB source pointer as RGB565, copies rows directly when no overlay scaling is
needed, and blends RGB565 pixels when the on-screen keyboard compresses the DOS
image.  This removes the per-frame RGB888-to-RGB565 framebuffer conversion from
the active Pico-286 present path.

The remaining ARGB8888-to-RGB565 match found by the scan is in the older
Fake86 SDL shim (`homebrew/fake86/r36sx_sdl.c`).  That shim emulates SDL's
ARGB8888 texture API and should be changed separately with its SDL
LockTexture/UpdateTexture contract if Fake86 is revived.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_092\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 917,496 bytes
- SHA256: `BED9F7092FD1E03A169EB34A40BD1964FC6F9ED403F5E1DDADF67F0E0E2D6EDB`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_092/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_092/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 disk menu boot order row

Added a `BOOT ORDER` row to the Pico-286 disk image menu.  It displays
`A,C` or `C,A`; Left/Right or A/Y cycles between them.  `SAVE/APPLY` writes
canonical `boot_order=fdd0,hdd0` or `boot_order=hdd0,fdd0` to
`pico_286.conf`.  Existing `boot_order=rom` is preserved if the row is not
touched; touching the row switches to a normal A/C order.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_091\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 915,372 bytes
- SHA256: `F9CBF5F875428A33E568E07110E814597D13177C69C8CBA07099D0438D58D429`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_091/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_091/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 on-screen keyboard D-pad repeat

Added D-pad auto-repeat to the shared on-screen keyboard helper.  In normal
keyboard mode and in the key-preset picker, holding Left/Right/Up/Down now
moves the highlighted key once immediately, waits about 280 ms, then repeats
movement about every 85 ms while the direction remains held.  Only navigation
repeats; A/Start, B, X, Y, and Select keep their previous one-shot behavior.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_090\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 912,504 bytes
- SHA256: `5AB34A3F4B7C9DE260E990228549C66B55629D6039D0CF1E1C567B59153E8810`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_090/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_090/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 Fn+B soft reset

Added a native Pico-286 soft-reset shortcut.  Holding `Fn` and pressing `B`
now requests a reset of the emulated PC without exiting the native app.  The
input backend releases all virtual keys and closes overlays before the reset
request is applied.  The main emulation loop then resets the CPU, RAM/video
state, keyboard queue, PIC, PIT, PC speaker/Covox, Sound Blaster, SN76489,
OPL, and the host audio buffer before continuing.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_089\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 910,824 bytes
- SHA256: `BAE91FC64A41F8D4AC86E9DCBB89220D0D99695967643CE65EAB590B36B39F21`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_089/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_089/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 REP MOVS/STOS batching

Optimized the R36SX CPU core string move/store path.  `REP MOVSB`,
`REP MOVSW`, `REP STOSB`, and `REP STOSW` now execute up to 1024 elements per
decoded REP instruction instead of re-decoding the REP prefix and opcode for
every byte or word.  The batched path still uses the existing `getmem*()` and
`putmem*()` handlers, so RAM, VRAM, and mapped memory side effects keep their
current behavior.

The batching preserves direction flag movement, 16-bit `SI`/`DI` wraparound,
and partial progress through `CX`.  If the Trap Flag path is active, batching
falls back to one element so single-step behavior stays close to the previous
implementation.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The `zig objcopy --strip-all` step still reports `error: unimplemented`; the
script kept the working unstripped binary.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_088\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 908,356 bytes
- SHA256: `19C64013150F4A659BE965DCD8D12045E00CC30F7C3639E6FBDE33FD46137DF7`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_088/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 ticks thread 1 ms sleep

Increased `R36SX_TICKS_THREAD_SLEEP_US` in the R36SX Pico-286 Linux entrypoint
from `250u` to `1000u`.  The ticks thread still catches up timer, audio,
Sound Blaster, Disney Sound Source, cursor blink, and video frame events in
batches, but it now wakes the Linux scheduler about 1000 times per second
instead of up to 4000 times per second.

This should reduce scheduler overhead while keeping audio batching modest
at roughly 44 output samples per 1 ms wakeup.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The `zig objcopy --strip-all` step still reports `error: unimplemented`; the
script kept the working unstripped binary.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_087\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 902,332 bytes
- SHA256: `CF3AD6C1C68D5640F9C4EE2C59C62ECF85A1DB39001EFD7E005C4D596BDE89F0`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_087/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 HLT idle wake-on-IRQ

Implemented real `HLT` idle behavior in the R36SX CPU core.  Opcode `F4` now
sets a CPU halt state and returns from `exec86()` instead of continuing to burn
the rest of the host execution quantum.  At the start of later `exec86()`
calls, a pending unmasked PIC interrupt wakes the halted CPU when `IF=1`, then
the existing `nextintr()` / `intcall86()` path services the IRQ normally.

This should reduce host CPU use in DOS prompts, installers, menus, BIOS idle
loops, and other guest code that halts until timer or keyboard interrupts.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The `zig objcopy --strip-all` step still reports `error: unimplemented`; the
script kept the working unstripped binary.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_086\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 902,332 bytes
- SHA256: `3BE291DAC81BE5BA61F8FF7824C1870E8F301E9EFE07DA203F118069F8F2C88B`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_086/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 RGB565 video present cache

Optimized the R36SX MiniFB video path.  `renderer()` now marks a completed DOS
frame with `r36sx_mfb_mark_frame_ready()`.  `mfb_update()` keeps a converted
RGB565 base frame and only rebuilds it when a new renderer generation arrives
or when the keyboard layout changes.  Menus, the on-screen keyboard, and the
disk LED are drawn on a separate overlay frame copied from that base image.

When no overlay is active and no new DOS frame is ready, `mfb_update()` now
skips both the RGB888-to-RGB565 conversion and the `driver.so` frame submit.
The normal no-keyboard path also converts only the active DOS video height and
clears the remaining bottom rows as black instead of converting already-black
renderer rows one pixel at a time.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The `zig objcopy --strip-all` step still reports `error: unimplemented`; the
script kept the working unstripped binary.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_085\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 899,216 bytes
- SHA256: `F4D7FF18F098A744C640FC8B63395D05C6E78453FF7E22E43901153597985BF7`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_085/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 Sopwith CGA mode 04h renderer fix

Investigated `homebrew/pico_286/sopwith.img`.  The FAT12 root contains
`SW.EXE`, `SOPWTH.BAT`, and `README.TXT`; `SOPWTH.BAT` runs `SW.EXE` without
arguments.

`SW.EXE` uses a small BIOS video wrapper at file offset `0x66ac`:
`mov al,[bp+4]; xor ah,ah; int 10h`.  Its startup path at file offsets
`0x5d94..0x5da1` compares the BSS flag at `0x6bba` with `1`, then passes
`04h` when the flag is zero or `06h` when it is nonzero.  The runtime startup
clears the BSS range that contains `0x6bba`, and the bundled BAT file provides
no video override, so normal Sopwith startup selects BIOS video mode `04h`
(CGA 320x200 4-color graphics).  The alternate path is mode `06h` (CGA
640x200 2-color graphics).

The R36SX renderer for CGA modes `04h`, `05h`, and `06h` was still treating
`VIDEORAM` as a dense `uint8_t *`.  The emulator stores each emulated video
byte in the low byte of one `uint32_t VIDEORAM[]` slot, so that pointer cast
read padding bytes from the same slot and scrambled CGA graphics.  The CGA
renderer now indexes `VIDEORAM[]` by logical video byte and reads the low byte
of each slot.

Build command:

```powershell
powershell -ExecutionPolicy Bypass -File .\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The `zig objcopy --strip-all` step still reports `error: unimplemented`; the
script kept the working unstripped binary.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_084\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: `896604` bytes
- SHA256: `D1D5787DC9C83E8BBC1EC825B0AB623F0E6F5EB98801365DF8892EA4A187F874`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_084/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 EGA mode 0Fh monochrome renderer

Added renderer support for BIOS video mode `0Fh`, the standard EGA/VGA
640x350 monochrome graphics mode.  The port now draws it as a 640x350 active
image.  Because Pico-286 stores EGA/VGA memory as packed plane bytes in each
`VIDEORAM` word, the mono renderer treats a pixel as foreground if the bit is
set in any available plane; this keeps output visible for software that writes
through different EGA plane configurations.

`r36sx_pico286_video_active_height()` now reports 350 rows for mode `0Fh`, so
the on-screen keyboard compression uses the correct active DOS image height.

Reference notes:

- HelpPC lists `0Fh` as 640x350 monochrome graphics for EGA/VGA.
- PCjs / Norton Programmer's Guide likewise lists `0Fh` as 640x350 mono.

Commands run:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still reports `error: unimplemented`, so the build
keeps the unstripped executable.

Output binary:

- Path: `homebrew/pico_286/pico_286`
- Size: `896284` bytes
- SHA256: `C9280E6B8A3F8838D2C050AAE91C04D39E1784BFFBAE2DAAAC403088E7038600`
- Defender scan: found no threats

## 2026-05-29 MDA mode 07h text renderer

Fixed BIOS video mode `07h`.  It previously fell through into the Hercules
bitplane graphics renderer and did not behave like MDA-compatible 80x25
monochrome text.  The renderer now draws mode `07h` as 80 columns by 25 rows
with 8x14 cells, producing a 640x350 active image.  This intentionally drops
the ninth MDA character pixel so the 720-pixel-wide text layout fits the R36SX
640-pixel framebuffer without horizontal scaling.

The BIOS text helper now also switches its text memory base to the MDA
`B000:` region for mode `07h`; other text modes keep the CGA-compatible
`B800:` base.

Commands run:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still reports `error: unimplemented`, so the build
keeps the unstripped executable.

Output binary:

- Path: `homebrew/pico_286/pico_286`
- Size: `894948` bytes
- SHA256: `230E13863C3760CF975602A5AA774B8269F48E85F81D1E4FD8C32EA2E5A2DD19`
- Defender scan: found no threats

## 2026-05-29 clean object directory before build

Updated `build_pico_286.ps1` so every Pico-286 build starts from a clean
`homebrew/pico_286/obj` directory.  The script verifies the absolute object
directory path before removing it, then recreates it for fresh compiler output.

Commands run:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`zig objcopy --strip-all` still reports `error: unimplemented`, so the build
keeps the unstripped executable.  The clean rebuild produced the same binary
content as the previous Pico-286 build:

- Path: `homebrew/pico_286/pico_286`
- Size: `891968` bytes
- SHA256: `78498E29EE66FC29570D30CABA35699EAC46FC053DA5D1D981821FAC00589A94`
- Defender scan: found no threats

## 2026-05-29 active-height keyboard compression

Changed the Pico-286 MiniFB backend so the on-screen keyboard no longer
compresses the whole 640x480 framebuffer.  While the keyboard is visible,
`mfb_update()` now asks the renderer for the active output height of the
current emulated video mode and scales only that area into the 384-pixel DOS
viewport above the keyboard.

The current renderer reports:

- 400 rows for the normal DOS/CGA/Tandy/VGA modes handled by the existing
  `y < 400` renderer path, including text modes `0x02`, `0x03`, `0x20`, and
  `0x30`.
- 350 rows for EGA `0x10`.
- 348 rows for the Hercules `0x1e` path.

This avoids wasting vertical space on the black margin below the default
80x25 text-mode area.

Commands run:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
Copy-Item -Force -Path homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286
Copy-Item -Force -Path homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
Copy-Item -Force -Path homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_081\MIPS_NATIVE\pico_286\pico_286
Copy-Item -Force -Path homebrew\pico_286\EXE_README.md -Destination disk_image\MIPS_NATIVE\pico_286\README.md
Copy-Item -Force -Path homebrew\pico_286\EXE_README.md -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\README.md
Copy-Item -Force -Path homebrew\pico_286\EXE_README.md -Destination patches\disk_image_patch_081\MIPS_NATIVE\pico_286\README.md
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_081
```

`zig objcopy --strip-all` still reports `error: unimplemented`, so the build
keeps the unstripped executable.

Output binary:

- Path: `homebrew/pico_286/pico_286`
- Size: `891968` bytes
- SHA256: `78498E29EE66FC29570D30CABA35699EAC46FC053DA5D1D981821FAC00589A94`
- Defender scan: found no threats

## 2026-05-29 on-screen keyboard direct B/X keys

Updated the shared R36SX on-screen keyboard picker behavior so physical B and X
are direct keyboard shortcuts everywhere the on-screen keyboard is active.

- B returns `Backspace`.
- X returns `Escape`.

The normal DOS on-screen keyboard already sent those keys.  The preset editor's
picker keyboard now does the same instead of treating B/X as a picker cancel.
For preset-name editing, B deletes one character and X closes the picker through
the existing Escape handling.  For key-binding rows, B assigns Backspace and X
assigns Escape.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_080
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 891,276 bytes
- SHA256: `366C47D675782BAD84EC4F353DCF733CA79BB525F716FEE6A3369CE93396A28C`
- Defender scan: no threats.

## 2026-05-29 on-screen keyboard compact edge padding

Adjusted the shared R36SX on-screen keyboard layout after the previous
edge-to-edge change introduced large centered padding around the keys.

The panel is still flush with the left, right, and bottom screen edges, but the
header/status text is restored.  The key rows now use a one-pixel inner gap from
the panel border on the left, right, and bottom edges instead of the previous
computed vertical inset.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_079
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 891,076 bytes
- SHA256: `521FD0C4E9F1D518A79CEA6F72FD1AC4C4FE21362A3646C737F68466983C51F2`
- Defender scan: no threats.

## 2026-05-29 remaining FreeDOS package floppies

Downloaded the official FreeDOS 1.4 Floppy Edition archive again:

```powershell
Invoke-WebRequest -Uri "https://download.freedos.org/1.4/FD14-FloppyEdition.zip" -OutFile ".tmp\FD14-FloppyEdition.zip"
```

The archive contains:

- `144m/x86BOOT.img`
- `144m/x86DSK01.img`
- `144m/x86DSK02.img`
- `144m/x86DSK03.img`
- `144m/x86DSK04.img`
- `144m/x86DSK05.img`
- `144m/x86DSK06.img`

The project already had `FreeDOS1.img` through `FreeDOS3.img`, so the remaining
package floppies were copied as:

- `FreeDOS4.img`: `144m/x86DSK03.img`
- `FreeDOS5.img`: `144m/x86DSK04.img`
- `FreeDOS6.img`: `144m/x86DSK05.img`
- `FreeDOS7.img`: `144m/x86DSK06.img`

Copied into:

- `disk_image/MIPS_NATIVE/pico_286/`
- `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/`
- `patches/disk_image_patch_078/MIPS_NATIVE/pico_286/`

Scan commands:

```powershell
.\tools\scan-download.ps1 .\.tmp\FD14-FloppyEdition.zip
.\tools\scan-download.ps1 .\.tmp\FD14-FloppyEdition
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\FreeDOS4.img
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\FreeDOS5.img
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\FreeDOS6.img
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\FreeDOS7.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\FreeDOS4.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\FreeDOS5.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\FreeDOS6.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\FreeDOS7.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_078
```

Result: Microsoft Defender reported no threats.

## 2026-05-29 timing thread busy-loop reduction

Reviewed the Pico-286 hot loops after the emulator felt slow on the device.
The main CPU loop still intentionally calls `exec86()` once per host loop and
then lets `mfb_update()` enforce the configured `cpu_mhz` pacing.  The suspicious
busy loop was in `ticks_thread()`: it continuously polled `clock_gettime()` with
no sleep while also generating audio/timer/render ticks.

Changes:

- `ticks_thread()` now catches up missed timer/audio ticks in bounded batches.
- The thread sleeps for 250 us after each pass so the host CPU can run the
  `exec86()` thread instead of burning cycles on timer polling.
- `build_pico_286.ps1` now builds with `DEBUG=0` by default.  Pass `-DebugLog`
  to re-enable `pico_286.log` diagnostics.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_077\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 890,172 bytes
- SHA256: `3429FB3DEC4F85A11120F277180B70F84ABA39F212238F70BE94DDE6CD7AEBE5`
- Defender scan: no threats.

## 2026-05-29 held on-screen-keyboard press animation

Rebuilt Pico-286 after adding pressed-key animation to the shared R36SX
on-screen keyboard.  When a physical accept shortcut presses a virtual key, the
drawn key shifts down-right and darkens.  The pressed state now follows the
physical button's held bit and stays visible until that physical button is
released.

This affects both normal DOS keyboard mode and the preset editor key picker.
Direct shortcuts animate their matching visible keys:

- `B`: `BS`
- `X`: `ESC`
- `Y`: `ENT`
- `A` or `Start`: the highlighted virtual key

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_076\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 917,844 bytes
- SHA256: `570E55DE4A0357D392A30C418B6152F88DD4A70F76B137F24DB997E9935699A1`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_076/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_076/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 remappable Select preset key

Rebuilt Pico-286 after making physical `Select` a normal remappable key preset
entry.  The default preset maps `Select` to `Space`, and the preset editor now
shows `SELECT` in the left column bottom slot opposite `START`.  Missing keys
in older `keypresets.conf` presets are filled from current defaults before
explicit config values are applied, so old configs receive the new `Select =
Space` binding unless they add an explicit `select=...` line.

`Fn+Select` remains the disk image binding menu shortcut.  When the on-screen
keyboard or a settings menu is visible, that UI keeps handling Select according
to its own rules instead of passing it to DOS.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_075\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 914,632 bytes
- SHA256: `04E15547B6DEB47BB9CCC781572B0070F672174B6E9AA099AC76BA96A8CE561E`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `disk_image/MIPS_NATIVE/pico_286/keypresets.conf`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/keypresets.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_075/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_075/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_075/MIPS_NATIVE/pico_286/keypresets.conf`
  - `patches/disk_image_patch_075/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 preset-only cursor-key block

Rebuilt Pico-286 after splitting the shared on-screen keyboard cursor-key
block behavior.  The normal DOS on-screen keyboard now always hides the
right-side cursor-key block.  The key picker used inside the preset editor
enables the block explicitly, so cursor keys are still available when assigning
physical buttons.

The default `pico_286.conf` no longer contains `osk_cursor_keys`, and the disk
config save path no longer writes that legacy setting.  Existing configs may
still contain the old key; it is accepted for compatibility but has no effect.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_074\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 914,080 bytes
- SHA256: `5B1D9D8887C512FFF48C125B084CFEA6B05CC9F4F7E481E0D65D2804EEB07E7F`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_074/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_074/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_074/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 edge-to-edge on-screen keyboard panel

Rebuilt Pico-286 after changing the shared R36SX on-screen keyboard geometry.
The keyboard panel is now drawn flush with the left, right, and bottom screen
borders.  The old header/status text was removed from the panel, and the key
rows are vertically centered with compact equal inner padding around the key
area.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_073\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 921,312 bytes
- SHA256: `F818B656F70CD88212B16B4EC1B5F460489A9573966FC8102AD187336FC3C3C9`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `disk_image/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/README.md`
  - `patches/disk_image_patch_073/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_073/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_073/MIPS_NATIVE/pico_286/README.md`

## 2026-05-29 remove PSRAM payload from Linux executable

Rebuilt Pico-286 after changing the upstream RAM/EMS/XMS storage attributes.
The `.psram` section is needed for Pico/RP-style hardware builds, but in this
Linux/MIPS native port it made the executable store 7 MB of zero-filled
emulated memory.

The new `PICO286_PSRAM_ATTR` macro keeps `.psram` only when `PICO_ON_DEVICE`
is true.  In the Linux/MIPS host build, these arrays now become ordinary
zero-initialized storage:

- `RAM`
- `UMB`
- `HMA`
- `EMS`
- `XMS`

Size check:

- Before: about 8,114,624 bytes.
- After: 922,472 bytes.
- `.psram`: removed from the file.
- `.bss`: now contains the emulated memory and is about 8.7 MiB at runtime.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_072\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 922,472 bytes
- SHA256: `68CCFDD09C2230CD862A5BBEABD88277F9BCA10087F5F2F0F9F12B0217CA5913`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_072/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_072/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-29 settings menu button defaults

Rebuilt Pico-286 after normalizing button behavior in settings menus.

Current settings-menu controls:

- `A` or `Y`: accept/activate the selected row, cycle a disk image, or accept
  the highlighted on-screen key in picker mode,
- `B` or `X`: cancel the disk menu, key preset editor, or picker mode.

This affects the disk image binding menu, the key preset editor, and the
on-screen keyboard picker used by preset binding/name editing.  The normal DOS
on-screen keyboard keeps its existing direct shortcuts.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_070\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,114,624 bytes
- SHA256: `0CC16E9BBD854D14EAF7DC5AF7D8E684383F4087A3B2EDE8E14A4E0AB27D99F5`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_070/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_070/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-29 preset rename cursor

Rebuilt Pico-286 after improving the preset-name editor.  While editing a
preset name, the `RENAME PRESET:` line now draws a blinking underscore cursor
next to the current text.  The small built-in 5x7 font used by the preset
editor now includes an underscore glyph.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_069\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,114,908 bytes
- SHA256: `C98A6ABE633D9D22AC9E153D695EE6B059DE42065E753B1F651FCF07D6942485`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_069/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_069/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-29 Fn+X and long-Fn exit

Rebuilt Pico-286 after changing the application exit gesture.  Select+Start no
longer exits, so DOS programs and games can use that combination without
closing the emulator.

Current exit controls:

- holding Fn and pressing X exits back to TinyMC,
- holding Fn by itself for more than 3 seconds exits back to TinyMC.

Existing Fn chord controls remain unchanged:

- tapping and releasing Fn toggles the on-screen keyboard,
- holding Fn and pressing Select opens the disk menu,
- holding Fn and pressing Start opens the key preset editor.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_068\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,114,488 bytes
- SHA256: `6DD9DC4A8528C38EE909FDF9CF2F13A6E42890CBBF61AAAC89FEEA98DBC809AD`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_068/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_068/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-29 Fn chord disk menu

Rebuilt Pico-286 with a new Fn chord layer and a disk image binding menu.

Input changes:

- tapping and releasing Fn toggles the on-screen keyboard,
- holding Fn and pressing Select opens the disk menu,
- holding Fn and pressing Start opens the key preset editor,
- Select alone no longer opens the key preset editor,
- Select+Start still exits the app.

The disk menu scans `.img` files next to `pico_286.conf`, lets the user cycle
bindings for `FDD0`, `FDD1`, `HDD0`, and `HDD1`, and includes `SAVE/APPLY`,
`EXIT APP`, and `CANCEL` rows.  `SAVE/APPLY` updates `pico_286.conf` and calls
`insertdisk()` for the current emulator session.  Hard-disk changes may still
need an emulator restart because DOS can cache mounted drive state; the menu's
`EXIT APP` row is intended for that path.

The config layer now keeps writable in-memory values for disk image bindings
and can write the current config back to `pico_286.conf`.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_067\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,113,476 bytes
- SHA256: `FC94F00C0F93F611F6C52CDEA587C3DF8A7F685594ED82A773B8D3376E0FFFCD`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_067/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_067/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-29 optional on-screen cursor-key block

Rebuilt Pico-286 after adding an optional cursor-key cluster to the shared
on-screen keyboard module.  The cluster is drawn on the right side of the
keyboard in an inverted-T physical keyboard layout: Up above Left/Down/Right.
When enabled, the normal on-screen keys shrink from 44 to 36 pixels wide so the
full keyboard still fits in the existing 96-pixel panel.

The shared module defaults to no cursor block for compatibility.  Pico-286 now
enables it from `pico_286.conf`:

```ini
osk_cursor_keys=on
```

The option accepts `on`, `off`, `yes`, `no`, `true`, `false`, `1`, and `0`.

Checked local TTF coverage for arrow glyphs.  DejaVu Sans Mono, Hack,
JetBrains Mono NL, Liberation Mono, Noto Sans Mono, and Source Code Pro contain
`U+2190..U+2193`; Roboto Mono does not.  The runtime keyboard still uses its
small built-in 5x7 bitmap glyphs, so no new font dependency was added.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.  The remaining compiler warnings are the known upstream
network redirector pointer-sign warnings and one VGA palette sequencing
warning.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_066\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,076,964 bytes
- SHA256: `F8FA17D225EBF84BAE8AE5D1D7364FE1AD11B3D5D36002BE1DD8D9C67C6DFC4F`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_066/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_066/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-29 FAT16 hard disk images and disk read diagnostics

Investigated DOS `DIR` failing with `Cannot read` / retry / abort.  The local
`disk_image/MIPS_NATIVE/pico_286/hdd.img` and `hdd2.img` were still blank raw
images: sector 0 had no MBR, no BPB, and no `55 AA` signature.  With BIOS drive
`80h` attached to a blank image, DOS can see a disk device but fail when reading
the filesystem.

Added `tools/create_fat16_hdd.py` and generated both hard disk images as
readable FAT16 disks:

- disk size: 33,546,240 bytes
- CHS: `65,16,63`
- MBR primary partition: active FAT16 type `0x06`
- partition start: sector `63`
- partition size: `65457` sectors
- FAT16 VBR: `63` sectors per track, `16` heads, hidden sectors `63`
- root directory contains `README.TXT` for an immediate `DIR C:` check.

Also rebuilt Pico-286 with `INT 13h` diagnostics in
`r36sx_port/disks-win32.c.inl`.  Failed reads, writes, verifies, invalid CHS
requests, out-of-range transfers, and host file I/O failures are logged to
`pico_286.log` in debug builds.

Commands used:

```powershell
python .\tools\create_fat16_hdd.py --output .\disk_image\MIPS_NATIVE\pico_286\hdd.img --geometry 65,16,63 --label "R36SX HDD" --file README.TXT=.\homebrew\pico_286\dos_files\hdd\README.TXT
python .\tools\create_fat16_hdd.py --output .\disk_image\MIPS_NATIVE\pico_286\hdd2.img --geometry 65,16,63 --label "R36SX HDD2" --file README.TXT=.\homebrew\pico_286\dos_files\hdd\README.TXT
Copy-Item -LiteralPath .\disk_image\MIPS_NATIVE\pico_286\hdd.img -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hdd.img -Force
Copy-Item -LiteralPath .\disk_image\MIPS_NATIVE\pico_286\hdd2.img -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hdd2.img -Force
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

The `-TryStrip` step still reports Zig objcopy `unimplemented`, so the build
kept the unstripped executable.  Existing warnings are from the upstream
network redirector pointer-sign conversions and one old VGA palette expression.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_064\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\hdd.img
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\hdd2.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hdd.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\hdd2.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_064\MIPS_NATIVE\pico_286\hdd.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_064\MIPS_NATIVE\pico_286\hdd2.img
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,058,240 bytes
- SHA256: `43E4C5A227FE8E83F4A643F1546F6E9B51E79D509B78BA3E13C4B1C75CDC0332`
- `hdd.img` SHA256:
  `26953A16F571AB8452570E37E2C0688C0B60A2859E72B81D6E9EBA8D80379818`
- `hdd2.img` SHA256:
  `45A095789D0C5A4F8E0BB2717493874C761789AF199D602BF794DBAB12448C71`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/hdd.img`
  - `disk_image/MIPS_NATIVE/pico_286/hdd2.img`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hdd.img`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/hdd2.img`
  - `patches/disk_image_patch_064/MIPS_NATIVE/pico_286/*`

## 2026-05-29 boot order and HDD geometry config

Added two BIOS-like configuration controls to `pico_286.conf`:

```ini
boot_order=fdd0,hdd0
hdd0_geometry=65,16,63
hdd1_geometry=65,16,63
```

Behavior:

- `boot_order` accepts `fdd0`, `fdd1`, `hdd0`, and `hdd1` in comma/space
  separated order.  `boot_order=rom` disables the R36SX boot-sector loader and
  lets the embedded ROM BIOS boot path run.
- The R36SX `INT 19h` hook now attaches configured disks, probes boot sectors
  in `boot_order`, checks the `55 AA` signature, loads the selected sector to
  `0000:7C00`, sets `DL` to the selected BIOS drive, and jumps there.
- `hdd0_geometry` and `hdd1_geometry` accept CHS triples in
  `cylinders,heads,sectors` order.  Values are range checked and ignored if
  they describe a disk larger than the backing image.
- `INT 13h AH=15` now reports total sectors from active CHS geometry rather
  than raw file size, so geometry overrides are visible to DOS.

Commands used:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,037,084 bytes
- SHA256: `DB5654656F9C97D19557E63E38E46D8A5E4A604916C4F52092670C5698088B58`
- Defender scan: found no threats for the rebuilt binary and both copied
  binaries

## 2026-05-29 BIOS boot prompt mode

Checked whether Pico-286 can enter an interactive BIOS setup screen at startup.
The embedded ROM is `Turbo XT BIOS v3.1`, mapped at `0xFE000`, and it contains
boot/diagnostic strings such as `No ROM BASIC, booting from disk...` and
`Insert BOOT disk in A:`, but no full CMOS/BIOS setup utility.

Added a config boot mode instead:

```ini
boot_mode=normal
```

Supported values:

- `normal`: attach configured disks during BIOS `INT 19h` and boot DOS.
- `bios_prompt` (aliases: `bios`, `prompt`): leave disks detached at
  `INT 19h`, so the ROM BIOS stops at its boot prompt.

Commands used:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,016,928 bytes
- SHA256: `4AF76508FCF896130572E53E0D4B1A6E3BF5060FAB02817888CDFF17FE4194AD`
- Defender scan: found no threats for the rebuilt binary and both copied
  binaries

## 2026-05-29 configurable CPU speed

Checked the active R36SX Pico-286 main loop for a CPU speed binding.  The port
does not model a cycle-exact 80286 MHz clock.  Its practical CPU speed knob is
the execution quantum passed to `exec86()` once per millisecond-like host loop;
before this change it was hard-coded as `exec86(32768)`.

Changes:

- Added `cpu_mhz` parsing to `pico_286.conf`.
- `cpu_mhz=32.768` maps to `exec86(32768)`, preserving the previous behavior.
- Invalid values outside `0.100` to `250.000` MHz are ignored and the built-in
  fallback is used.
- Added the default `cpu_mhz=32.768` line to the homebrew, `disk_image`, and
  patch configs.

Commands used:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,010,412 bytes
- SHA256: `FE190E432D63957A91728F0E9BCEC7895BF5ECE7FC3D99291D0211E10BD84B43`
- Defender scan: found no threats for the rebuilt binary and both copied
  binaries

## 2026-05-29 BIOS hard disk registration

Added BIOS-visible hard disk presence reporting for DOS/FDISK.

Pico-286 does not have an interactive BIOS setup screen.  The hard disk
geometry is derived by the emulator when `hdd.img` is inserted: hard disks use
63 sectors, 16 heads, and the cylinder count is calculated from image size.
For the current 33,546,240-byte `hdd.img`, that is 65/16/63.

The previous build answered `INT 13h AH=08` with geometry, but did not update
the BIOS Data Area fixed-disk count at `0040:0075`.  Some DOS code checks that
byte, and some disk tools also ask `INT 13h AH=15` for the drive type.

Changes:

- Update BIOS Data Area byte `0040:0075` whenever a hard disk is inserted or
  ejected.
- Add `INT 13h AH=10` drive-ready and `AH=11` recalibrate success responses for
  inserted drives.
- Add `INT 13h AH=15` get-disk-type support: hard disks return type `0x03`
  and `CX:DX` total sectors, floppies return type `0x02`.

Commands used:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,006,884 bytes
- SHA256: `0737E66B6DB7C0165F3A1B22BBF3200678CEA8E7BDC339A827DA56392234ECBF`
- Defender scan: found no threats for the rebuilt binary and both copied
  binaries

## 2026-05-29 hard disk write flush fix

Investigated why FreeDOS could appear to format DOS `C:` successfully, but the
hard disk was not visible after rebooting inside Pico-286.  DOS `C:` is mounted
as BIOS drive `80h`, normalized to internal disk slot `2`, from `hdd0=hdd.img`
in `pico_286.conf`.

The disk layer had two persistence problems:

- `writedisk()` wrote sectors with `fwrite()` but did not flush the host file.
- Re-running BIOS `INT 19h` mounted the disk images again, but `ejectdisk()`
  only cleared the inserted flag; it did not `fflush()`/`fclose()` the old host
  `FILE *`.

This meant a format/write could remain buffered on the old handle while reboot
opened the same `hdd.img` through a new handle and saw stale contents.

Changes:

- `ejectdisk()` now flushes and closes the old image file before clearing the
  slot.
- Hard-disk/floppy counters now use the normalized internal slot number:
  slots `0`/`1` are floppy, slots `2`/`3` are hard disks.
- `writedisk()` now checks `fwrite()` result and calls `fflush()` after sector
  writes, returning BIOS write-fault status `0xCC` on failure.

Commands used:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,006,344 bytes
- SHA256: `451570BAC02DBADDF73AC3A9B2EB6CF96A9A31C1E2943ADC766C8A6A455F03EC`
- Defender scan: found no threats for the rebuilt binary and both copied
  binaries

## 2026-05-29 FreeDOS image rename

Renamed the local FreeDOS floppy images to make their role clearer:

- `fdd0.img` -> `FreeDOS1.img` (`144m/x86BOOT.img`, bootable FreeDOS floppy)
- `fdd1.img` -> `FreeDOS2.img` (`144m/x86DSK01.img`)
- `fdd2.img` -> `FreeDOS3.img` (`144m/x86DSK02.img`)

The current `pico_286.conf` keeps Sopwith mounted as DOS `B:`:

```ini
fdd0=FreeDOS1.img
fdd1=sopwith.img
hdd0=hdd.img
hdd1=hdd2.img
```

The binary fallback names in `r36sx_cpu.c` intentionally remain the legacy
`fdd0.img`/`fdd1.img`; the active renamed disks are selected through
`pico_286.conf`.

Commands used:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,005,860 bytes
- SHA256: `583587D4DFA6A0CD7D817370DBA8CDB4397957513818F6D454C30D9DC1F56BC5`
- Defender scan: found no threats for the rebuilt binary and both copied
  binaries
- Renamed FreeDOS image copies in both `disk_image` and
  `patches/disk_image_patch_pico_286` were also scanned; Defender reported no
  threats.

## 2026-05-29 source extraction build

Purpose:

Move R36SX Pico-286 source patches out of `build_pico_286.ps1`. The build
script had grown several `New-Patched-*` helpers that read upstream files,
performed string replacements, and wrote generated patched sources into `obj/`.
That made the real port changes hard to review and maintain.

Implementation:

- Added `homebrew/pico_286/r36sx_port/` as the explicit R36SX port source tree.
- Moved the generated patched files into that directory:
  - `r36sx_linux-main.cpp`
  - `r36sx_cpu.c`
  - `r36sx_ports.c`
  - `disks-win32.c.inl`
- Rewrote `build_pico_286.ps1` so it no longer reads upstream files and applies
  inline string patches during build.
- `build_pico_286.ps1` now compiles the upstream source tree plus the explicit
  `r36sx_port` files; `obj/` is again only a compiler output directory.

Build command from repository root:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Verification:

```text
Build succeeded.
Output: homebrew\pico_286\pico_286
Size: 7936004 bytes
SHA256: CB9551333236CBEDEC8A173E212459D95B055A6FABAB6BC9DEC74BC1EF3A59DA
Defender scan homebrew\pico_286\pico_286: found no threats
Defender scan disk_image\MIPS_NATIVE\pico_286\pico_286: found no threats
Defender scan patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286:
found no threats
```

The warnings are the same kind of upstream/port warnings as previous builds:
unused variables in `fpu.c`, unknown `#pragma GCC optimize`, pointer-sign
warnings in `network-redirector.c.inl`, and audio inline linkage warnings.

## 2026-05-28

- Reused the already downloaded `internet_sources/pico-286` checkout at commit
  `2ba88bf` (`MIDI: add per-instrument ADSR envelope with GM program table`).
- Scanned the downloaded source mirror:

```powershell
.\tools\scan-download.ps1 .\internet_sources\pico-286
```

Result: Microsoft Defender reported no threats.

- Checked upstream structure and confirmed the useful target is the Linux/host
  build path, not the RP2040/RP2350 Pico firmware path.
- Verified the project license is MIT.
- Verified the local MIPS sysroot has `libstdc++.so`, `libgcc_s.so`, and GCC
  6.3.0 C++ headers under `tools/mipsel-buildroot-linux-gnu_sdk-buildroot`.
- Added:
  - `r36sx_minifb.c`: driver.so framebuffer and input backend for upstream
    `MiniFB.h`.
  - `r36sx_linux_audio.c`: driver.so audio backend for upstream
    `linux-audio.h`.
  - `build_pico_286.ps1`: Zig-based MIPS cross-build script.

Initial build command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

The first script revision used `-fno-pic` with `zig cc`; Zig rejected the
selected Linux target as requiring position-independent code.  The build script
was changed to emit PIC objects and to throw on any nonzero native tool exit
code, so failed compiles/links can no longer fall through to the final message.

The next build showed that upstream mixes `#if PICO_ON_DEVICE` with
`#ifdef PICO_ON_DEVICE`.  Defining `PICO_ON_DEVICE=0` still enabled the
`#ifdef` branch and pulled in `psram_spi.h`, so the script now leaves
`PICO_ON_DEVICE` undefined for the host/Linux path.

The following compile reached `network-redirector.c.inl` and strict Clang C17
diagnostics.  Added `r36sx_pico286_compat.h` as a forced include for POSIX file
operation prototypes and no-op Pico PSRAM/swap helper stubs.  Those helper
names remain in parsed dead branches of the host build, while actual host EMS
storage uses the upstream `EMS[]` array because `butter_psram_size` is `1`.

The next compile reached `findfirst/findfirst.c`; added `_GNU_SOURCE` and
`_DEFAULT_SOURCE` before system headers in the forced include so glibc exposes
`strdup`, `realpath`, `readdir_r`, `fstatat`, and `dirfd` prototypes.

The next C++ compile reached `slot_render.cpp` and exposed missing upstream
`EMU8950_*` compile definitions.  Mirrored the common OPL2 definitions from
upstream `CMakeLists.txt` so `slot_render.h` and `slot_render.cpp` agree on the
optimized `SLOT_RENDER` layout.

The next C compile reached `emu8950.c` and needed upstream's `-fms-extensions`
flag.  `emu8950.h` embeds `struct SLOT_RENDER;` as an anonymous member in
`OPL_SLOT`, which Clang only accepts with that compatibility extension.

The next C++ compile reached `linux-main.cpp`, whose renderer uses C-style
implicit conversions from `uint32_t *VIDEORAM` to `uint8_t *`.  Added
`-fpermissive` to match the upstream host build's permissive C++ expectations.

Clang still rejects those pointer conversions even with `-fpermissive`, so the
build script now generates `homebrew/pico_286/obj/r36sx_linux-main.cpp` from the
upstream file and mechanically casts `VIDEORAM` to `uint8_t *` in renderer
pointer arithmetic.  The upstream checkout remains untouched.

TinyMC launches native programs after `chdir()` into the selected file's
directory.  The upstream Linux `cpu.c` host path inserts disk images as
`../fdd0.img`, `../fdd1.img`, `../hdd.img`, and `../hdd2.img`, which would point
to `/mnt/sdcard/MIPS_NATIVE/` instead of the app folder.  The build script now
generates `obj/r36sx_cpu.c` with those paths changed to local `fdd0.img`,
`fdd1.img`, `hdd.img`, and `hdd2.img`.

The first successful link produced `homebrew/pico_286/pico_286` as a 32-bit
little-endian MIPS ELF executable.  Raw size before stripping was 7,876,176
bytes.  Dynamic strings show dependencies on `/lib/ld.so.1`, `libc.so.6`,
`libdl.so.2`, `libgcc_s.so.1`, `libm.so.6`, `libpthread.so.0`, and
`libstdc++.so.6`.  Added `zig objcopy --strip-all` to the build script.

`zig objcopy --strip-all` then failed with `error: unimplemented` for this MIPS
ELF.  The strip step is now behind an explicit `-TryStrip` switch, so normal
builds finish cleanly and keep the unstripped executable.

Final clean build command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,876,196 bytes after the local disk-path build patch
- ELF header bytes: `7f 45 4c 46 01 01 01 00 ... 02 00 08 00`, meaning ELF32
  little-endian executable for MIPS.
- Dynamic dependencies found by binary string scan: `/lib/ld.so.1`,
  `libc.so.6`, `libdl.so.2`, `libgcc_s.so.1`, `libm.so.6`,
  `libpthread.so.0`, `libstdc++.so.6`.
- Binary string checks confirm local disk image names `fdd0.img`, `fdd1.img`,
  `hdd.img`, and `hdd2.img`, with no `../` disk paths left.
- Binary string checks also confirm `driver.so`, `cube_ioctl`,
  `video_driver_disp_frame`, and `sound_driver_playframe`.

## 2026-05-28 debug logging build

Device test result: the first `pico_286` build returned to TinyMC/shell without
showing enough information in `tiny_mc.log`.

Added DEBUG logging to the R36SX port layer and rebuilt with:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

The build script now passes:

```text
-DDEBUG=1
```

The application writes its own log to:

```text
/mnt/sdcard/MIPS_NATIVE/pico_286/pico_286.log
```

If that path cannot be opened, it falls back to:

```text
/mnt/sdcard/pico_286.log
```

New log coverage:

- early `main()` start and normal cleanup;
- fatal signals: `SIGSEGV`, `SIGBUS`, `SIGILL`, `SIGABRT`;
- MiniFB/driver.so path loading and resolved display symbols;
- framebuffer initialization return code;
- `/tmp/joy_key` shared-memory address returned by `cube_ioctl`;
- raw key state changes and Select+Start exit;
- audio `driver.so` loading, bind/start/close, and early write failures;
- upstream `printf`/`printf_` output line capture through `_putchar`;
- int 19h disk image attach results for `fdd0.img`, `fdd1.img`, `hdd.img`,
  and `hdd2.img`.

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,893,192 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 key preset editor physical layout

Rebuilt Pico-286 after changing the key preset editor from an automatic
half-list split to an explicit physical console layout:

- left column: d-pad, `L`, `L2`, and static `SELECT CANCEL` at the bottom,
- right column: `X`, `Y`, `A`, `B`, `R`, `R2`, and `START` at the bottom.

The saved `keypresets.conf` keys are unchanged.  `Select` remains a service
button for opening/canceling the preset editor instead of becoming a remappable
DOS key.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

`-TryStrip` again reported Zig objcopy `unimplemented`, so the unstripped
executable was kept.

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_065\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,061,088 bytes
- SHA256: `7770B1BD818DA27E1E4F7B924ACABC95B193509314341B24B6CC769F690D78C9`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_065/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 key preset editor draft UI

Rebuilt Pico-286 after reworking the Select key preset editor:

- the physical button binding list is now split into two columns so it stays
  inside the outer frame;
- opening the editor starts a draft session, and changes are written only by
  selecting the visual `OK` button;
- `Cancel` or `Select` closes the editor without saving the draft;
- the preset name can be edited with the shared on-screen keyboard picker;
- pressing A/Start on a button binding row opens the same on-screen keyboard as
  a key picker instead of cycling through a hardcoded list.

Build command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1 -TryStrip
```

The `-TryStrip` step still reports Zig objcopy `unimplemented`, so the build
kept the unstripped executable.

Copy commands:

```powershell
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\pico_286 -Destination patches\disk_image_patch_063\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath homebrew\pico_286\keypresets.conf -Destination patches\disk_image_patch_063\MIPS_NATIVE\pico_286\keypresets.conf -Force
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_063\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,054,724 bytes
- SHA256: `598071628DA6ECA5B608625CB636AEF76977BB5C59D50039B4E93BB37FC2E4E1`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_063/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 Sopwith DOS game floppy

Downloaded Sopwith (The Author's Edition) from DOS Games Archive as a small
286-compatible DOS game candidate.  The selected package is listed by DOS Games
Archive as `Freeware (installed)`, `MS-DOS`, 42 kB, and the page description
states that the author's edition was released under the GNU GPL with source
available separately.

Commands used:

```powershell
New-Item -ItemType Directory -Force -Path .\internet_sources\sopwith_ae
Invoke-WebRequest -Uri 'https://www.dosgamesarchive.com/file.php?id=2395' -OutFile .\internet_sources\sopwith_ae\swae-box.zip
.\tools\scan-download.ps1 .\internet_sources\sopwith_ae\swae-box.zip
Expand-Archive -LiteralPath .\internet_sources\sopwith_ae\swae-box.zip -DestinationPath .\internet_sources\sopwith_ae\swae-box -Force
.\tools\scan-download.ps1 .\internet_sources\sopwith_ae\swae-box
python .\tools\create_fat12_floppy.py --output .\homebrew\pico_286\sopwith.img --label SOPWITH --file SW.EXE=.\internet_sources\sopwith_ae\swae-box\sopwith\sw.exe --file SOPWTH.BAT=.\homebrew\pico_286\dos_games\sopwith\SOPWTH.BAT --file README.TXT=.\homebrew\pico_286\dos_games\sopwith\README.TXT
Copy-Item -LiteralPath .\homebrew\pico_286\sopwith.img -Destination .\disk_image\MIPS_NATIVE\pico_286\sopwith.img -Force
Copy-Item -LiteralPath .\homebrew\pico_286\sopwith.img -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\sopwith.img -Force
.\tools\scan-download.ps1 .\homebrew\pico_286\sopwith.img
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\sopwith.img
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\sopwith.img
```

Result:

- Downloaded ZIP: `internet_sources/sopwith_ae/swae-box.zip`
- ZIP SHA256: `689BC2B80BFE9A7079F94C7A550BA2E0D7FA1842DC4F9C6BCED225A7424BAFBA`
- New image: `homebrew/pico_286/sopwith.img`
- Image size: 1,474,560 bytes
- Image SHA256: `14D8A70F3288DA8B0A9AAF4577F2BCA84E89E35D614F1FAA913EA6490ED8ACB2`
- FAT12 root entries: `SW.EXE`, `SOPWTH.BAT`, `README.TXT`
- Defender scan: found no threats for the ZIP, extracted folder, and all three
  `sopwith.img` copies
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/sopwith.img`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/sopwith.img`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`

`pico_286.conf` now maps `fdd1=sopwith.img`, so after FreeDOS boots from
`A:`, the game floppy is available as DOS drive `B:`.

## 2026-05-29 key preset editor

Added `keypresets.conf` and a full-screen key preset editor to the Pico-286
MiniFB backend.  While DOS is running and the on-screen keyboard is hidden,
Select opens or closes the editor.  D-pad chooses a row, Left/Right or A/Start
changes a binding, B cycles backward, Y clears a binding, and the `ADD NEW
PRESET` row creates a copy of the active preset with an automatic name.

The default preset matches the previous direct mapping:

```ini
active=Default

[preset Default]
up=UP
down=DOWN
left=LEFT
right=RIGHT
a=ENTER
b=ESC
y=CTRL
x=SPACE
start=ENTER
l=ALT
l2=F1
r=SHIFT
r2=F2
```

Build command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Copy commands:

```powershell
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 8,005,860 bytes
- SHA256: `583587D4DFA6A0CD7D817370DBA8CDB4397957513818F6D454C30D9DC1F56BC5`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/keypresets.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/keypresets.conf`

## 2026-05-29 keyboard FIFO size reduction

Reduced the emulated keyboard controller FIFO from 32 scancode bytes to 8.
Eight bytes are enough for the current input path: a normal key produces a
make/break pair, and a key with a latched modifier still fits comfortably.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,940,104 bytes
- SHA256: `4EB23B444826C36A60B734F4F66FEB58676DED6FF0FD9676FBE7D77F4EAD01B9`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 on-screen keyboard X Escape binding

The shared on-screen keyboard module was rebuilt into Pico-286 after changing
the physical `X` button behavior while the keyboard is visible.  `X` now sends
Escape immediately instead of toggling Shift.  Shift remains available through
the on-screen `SHF` key.

Build command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Copy commands:

```powershell
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,965,676 bytes
- SHA256: `91D85743E2A32C304407E8BFA1B1D92F732C2FA024F6E73CD4F9DE82C4B66048`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 keyboard scancode pacing

The emulated keyboard controller now waits 1 ms before making each queued
scancode byte available through port `0x60`.  This approximates PS/2 keyboard
wire timing: one device-to-host byte is an 11-bit frame, and a 10-16.7 kHz
clock gives about 660-1100 us per scancode byte.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,942,728 bytes
- SHA256: `7DF7757CB0A685ACF8BB5C09F9EAC292D6AD737AA0342CF67DB93F208144F9D3`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 reusable on-screen keyboard module

The Pico-286 binary was rebuilt after moving the joystick-controlled on-screen
keyboard implementation into the reusable shared module
`homebrew/common/r36sx_screen_keyboard.*`.  The device-facing keyboard behavior
should remain the same; Pico-286 now uses the shared module through a small
callback adapter.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,948,928 bytes
- SHA256: `1C1BC7F76802DB1B2974704AB0B73E13473A5A335B83280BB73DE1A4C07E85B3`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 on-screen keyboard face-button remap

The Pico-286 binary was rebuilt after changing the shared on-screen keyboard
bindings.  While the keyboard is visible, `B` now sends Backspace immediately
and `Y` now sends Enter immediately.  `Select` closes the keyboard, and the
on-screen `CLOSE` key remains available.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,949,544 bytes
- SHA256: `B5A395D7A8CEDA18537659AC27339D950BD9F1E98C48061E6893073AD87BAE79`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 disk image config

Added `pico_286.conf` so the native build no longer has to hard-code all disk
image filenames in `r36sx_cpu.c`.  The config lives next to the executable and
maps `fdd0`, `fdd1`, `hdd0`, and `hdd1` to BIOS drives `00h`, `01h`, `80h`,
and `81h`.  Relative paths are resolved from the directory that contains
`pico_286.conf`.

Default config:

```ini
fdd0=fdd0.img
fdd1=fdd1.img
hdd0=hdd.img
hdd1=hdd2.img
```

Empty values disable a drive.  If the config is missing, the build falls back
to the same four filenames.

Build command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Copy commands:

```powershell
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\disk_image\MIPS_NATIVE\pico_286\pico_286 -Force
Copy-Item -LiteralPath .\homebrew\pico_286\pico_286 -Destination .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286 -Force
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,965,128 bytes
- SHA256: `A63CD65C36BE12E56E59EFF677F5C298DE6BD701993DC6EBC0E004D5A1151623`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `disk_image/MIPS_NATIVE/pico_286/pico_286.conf`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286.conf`

## 2026-05-28 device log follow-up build

Device log received from `/mnt/sdcard/MIPS_NATIVE/pico_286/pico_286.log`:

```text
main: pthread_create sound=0 ticks=0
main: fatal signal 11
```

That means `driver.so` video, joypad shared memory, OPL allocation, emulator
reset, and `driver.so` audio initialization all completed.  The crash happens
immediately after the sound and timer threads start, before the previous build
could prove whether the first `exec86()` or one of the helper threads caused
the segmentation fault.

Changes in this build:

- Added early logs at the start of `sound_thread()` and `ticks_thread()`.
- Added first-iteration logs before and after `exec86()` and `mfb_update()`.
- Added first audio-buffer write logs from `sound_thread()`.
- Added `-fno-strict-aliasing` to reduce risk from upstream host pointer casts.
- Added generated `obj/r36sx_ports.c`, replacing `get_sound_sample()` so OPL
  audio renders into an `int32_t` temporary and is clamped into the `int16_t`
  stereo buffer.  The upstream host code casts `int16_t *` to `int32_t *`,
  which is fragile on MIPS.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,894,916 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

Next device test expectation: if it still crashes, the log should now show
whether the last successful point was `ticks_thread`, `sound_thread`, first
`exec86()`, or first `mfb_update()`.

## 2026-05-28 memory backend fix

Device log after the follow-up build:

```text
main: pthread_create sound=0 ticks=0
main: before exec loop=0 videomode=0x3
main: fatal signal 11
```

This narrowed the crash to the first `exec86()` call.  Inspecting upstream
entrypoints showed the cause: `win32-main.cpp` and `pico-main.c` initialize the
memory backend function pointers before `reset86()`:

```c
write86 = write86_ob;
writew86 = writew86_ob;
writedw86 = writedw86_ob;
read86 = read86_ob;
readw86 = readw86_ob;
readdw86 = readdw86_ob;
```

The Linux entrypoint we reuse did not do that, leaving `read86` and friends as
null pointers.  The first BIOS opcode fetch inside `exec86()` then jumped
through `read86 == NULL` and produced `SIGSEGV`.

Fix:

- Patch generated `obj/r36sx_linux-main.cpp` to initialize the same host memory
  backend pointers before clearing the screen and calling `reset86()`.
- Add a log line showing the resolved `read86` and `write86` pointer values.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,895,136 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 disk activity LED

Added a visible disk activity indicator for hardware testing:

- `r36sx_minifb.c` exports `r36sx_pico286_disk_activity()`.
- The build now writes a patched `obj/disks-win32.c.inl` next to
  `obj/r36sx_cpu.c`, so the `#include "disks-win32.c.inl"` in generated CPU
  code resolves to the local copy.
- The patched disk backend calls `r36sx_pico286_disk_activity()` for sector
  reads and writes.
- `mfb_update()` draws a blinking red circle in the lower-right corner for
  about 350 ms after disk activity.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,897,020 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 BIOS video mode aliases

Device test with the FreeDOS disk images showed text in the debug area:

```text
unsupported video mode 30
unsupported video mode 20
```

The renderer prints video mode numbers as hexadecimal, so these are BIOS modes
`0x30` and `0x20`.  The local build patch now aliases both modes to the normal
80x25 text renderer (`0x03`), which draws B800-style text memory into the
640x480 framebuffer.  This should remove the unsupported-mode spam and make the
DOS boot text visible while keeping the existing debug area below the main
400-line text output.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,896,908 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 FreeDOS disk images

Device test reached the BIOS disk attach stage and reported missing disk image
files:

```text
disk error: cannot open disk file fdd0.img for drive 00h
disk error: cannot open disk file fdd1.img for drive 01h
disk error: cannot open disk file hdd.img for drive 02h
disk error: cannot open disk file fdd2.img for drive 03h
```

Downloaded the official FreeDOS 1.4 Floppy Edition archive:

```powershell
Invoke-WebRequest -Uri "https://download.freedos.org/1.4/FD14-FloppyEdition.zip" -OutFile ".tmp\FD14-FloppyEdition.zip"
```

Scanned the downloaded archive and the extracted files:

```powershell
.\tools\scan-download.ps1 .\.tmp\FD14-FloppyEdition.zip
Expand-Archive -Path .\.tmp\FD14-FloppyEdition.zip -DestinationPath .\.tmp\FD14-FloppyEdition -Force
.\tools\scan-download.ps1 .\.tmp\FD14-FloppyEdition
```

Result: Microsoft Defender reported no threats.

Created and copied these images into both `disk_image/MIPS_NATIVE/pico_286/`
and `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/`:

- `fdd0.img`: copied from FreeDOS `144m/x86BOOT.img`, 1,474,560 bytes.
- `fdd1.img`: copied from FreeDOS `144m/x86DSK01.img`, 1,474,560 bytes.
- `fdd2.img`: copied from FreeDOS `144m/x86DSK02.img`, 1,474,560 bytes.
- `hdd.img`: blank raw image, 33,546,240 bytes.
- `hdd2.img`: blank raw image, 33,546,240 bytes.

The blank hard disk size is exactly `65 * 16 * 63 * 512` bytes, matching the
host disk geometry Pico-286 calculates for hard disk images.  The copied
`fdd0.img` boot sector ends with `55 AA`.

Scanned the final image directories:

```powershell
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286
```

Result: Microsoft Defender reported no threats.

## 2026-05-28 screen text diagnostics

Added debug logging for text written into Pico-286's emulated screen area.
The logger runs from the renderer and emits rows only when the visible text
contents change, with a per-view suppression limit to avoid filling the SD card.

The log now includes these diagnostic views:

- `screen_text:logical-b800`: logical B800-style `VIDEORAM` cells.
- `screen_text:renderer-byte-view`: the byte view used by the current renderer.
- `screen_text:logical-small-text`: logical cells for small text modes
  `0x77`/`0x78`.
- `screen_text:renderer-byte-small-text`: renderer byte view for small text
  modes `0x77`/`0x78`.

This should show whether BIOS messages such as the boot prompt are present in
logical video memory even when the current renderer does not display them.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,904,292 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 BIOS INT 10h text services

Added missing text-mode BIOS services to the patched CPU source so BIOS and DOS
boot screens can print through standard `INT 10h` calls instead of relying only
on direct video-memory writes.

Implemented services:

- `AH=01h`: set cursor shape.
- `AH=02h`: set cursor position.
- `AH=03h`: read cursor position and shape.
- `AH=06h` / `AH=07h`: scroll or clear text window.
- `AH=08h`: read character and attribute at cursor.
- `AH=09h` / `AH=0Ah`: write character with/without explicit attribute.
- `AH=0Eh`: teletype output with CR/LF/backspace/tab handling.
- `AH=0Fh`: read video mode, columns, and active page.
- `AH=13h`: write string from `ES:BP`.
- normal `AH=05h`: active page selection.

Also corrected the text-mode renderer so 40/80-column modes read characters
and attributes from logical `VIDEORAM` cells, matching upstream Win32 renderer
semantics.  The previous byte-pointer cast could read from the wrong layout and
hide text that was present in emulated video memory.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,917,604 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 disable on-screen debug overlay

Disabled the renderer path that drew `DEBUG_VRAM` into the bottom 80 pixels of
the 640x480 framebuffer.  The debug messages are still collected in
`pico_286.log`; only the on-screen overlay is removed.  The bottom area is now
filled with black when the emulated mode itself uses only the top 400 lines.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,916,620 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 disable screen text log dumps

Disabled the `screen_text:*` diagnostics that copied changed text rows from the
emulated screen area into `pico_286.log`.  General runtime logging remains
enabled, but the emulator no longer mirrors BIOS/DOS screen contents into the
log file.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,909,160 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-28 DOS boot confirmed

Device testing confirmed that DOS boots successfully from the included FreeDOS
floppy image.  This confirms the current Pico-286 R36SX port has a working
startup path through:

- `driver.so` video/input/audio host integration;
- initialized `read86`/`write86` memory backend pointers before `reset86()`;
- local `fdd0.img`/`fdd1.img`/`hdd.img` disk image paths;
- BIOS video mode aliases for `0x20` and `0x30`;
- added `INT 10h` text services for BIOS/DOS text output;
- corrected logical `VIDEORAM` text renderer layout.

The on-screen debug overlay and `screen_text:*` log dumps remained disabled in
the confirmed booting build.

## 2026-05-28 joystick on-screen keyboard

Added a joystick-controlled on-screen keyboard to the R36SX MiniFB backend.
Fn now toggles the keyboard instead of sending F3 directly; F3 remains available
from the keyboard's F-key row.

Controls:

- D-pad moves the highlighted key.
- A or Start types the highlighted key.
- B or Select closes the keyboard.
- X toggles Shift.
- Y sends Backspace.
- Select+Start still exits Pico-286 back to TinyMC.

The keyboard draws over the bottom of the framebuffer after each DOS frame.  It
sends key events through the existing `HandleInput()` path, so DOS sees normal
PC keyboard scancodes.  The build script also adds missing host keycode
translations for Delete and DOS punctuation used by the keyboard: `:`, `\`,
apostrophe, comma, period, slash, minus, and equals.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,933,564 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 compact on-screen keyboard layout

Adjusted the joystick keyboard so it stays on the bottom of the screen and uses
only 96 vertical pixels, roughly 20% of the 640x480 framebuffer.  Fn still
toggles the keyboard.

When the keyboard is visible, the DOS framebuffer is vertically compressed into
the remaining 384-pixel area above it instead of being overdrawn by the
keyboard.  The compression uses a halftone-style area filter, blending the
overlapping source rows rather than dropping rows.  The disk activity LED is
also moved to the lower-right corner of the compressed DOS area while the
keyboard is open.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,935,924 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 vendor pico-286 source tree

Moved the upstream Pico-286 source snapshot into
`homebrew/pico_286/pico-286` so the port can build from sources kept next to
the R36SX wrapper code.  The copied tree excludes the upstream `.git`
directory and `.gitignore`; it is a plain source snapshot, not a nested
repository.  The old ignored clone at `internet_sources/pico-286` was removed
after the new tree built successfully.

The source snapshot contains 165 files, about 3.9 MB total.  The copied tree
also excludes upstream `tools/mapdrive.com`, because that is a generated DOS
binary; `tools/mapdrive.asm` remains as source.  The build script now resolves
`$PicoRoot` from `homebrew/pico_286/pico-286` instead of the old ignored
`internet_sources/pico-286` mirror.

Scanned the vendored source snapshot:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico-286
```

Result: Microsoft Defender reported no threats.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,935,964 bytes
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 delayed on-screen keyboard key release

Fixed the Pico-286 on-screen keyboard event timing.  The previous implementation
sent key-down and key-up back-to-back inside one input poll, which could let the
emulated keyboard controller overwrite the make code with the break code before
DOS had a chance to read it.

The on-screen keyboard now sends the make code immediately, keeps the key and
any selected modifiers held for about 80 ms, and releases them on a later poll.
The backend logs `minifb: osk key down ...` and `minifb: osk key up ...` events
to `MIPS_NATIVE/pico_286/pico_286.log` for device debugging.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,938,128 bytes
- SHA256: `51D01BF7DC78EC2C38E9428C7C42FDE3E0FDDAF42538D3984C8E488001B79E99`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 on-screen keyboard face-button remap

Updated the shared on-screen keyboard physical button bindings:

- `B` now sends Backspace immediately.
- `Y` now sends Enter immediately.
- `Select` closes the keyboard.
- The on-screen `CLOSE` key is still available.

Previously `Y` sent Backspace and `B` closed the keyboard.  Pico-286 was
rebuilt against the updated shared module and the on-screen keyboard hint text
was updated accordingly.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,949,544 bytes
- SHA256: `B5A395D7A8CEDA18537659AC27339D950BD9F1E98C48061E6893073AD87BAE79`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 reusable on-screen keyboard module

Moved the joystick-controlled on-screen keyboard out of Pico-286's MiniFB
backend into reusable shared files:

- `homebrew/common/r36sx_screen_keyboard.h`
- `homebrew/common/r36sx_screen_keyboard.c`
- `homebrew/common/README.md`

The module owns keyboard state, button navigation, layout, and RGB565 drawing.
Pico-286 now supplies a small adapter callback that maps emitted key-down/key-up
events to its existing `HandleInput()` path, where they become PC scancodes for
the keyboard-controller FIFO.

The Pico-286 build script now compiles `homebrew/common/r36sx_screen_keyboard.c`
as a normal source file.  Device-facing behavior should stay the same; the
keyboard can now be reused by other native projects without copying the old
MiniFB-local implementation.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,948,928 bytes
- SHA256: `1C1BC7F76802DB1B2974704AB0B73E13473A5A335B83280BB73DE1A4C07E85B3`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 keyboard scancode pacing

Added 1 ms pacing between scancode bytes becoming available in the emulated
keyboard controller output buffer.  Internet references agree that PS/2
device-to-host transfers use an 11-bit frame: start bit, 8 data bits,
odd-parity bit, and stop bit.  The device clock is typically 10-16.7 kHz, so
one scancode byte takes roughly 660-1100 us to transmit.

References checked:

- [The PS/2 Mouse/Keyboard Protocol](https://www-ug.eecg.toronto.edu/msl/nios_devices/datasheets/PS2%20Protocol.htm)
- [AT Keyboard/Mouse protocol - Hardware Book](https://www.hardwarebook.info/AT_Keyboard-Mouse_protocol)
- [How Fast Is a PS/2 Keyboard? - OS/2 Museum](https://www.os2museum.com/wp/how-fast-is-a-ps-2-keyboard/)

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,942,728 bytes
- SHA256: `7DF7757CB0A685ACF8BB5C09F9EAC292D6AD737AA0342CF67DB93F208144F9D3`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 keyboard FIFO size reduction

Reduced the emulated keyboard controller FIFO from 32 scancode bytes to 8.
Eight bytes are enough for the current input path: a normal key produces a
make/break pair, and a key with a latched modifier still fits comfortably.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,940,104 bytes
- SHA256: `4EB23B444826C36A60B734F4F66FEB58676DED6FF0FD9676FBE7D77F4EAD01B9`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`

## 2026-05-29 keyboard controller FIFO

Replaced the temporary delayed-release on-screen keyboard workaround with a
small FIFO behind the emulated keyboard controller ports.  `HandleInput()` now
converts key events to PC scancodes and enqueues them instead of overwriting
`port60` directly.  Reading port `0x60` pops one queued scancode, refreshes the
controller status in `port64`, and raises another IRQ1 when more queued bytes
remain.

This matches the expected make/break flow more closely: the on-screen keyboard
can send key-down and key-up events back-to-back, and the controller buffers
both scancodes for DOS/BIOS to read in order.

Rebuild command:

```powershell
.\homebrew\pico_286\build_pico_286.ps1
```

Scan commands:

```powershell
.\tools\scan-download.ps1 .\homebrew\pico_286\pico_286
.\tools\scan-download.ps1 .\disk_image\MIPS_NATIVE\pico_286\pico_286
.\tools\scan-download.ps1 .\patches\disk_image_patch_pico_286\MIPS_NATIVE\pico_286\pico_286
```

Result:

- Output: `homebrew/pico_286/pico_286`
- Size: 7,940,088 bytes
- SHA256: `AB360DAE43112F5A4B72286E9BBE968C172A1F1241DBC86591ED0D6F5725681A`
- Defender scan: found no threats
- Updated copies:
  - `disk_image/MIPS_NATIVE/pico_286/pico_286`
  - `patches/disk_image_patch_pico_286/MIPS_NATIVE/pico_286/pico_286`
