# Branch Catalog

Snapshot: 2026-12-06. Includes all local and remote-tracking branches known
to this clone. Only `origin/main` and `origin/single-loop` were refreshed for
this integration; other remote-tracking refs may be stale. `origin/HEAD`
is a symbolic alias of `origin/main`, not another development branch.

| Branch | Known refs | Purpose and status |
| --- | --- | --- |
| `main` | local, `origin/main` | Integration branch; receives the committed `single-loop` work in this merge. |
| `single-loop` | local, `origin/single-loop` | Active Pico-286 timing, CPU conformance and Windows work, plus device research. Uncommitted DOS4GW/VGA and LOOP work is not part of this integration. |
| `codex/merge-linux-research` | local | Retained Linux-feasibility integration branch. Its tip is an ancestor of `main` at this snapshot. |
| `codex/pico286-physical-keyboard` | local, `origin/codex/pico286-physical-keyboard` | Physical-keyboard/HOSTRPC work. Local tip contains an additional stream-error reporting commit; current activity unverified. |
| `feature-mouse` | local, `origin/feature-mouse` | Mouse/input and reset work. Local tip additionally records patch settings; current activity unverified. |
| `fix-drive-led` | local | Retained drive-activity LED implementation. Publication and current activity unverified. |
| `pata-ports` | local, `origin/pata-ports` | PATA task-file emulation and PM debugging work, integrated into `single-loop`. Local and known remote tips differ. |
| `rpc-protocol` | local, `origin/rpc-protocol` | Retained HOSTRPC/MIPS release snapshot; current activity unverified. |
| `split-cpu-models` | local, `origin/split-cpu-models` | CPU-core separation/exec86 optimization experiment; current activity unverified. |

The merge preserves committed source and documentation. It does not certify
full x86/VGA conformance or promote unfinished files from the active working
tree. No branch is deleted or renamed by this integration.
