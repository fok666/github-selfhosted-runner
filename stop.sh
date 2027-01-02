#!/bin/bash
set -euo pipefail

# GitHub Self-Hosted Runner Stop Script
# Gracefully stops and removes all GitHub runner containers

echo "Stopping GitHub runners..."
echo ""

# Get list of all runner containers (including stopped/restarting)
RUNNER_CONTAINERS=$(docker ps -a --filter "name=github-runner-" --format "{{.Names}}" | sort)

if [ -z "${RUNNER_CONTAINERS}" ]; then
  echo "No GitHub runner containers found."
  exit 0
fi

CONTAINER_COUNT=$(printf '%s\n' "${RUNNER_CONTAINERS}" | wc -l | tr -d ' ')
echo "Found ${CONTAINER_COUNT} runner container(s)"
echo ""

# Stop all runners gracefully in parallel so multi-runner hosts finish within Spot termination windows
STOP_TIMEOUT="${STOP_TIMEOUT:-90}"
STOP_PIDS=()
while IFS= read -r CONTAINER_NAME; do
  [ -z "${CONTAINER_NAME}" ] && continue
  echo "Stopping ${CONTAINER_NAME}..."

  (
    # Try graceful shutdown first (runner will unregister itself via start.sh cleanup)
    docker stop -t "${STOP_TIMEOUT}" "${CONTAINER_NAME}" > /dev/null 2>&1 || true

    # Remove the container
    docker rm "${CONTAINER_NAME}" > /dev/null 2>&1 || true

    echo "  ${CONTAINER_NAME} stopped and removed"
  ) &
  STOP_PIDS+=("$!")
done <<< "${RUNNER_CONTAINERS}"

for PID in "${STOP_PIDS[@]}"; do
  wait "${PID}" || true
done

echo ""
echo "All GitHub runners stopped successfully!"
exit 0
