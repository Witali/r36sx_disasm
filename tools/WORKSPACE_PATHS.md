# Portable workspace paths

Internal project files are addressed from the repository root or the script's
own location. Do not hardcode a checkout drive or host-specific workspace path.
External installations and deliberately separate inputs should be selected by a
parameter or environment setting. Paths inside an emulated device or DOS guest
are independent of host checkout paths.

## WSL image tools

The image build, repack, install and verification scripts derive their default
`WORKSPACE` from the parent of their own `tools/` directory, using
`BASH_SOURCE[0]`. An explicitly supplied `WORKSPACE` remains an override.
Default image paths are under `$WORKSPACE/local_artifacts/`; explicit image
arguments remain unchanged. In particular,
`build_debian12_mipsel_sd_image_wsl.sh` now defaults to
`local_artifacts/r36sx_debian12_mipsel.img`.

From PowerShell at the repository root, pass the current directory to WSL at
runtime rather than embedding a mounted host drive:

```powershell
wsl --cd (Get-Location).Path --exec bash homebrew/pico_286/build_pico_286_wsl.sh
```

VS Code's CMake source directory uses `${workspaceFolder}`. Toolchain setup
examples use relative project paths and keep SDK relocation in a subshell so
subsequent commands still start at the repository root. A moved extracted SDK
may require its vendor-provided relocation step; no SDK binaries are rewritten
by this path update.

## Path portability audit — 2026-11-27

Updated the twelve tracked image-tool script defaults, the VS Code CMake
setting, and current build/emulation examples. Commands were reviewed with
`git grep`, `git diff` and `bash -n`. Header-only smoke checks exercise
relocated roots containing spaces, `WORKSPACE` overrides and explicit image
arguments without executing any image creation, mounting, installation or
firmware build. PowerShell's runtime WSL working-directory handoff was checked
with `pwd`.

Historical build logs, recorded analysis commands and disassembly source
provenance retain their original host paths. The ignored local
`tools/update_shell_in_sd_image_wsl.sh` helper is outside this tracked update;
set `WORKSPACE` explicitly when using it. No downloaded tools or new binaries
were executed for this audit.
