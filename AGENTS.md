# AGENTS.md — TheSyDeKick template repository

## What this is

`thesdk_template` is the **metapackage** of TheSyDeKick (The System Development Kit):
a system-development flow for mixed-domain (analog/digital/RF) designs, assembled
from independent git repositories via **git submodules**. This repo contains almost
no source code itself — it pins submodule versions and provides glue: setup
scripts, CI helpers, and Sphinx documentation.

## Repository layout

```
.gitmodules               # Root submodule declarations (see table below)
init_submodules.sh        # Selective, parallel submodule init (+ recursive per-module init)
configure                 # Generates ./TheSDK.config (PYTHON points to .venv if present;
                          #   LSF commands, simulator library file vars, Makefile vars)
sourceme.csh              # csh/tcsh env setup: uv-provisions ./.venv, activates it,
                          #   builds PYTHONPATH from .gitmodules
pip3userinstall.sh -> thesdk_helpers/shell/pip3userinstall.sh   # (symlink; obsolete wrapper, prints notice if uv present)
requirements.txt            # GENERATED from pyproject.toml, do not edit
pyproject.toml              # MASTER source of dependency truth (uv.lock pins exact versions)
Entities/                 # All Python "Entity" packages (submodules), one dir per repo
Entities/shell/           # Symlink -> ../thesdk_helpers/shell (user convenience)
thesdk_helpers/           # Submodule: shell/python helpers — MAIN source of helper scripts
CI-helpers/               # NOT a submodule: build_docs.sh, test_and_release.sh (used by CI)
doc/                      # Sphinx docs (source/, Makefile) + LaTeX slides submodules
doc/shell/                # Scripts generating shell-command documentation (bash2rst.sh, ...)
.githooks/pre-commit      # Enforces `black -l 80` on staged Python files
.github/workflows/main.yaml
```

Note: `thesdk_helpers` is the authoritative home of the helper scripts
(`entity_to_submodule.sh`, `initentity.sh`, `initdoc.sh`, `release.sh`,
`pip3userinstall.sh`, `requirements.txt`, ...). Symlinks elsewhere point into it;
edit helpers there, not in the symlinks.

## Submodules

### Root `.gitmodules`

| Path | Repository | Role |
|---|---|---|
| `Entities/thesdk` | TheSystemDevelopmentKit/thesdk | **Core framework**: `thesdk` base class, `Bundle`, `IO`/`iofile` |
| `Entities/rtl` | TheSystemDevelopmentKit/rtl | RTL/Verilog simulation entity (`rtl.module`, `rtl.testbench`) |
| `Entities/spice` | TheSystemDevelopmentKit/spice | SPICE simulation entity (ngspice, Eldo, Spectre testbenches) |
| `Entities/momem` | TheSystemDevelopmentKit/momem | Passive/EM modeling entity (ads, emx) |
| `Entities/inverter` | TheSystemDevelopmentKit/inverter | Tutorial example entity (inverter model) |
| `Entities/inverter_testbench` | TheSystemDevelopmentKit/inverter_testbench | Testbench for inverter |
| `Entities/inverter_tests` | TheSystemDevelopmentKit/inverter_tests | Selftests for inverter |
| `Entities/myentity` | TheSystemDevelopmentKit/tutorial_entity | Entity tutorial/skeleton |
| `Entities/register_template` | TheSDK-blocks/register_template | Register-block template entity |
| `thesdk_helpers` | TheSystemDevelopmentKit/thesdk_helpers | Shell/Python helper scripts, requirements.txt |
| `doc/TheSyDeKick-roadshow` | TheSystemDevelopmentKit/TheSyDeKick-roadshow | LaTeX slides |
| `doc/TheSyDeKick_tutorial` | TheSystemDevelopmentKit/TheSyDeKick_tutorial | Tutorial material |

### Nested `.gitmodules` (sub-submodules)

| Located in | Submodule path | Repository |
|---|---|---|
| `Entities/register_template` | `chisel` | Chisel-blocks/register_template |
| `thesdk_helpers` | `bootcamp_generator/exercise_manager` | gitlab.com/coursegit/exercise_manager |
| `Entities/spice` | — | `.gitmodules` present but empty |
| `doc/TheSyDeKick_tutorial` | — | `.gitmodules` present but empty |

## Dependency graph between modules (Python imports)

```
                 thesdk  (core: thesdk class, Bundle, IO/iofile)
                /   |    \
             rtl  spice  momem
            /  \    |
   myentity  register_template
        \
inverter -> inverter_testbench -> inverter_tests
        (both testbench & tests import inverter, rtl, spice)
```

Rules of thumb:
- Every entity imports `from thesdk import *`; simulation entities additionally
  use `thesdk.iofile.IO` for file-based inter-entity communication.
- `inverter_testbench` and `inverter_tests` are clients of `inverter` — changes
  to `inverter`'s interface may require updating them.
- `spice` and `rtl` testbench classes are reused by entities via
  `from spice import *` / `from rtl import *`.

## Getting started / workflows

1. `./init_submodules.sh [-j N]` — init/sync submodules (explicit list in the
   script), then recursively run each module's own `init_submodules.sh`.
2. `source sourceme.csh` — **provisions and activates the environment**, and
   sets `PYTHONPATH` to repo root + every `Entities/*` submodule listed in
   `.gitmodules`. The environment is defined as the local virtual
   environment `./.venv`, with dependencies managed by `uv`
   (`pyproject.toml` + `uv.lock`). With uv available, `sourceme.csh` runs
   `uv sync --frozen` (or plain `uv sync` when no lockfile exists yet — an
   INFO message, not an error) and then activates `.venv` in the shell.
   Without uv, it only prints an INFO and behaves as before.
3. `./configure` — writes `TheSDK.config` only (no environment management).
   It points `PYTHON` (→ `PYL`/`PY`/`PYI` used by all Makefiles) to
   `./.venv/bin/python` when the venv exists, so simulations run in the
   project environment even in LSF submission shells where shell activation
   does not propagate. Each entity also has its own `configure`.
   Legacy: `./pip3userinstall.sh` still works without uv but is obsolete
   (with uv it just prints a notice and exits).
4. Entity build/test: `cd Entities/<entity> && ./configure && make sim`.
5. Docs: `cd doc && ./configure && make html` (Sphinx; source in `doc/source`,
   includes per-entity API docs).

## CI (.github/workflows/main.yaml)

Runs on pushes to `master` / `v1.14_RC` inside container
`ghcr.io/thesystemdevelopmentkit/thesdktestimage:latest`:
- **doc_build_job**: `./CI-helpers/build_docs.sh` — builds Sphinx docs and pushes
  them to the separate `TheSystemDevelopmentKit/docs` repo (needs `THESYDEKICK_TOKEN`).
- **submodule_update_job**: `./CI-helpers/test_and_release.sh` — checks out each
  submodule at the same branch name as the template, runs `make sim` selftests in
  `inverter`, `myentity`, `inverter_tests`; on success commits updated submodule
  pins and pushes. Notifies Zulip.

## Conventions

- Shell environment is **csh/tcsh**-oriented (`sourceme.csh`); helper scripts are bash.
- Python code must be `black -l 80` formatted (enforced by `.githooks/pre-commit`;
  hook path set by `init_submodules.sh`).
- Entities are independent repos: cross-entity changes require separate PRs per
  submodule, with pin updates committed here.
- Global runtime config is read from `TheSDK.config` into `thesdk.GLOBALS`.
- **Dependencies**: `pyproject.toml` is the master source of truth.
  `requirements.txt` (a regular file at the repo root) is generated from it
  (via `uv export --format requirements-txt --no-hashes`) for pip backwards
  compatibility — never edit it by hand. The regeneration runs automatically
  in `sourceme.csh` when uv is available. `uv.lock` pins exact versions for
  reproducible environments.
