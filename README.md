# BASH CI Common functions

Shared Bash utilities for repository-local CI scripts. The library provides
consistent command logging, status messages, environment detection and Git
repository checks without requiring a system-wide installation.

The library is intended to be vendored into consuming repositories, preferably
using **Git subtree**, so a normal clone contains everything needed to run their
CI scripts.

## Contents

```text
bash-ci-common/
├── functions.sh       # Shared ci:: functions
├── ansi               # Vendored fidian/ansi library
└── tests/
    └── functions.bats # Bats-core tests
```

## Requirements

* Bash (the library uses Bash-specific syntax).
* Git for repository-root helpers and subtree updates.
* Bats-core - optional unit tests.
* ShellCheck - optional static analysis.
* Bashcov - optional coverage reporting.

The bundled `ansi` helper is sourced relative to `functions.sh`; consumers do
not need to install it separately.

## Third-party dependencies

* Library: fidian/ansi
* Copyright: © 2015 Tyler Akins
* Licence: MIT with an additional non-advertising clause.
* Licence file: third_party/ansi/LICENSE.md
* Modifications: None.
* Commit hash b751272

## Adding to a project

From the root of a consuming repository, add this repository as a subtree
(replace the URL with your actual repository URL):

```shell
git remote add bash-ci-common git@github.com:YOUR_ORG/bash-ci-common.git
git subtree add --prefix=ci/common bash-ci-common main --squash
```

A consuming repository might look like:

```text
project/
├── ci/
│   ├── common/
│   │   ├── functions.sh
│   │   └── ansi
│   ├── functions.sh  # Optional project-specific helpers
│   └── build
└── ...
```

In an entry-point script run from the project root:

```shell
#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=ci/common/functions.sh
source ci/common/functions.sh

ci::check_top_dir
ci::info "Starting build"
ci::run docker build --tag example:dev .
```

The example assumes execution from the repository root. The library locates
`ansi` relative to itself, but the entry-point script must still locate
`functions.sh` correctly. If entry points may be invoked from other directories,
resolve the project root from the script's own path before sourcing.

To update the subtree after reviewing upstream changes:

```shell
git fetch bash-ci-common
git subtree pull --prefix=ci/common bash-ci-common main --squash
```

Review and test updates before committing them to each consuming project. For
reproducible releases, record the imported upstream commit.

## API

All public helpers use the `ci::` namespace to avoid collisions with shell
functions and Bats' `run` helper.

| Function | Purpose |
| --- | --- |
| `ci::run command [args...]` | Log a shell-escaped command, execute it and return its exit status. |
| `ci::info message...` | Print an informational message. |
| `ci::warn message...` | Print a warning. |
| `ci::err message...` | Print an error with caller line information. |
| `ci::fatal exit_code message...` | Print an error and exit with the specified status. |
| `ci::debug message...` | Print a debug message when `VERBOSITY >= 2`. |
| `ci::header message...` | Print a highlighted section heading. |
| `ci::separator message...` | Print a section separator. |
| `ci::pass message...` | Print a success message. |
| `ci::expect_fail command [args...]` | Succeed only if the supplied command fails. |
| `ci::finish` | Report the preceding command's exit status; useful in an `EXIT` trap. |
| `ci::finish_code exit_code message...` | Print a result and exit with the supplied status. |
| `ci::is_ci` | Print `yes` when `CI=true`, otherwise `no`. |
| `ci::is_in_container` | Print `yes` when the Docker marker `/.dockerenv` exists, otherwise `no`. |
| `ci::is_wsl` | Print `yes` when WSL is detected, otherwise `no`. |
| `ci::bail_if_in_container script_name` | Stop a script that must run outside Docker. |
| `ci::check_top_dir` | Require the current directory to be the Git repository root. |
| `ci::get_top_dir` | Print the Git repository root. |

Some implementations may expose an internal `ci::has_wsl_interop` helper for
testable WSL detection. Treat it as internal unless explicitly documented as
part of your version's public API.

### Configuration

* `VERBOSITY`: integer logging level; defaults to `1`. Set to `2` or higher for
`ci::debug` messages.
* `CI`: `ci::is_ci` reports `yes` only when its value is exactly `true`.
* Terminal colour behaviour is handled by the bundled `ansi` library and the
terminal environment.

### Usage notes

* **Source, do not execute,** `functions.sh` to define the helpers in your
current shell.
* **Install traps in entry-point scripts**, not in the shared library. For
example, `trap ci::finish EXIT` is optional and belongs in the caller. Test its
behaviour with your actual shell error-handling settings.
* `ci::run` prints command arguments. Do not pass secrets or credentials through
it unless logging is explicitly safe.
* `ci::is_in_container` uses the Docker marker and is not a universal detector
for Podman or other container runtimes.
* Environment-detection functions print `yes`/`no`; they are not boolean shell
predicates. For example:

```shell
if [[ "$(ci::is_ci)" == yes ]]; then
    ci::info "Running in CI"
fi
```

## Development and testing

Run the test suite from the repository root:

```shell
bats tests/functions.bats
```

Run static checks:

```shell
shellcheck functions.sh tests/functions.bats
bash -n functions.sh
```

The `ansi` file is third-party code and should generally be kept unchanged
rather than reformatted to match local conventions.

### Coverage

Generate an HTML report with Bashcov:

```shell
bashcov -- bats tests/functions.bats
```

Open `coverage/index.html` and inspect **`functions.sh` coverage separately**.
The overall percentage may also include `ansi`, the Bats runner and generated
test files, so it is not necessarily a meaningful measure of maintained-code
coverage. Confirm that Bats actually executed all tests before trusting a
coverage figure.

```shell
xdg-open coverage/index.html
```

The existing test suite exercises logging, command execution, error handling,
Git helpers and environment detection. Add tests for both success and failure
paths when changing behaviour.

## Maintaining the bundled ANSI library

`ansi` is vendored from [fidian/ansi](https://github.com/fidian/ansi). Preserve
its upstream licence information and consult the upstream
[licence](https://github.com/fidian/ansi/blob/master/LICENSE.md) when
redistributing it.

When updating:

1. Review the upstream changes and record the commit imported.
2. Replace the vendored `ansi` file without unrelated local modifications.
3. Check compatibility with the logging functions, especially newline behaviour
and strict Bash mode.
4. Run ShellCheck where appropriate and execute the Bats test suite.

The newer upstream `ansi` writes a newline by default, so callers generally do
not need `--newline`.

## Scope and conventions

Keep this repository limited to reusable Bash utilities. Firmware-specific build
arguments, toolchain versions, Docker image names and project-specific
configuration validation belong in each consuming repository's `ci/functions.sh`
or entry-point scripts.

Changes to the shared API should be tested and reviewed before updating
downstream repositories. Prefer backward-compatible changes where practical,
since projects may import different revisions.

## Installing optional dependencies

For unit tests

```shell
sudo apt install bats
```

For code coverage

```shell
sudo apt install ruby ruby-dev
sudo gem install bashcov
```
