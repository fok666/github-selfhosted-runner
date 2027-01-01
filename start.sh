#!/bin/bash
set -euo pipefail

if [ -z "${GITHUB_URL:-}" ]; then
  echo 1>&2 "error: missing GITHUB_URL environment variable"
  exit 1
fi

TOKEN_FILE_CREATED=false
if [ -z "${GITHUB_TOKEN_FILE:-}" ]; then
  if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo 1>&2 "error: missing GITHUB_TOKEN environment variable"
    exit 1
  fi

  GITHUB_TOKEN_FILE=/runner/.token
  (
    umask 077
    printf '%s' "${GITHUB_TOKEN}" > "${GITHUB_TOKEN_FILE}"
  )
  chmod 600 "${GITHUB_TOKEN_FILE}"
  TOKEN_FILE_CREATED=true
fi

unset GITHUB_TOKEN

if [ -n "${RUNNER_WORK_DIRECTORY:-}" ]; then
  mkdir -p "${RUNNER_WORK_DIRECTORY}"
fi

export RUNNER_ALLOW_RUNASROOT="${RUNNER_ALLOW_RUNASROOT:-0}"

print_header() {
  local lightcyan='\033[1;36m'
  local nocolor='\033[0m'
  echo -e "${lightcyan}$1${nocolor}"
}

CLEANED_UP=false
RUNNER_PID=""

cleanup() {
  if [ "${CLEANED_UP}" = "true" ]; then
    return 0
  fi
  CLEANED_UP=true

  if [ -e ./config.sh ] && [ -r "${GITHUB_TOKEN_FILE}" ]; then
    print_header "Cleanup. Removing GitHub Runner..."

    # Retry a bounded number of times in case a job is finishing;
    # avoid looping forever if the 1-hour registration token has expired.
    local attempt=1
    local max_attempts=3
    while [ "${attempt}" -le "${max_attempts}" ]; do
      if ./config.sh remove --token "$(cat "${GITHUB_TOKEN_FILE}")"; then
        break
      fi
      if [ "${attempt}" -lt "${max_attempts}" ]; then
        echo "Attempt ${attempt}/${max_attempts} failed. Retrying in 10 seconds..."
        sleep 10
      else
        echo 1>&2 "Warning: failed to deregister runner after ${max_attempts} attempts (token may have expired)."
      fi
      attempt=$((attempt + 1))
    done
  fi

  if [ "${TOKEN_FILE_CREATED}" = "true" ]; then
    rm -f "${GITHUB_TOKEN_FILE}"
  fi
}

# shellcheck disable=SC2329
handle_signal() {
  local exit_code="$1"
  if [ -n "${RUNNER_PID}" ] && kill -0 "${RUNNER_PID}" 2>/dev/null; then
    kill -TERM "${RUNNER_PID}" 2>/dev/null || true
    wait "${RUNNER_PID}" 2>/dev/null || true
  fi
  cleanup
  exit "${exit_code}"
}

print_header "1. Configuring GitHub Runner..."

CONFIG_ARGS=(
  --unattended
  --name "${RUNNER_NAME:-$(hostname)}"
  --url "${GITHUB_URL}"
  --token "$(cat "${GITHUB_TOKEN_FILE}")"
  --labels "${RUNNER_LABELS:-default}"
  --work "${RUNNER_WORK_DIRECTORY:-_work}"
  --replace
)

case "${RUNNER_EPHEMERAL:-false}" in
  true|TRUE|1)
    CONFIG_ARGS+=(--ephemeral)
    ;;
esac

./config.sh "${CONFIG_ARGS[@]}"

print_header "2. Running GitHub Runner..."

trap 'handle_signal 130' INT
trap 'handle_signal 143' TERM

# Run in background and wait so bash can process INT/TERM traps immediately
./run.sh "$@" &
RUNNER_PID=$!

set +e
wait "${RUNNER_PID}"
RUNNER_EXIT=$?
set -e

cleanup
exit "${RUNNER_EXIT}"
