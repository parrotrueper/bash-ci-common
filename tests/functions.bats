#!/usr/bin/env bats
# Tests for bash-ci-common/functions.sh.
# Run from any directory: bats tests/functions.bats
# Assumes repository layout: functions.sh, ansi, tests/functions.bats.

setup() {
    COMMON_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd -P)"
    FUNCTIONS_FILE="${COMMON_DIR}/functions.sh"
    [[ -f "${FUNCTIONS_FILE}" ]] || {
        echo "Missing ${FUNCTIONS_FILE}" >&2
        return 1
    }
    export FUNCTIONS_FILE
    # shellcheck source=../functions.sh
    source "${BATS_TEST_DIRNAME}/../functions.sh"

}

@test "info prints the expected message" {
    # shellcheck source=../functions.sh
    source "${BATS_TEST_DIRNAME}/../functions.sh"

    run ci::info "hello"

    [ "$status" -eq 0 ]
    [[ "$output" == *"[INFO] hello"* ]]
}

@test "run executes a successful command and preserves its arguments" {
    run ci::run bash -c 'printf "arg=<%s>\n" "$1"' bash 'hello world'
    [ "$status" -eq 0 ]
    [[ "$output" == *'arg=<hello world>'* ]]
    [[ "$output" == *'[RUN]'* ]]
}

@test "run propagates a command failure" {
    run ci::run bash -c 'exit 37'
    [ "$status" -eq 37 ]
}

@test "info, warn, debug and pass emit their expected labels" {
    run  ci::info 'hello'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[INFO] hello'* ]]

    run  ci::warn 'careful'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[WARN] careful'* ]]

    run  ci::pass 'done'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[PASS] done'* ]]

    run bash -c 'set -euo pipefail; source "$FUNCTIONS_FILE"; trap - EXIT; VERBOSITY=2; ci::debug "details"'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[DEBUG] details'* ]]
}

@test "debug is silent below verbosity 2" {
    run bash -c 'set -euo pipefail; source "$FUNCTIONS_FILE"; trap - EXIT; VERBOSITY=1; ci::debug "hidden"'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "fatal exits with the requested status and reports the message" {
    run  ci::fatal 23 'deliberate failure'
    [ "$status" -eq 23 ]
    [[ "$output" == *'[ERROR]'* ]]
    [[ "$output" == *'deliberate failure'* ]]
}

@test "expect_fail succeeds when the command fails" {
    run  ci::expect_fail bash -c 'exit 7'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[PASS]'* ]]
}

@test "expect_fail fails when the command succeeds" {
    run  ci::expect_fail true
    [ "$status" -ne 0 ]
    [[ "$output" == *'Expected command to fail'* ]]
}

@test "is_ci reports yes only for CI=true" {
    run env CI=true bash -c 'source "$FUNCTIONS_FILE"; trap - EXIT; ci::is_ci'
    [ "$status" -eq 0 ]
    [ "$output" = yes ]

    run env CI=false bash -c 'source "$FUNCTIONS_FILE"; trap - EXIT; ci::is_ci'
    [ "$status" -eq 0 ]
    [ "$output" = no ]

    run env -u CI bash -c 'source "$FUNCTIONS_FILE"; trap - EXIT; ci::is_ci'
    [ "$status" -eq 0 ]
    [ "$output" = no ]

    run env CI= bash -c 'source "$FUNCTIONS_FILE"; trap - EXIT; ci::is_ci'
    [ "$status" -eq 0 ]
    [ "$output" = no ]
}

@test "get_top_dir returns the Git repository root" {
    command -v git >/dev/null || skip 'git is not installed'
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/nested"
    git -C "$repo" init -q
    run bash -c 'cd "$1/nested"; source "$FUNCTIONS_FILE"; trap - EXIT; ci::get_top_dir' bash "$repo"
    [ "$status" -eq 0 ]
    [ "$output" = "$repo" ]
}

@test "check_top_dir succeeds at the root and fails in a subdirectory" {
    command -v git >/dev/null || skip 'git is not installed'
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/nested"
    git -C "$repo" init -q

    run bash -c 'cd "$1"; source "$FUNCTIONS_FILE"; trap - EXIT; ci::check_top_dir' bash "$repo"
    [ "$status" -eq 0 ]

    run bash -c 'cd "$1/nested"; source "$FUNCTIONS_FILE"; trap - EXIT; ci::check_top_dir' bash "$repo"
    [ "$status" -ne 0 ]
    [[ "$output" == *'root of the repo'* ]]
}

@test "finish_code exits with the specified status" {
    run  ci::finish_code 19 'failed as intended'
    [ "$status" -eq 19 ]
    [[ "$output" == *'[FAILED] failed as intended'* ]]

    run  ci::finish_code 0 'all good'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[PASS] all good'* ]]
}

@test "header and separator print their messages" {
    run  ci::header 'Build stage'
    [ "$status" -eq 0 ]
    [[ "$output" == *'Build stage'* ]]

    run  ci::separator 'Next stage'
    [ "$status" -eq 0 ]
    [[ "$output" == *'[INFO] Next stage'* ]]
}

@test "is_in_container returns yes or no" {
    run  ci::is_in_container
    [ "$status" -eq 0 ]
    [[ "$output" == yes || "$output" == no ]]
}

@test "is_in_container returns yes if docker environment is present" {
    #shellcheck disable=SC2329
    ci::has_docker_env() {
        return 0
    }

    run ci::is_in_container

    [ "$status" -eq 0 ]
    [ "$output" = "yes" ]
}

@test "is_in_container returns no if docker environment is absent" {
    #shellcheck disable=SC2329
    ci::has_docker_env() {
        return 1
    }

    run ci::is_in_container

    [ "$status" -eq 0 ]
    [ "$output" = "no" ]
}

@test "is_wsl returns yes or no" {
    run  ci::is_wsl
    [ "$status" -eq 0 ]
    [[ "$output" == yes || "$output" == no ]]
}

@test "ci::bail_if_in_container succeeds outside a container" {
    #shellcheck disable=SC2329
    ci::is_in_container() {
        echo "no"
    }

    run ci::bail_if_in_container "test-script"

    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "ci::bail_if_in_container fails inside a container" {
    ci::is_in_container() {
        echo "yes"
    }

    run ci::bail_if_in_container "test-script"

    [ "$status" -eq 1 ]
    [[ "$output" == *"needs to be run from the host"* ]]
    [[ "$output" == *"You need to be outside a docker container"* ]]
}

@test "ci::is_wsl detects WSLInterop" {
    #shellcheck disable=SC2329
    ci::has_wsl_interop() {
        return 0
    }

    run ci::is_wsl

    [ "$status" -eq 0 ]
    [ "$output" = "yes" ]
}

@test "ci::is_wsl detects Microsoft kernel" {
    ci::has_wsl_interop() {
        return 1
    }

    uname() {
        echo "5.15.167.4-microsoft-standard-WSL2"
    }

    run ci::is_wsl

    [ "$status" -eq 0 ]
    [ "$output" = "yes" ]
}
@test "fatal exits with the requested status" {
    run ci::fatal 23 "Expected failure"

    [ "$status" -eq 23 ]
    [[ "$output" == *"Expected failure"* ]]
}

@test "ci::finish reports success" {
    run bash -c '
        source "$1"
        true
        ci::finish
    ' bash "${FUNCTIONS_FILE}"

    [ "$status" -eq 0 ]
    [[ "$output" == *"[PASS]"* ]]
}

@test "ci::finish reports failure" {
    run bash -c '
        source "$1"
        false
        ci::finish
    ' bash "${FUNCTIONS_FILE}"

    [ "$status" -eq 0 ]
    [[ "$output" == *"[ERROR]"* ]]
    [[ "$output" == *"exit code 1"* ]]
}
