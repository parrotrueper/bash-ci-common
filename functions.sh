#!/usr/bin/env bash
#shellcheck disable=2312

#-------------------------------------------------------------------
# This collection of helper functions is sourced by the ci scripts.
#-------------------------------------------------------------------

# Resolve the bundled ANSI helper relative to this file, not the caller.
FUNCTIONS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# Defaults.
declare -i VERBOSITY=${VERBOSITY:-1}

# shellcheck source=/dev/null
. "${FUNCTIONS_DIR}/third-party/ansi/ansi"

ci::run() {
  local cmd

    printf -v cmd '%q ' "$@"

    ansi --green-intense  "[RUN] ${cmd% }"

    "$@"
}

ci::err() {
  line=$(caller | awk '{print $1}')
  ansi --bold --red  "[ERROR] Line: ${line}   $*"
}

ci::fatal(){
  local exit_code="${1:-1}"
    shift || :

    local line
    line="${BASH_LINENO[0]:-unknown}"

    ansi --bold --red  \
        "[ERROR] Line: ${line} $*"

    exit "${exit_code}"
}

ci::info() {
  ansi --cyan  "[INFO] $*"
}


ci::header(){
	ansi --yellow  "=============================================================================="
	ansi --yellow  " $*"
	ansi --yellow  "=============================================================================="
}

ci::separator(){
	ansi --yellow  "------------------------------------------------------------------------------"
  ansi --yellow  "[INFO] $*"
}

ci::pass() {
  ansi --bold --green  "[PASS] $*"
  echo
}

ci::expect_fail() {
  local rc

    ansi --green-intense  "[RUN] $*"

    if "$@"; then
        ci::err "Expected command to fail, but it succeeded: $*"
        return 1
    else
        rc=$?
    fi

    ci::pass "Command failed as expected (exit ${rc}): $*"
}

ci::warn() {
  ansi --yellow-intense  "[WARN] $*"
}

ci::debug() {
  if [[ ${VERBOSITY} -ge 2 ]]; then
    ansi --yellow-intense  "[DEBUG] $*"
  fi
}

ci::finish() {
  declare -ri RC=$?

  if [[ ${RC} -eq 0 ]]; then
    ci::pass "$0 OK"
  else
    ansi --bold --red  "[ERROR] $0 failed with exit code ${RC}"
  fi
}

ci::finish_code() {
  exit_code=${1:-0}
  shift
  line=$(caller | awk '{print $1}')
  colour="--green"
  status="[PASS]"
  if [[ ${exit_code} -ne 0 ]]; then
    colour="--red"
    status="[FAILED]"
  fi
  ansi --bold "${colour}"  "${status} $*"
  exit "${exit_code}"
}

# uncomment to debug CI build, locally
#CI=true

ci::is_ci() {
  if [[ -n "${CI-}" ]]; then
    # not empty
    if [[ "${CI}" = true ]]; then
      echo "yes"
    else
      echo "no"
    fi
  elif [[ "${CI+defined}" = defined ]]; then
    # empty but defined
    echo "no"
  else
     # unset
     echo "no"
  fi
}

ci::has_docker_env() {
  [[ -f /.dockerenv ]]
}

ci::is_in_container(){
  if ci::has_docker_env; then
    echo "yes"
  else
     echo "no"
  fi
}

ci::bail_if_in_container() {
  local script_name="${1:-This script}"

  if [[ "$(ci::is_in_container)" == "yes" ]]; then
    ci::warn "${script_name} needs to be run from the host"
    ci::fatal 1 "You need to be outside a docker container to run this script"
  fi
}

ci::has_wsl_interop(){
    [[ -f "/proc/sys/fs/binfmt_misc/WSLInterop" ]]
}

ci::is_wsl(){
    # figure out if we are running on Ubuntu native or on WSL
  local kernel_release

  if ci::has_wsl_interop; then
      echo "yes"
      return 0
  fi

  kernel_release="$(uname -r)"

  if [[ "${kernel_release,,}" == *microsoft* ]]; then
      echo "yes"
  else
      echo "no"
  fi
}

ci::check_top_dir() {
  declare git_dir
  git_dir="$(git rev-parse --show-toplevel)"
  readonly git_dir

  if [[ "${PWD}" != "${git_dir}" ]]; then
    ci::err Please run these scripts from the root of the repo
    exit 1
  fi
}

ci::get_top_dir(){
  top_dir="$(git rev-parse --show-toplevel)"
  top_dir="$(realpath "${top_dir}")"
  echo "${top_dir}"
}

