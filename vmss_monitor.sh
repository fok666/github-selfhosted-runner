#!/bin/bash
set -euo pipefail

# Azure VMSS Scheduled Events Monitor
# Monitors Azure VM Scale Set scheduled events for termination signals
# Reference: https://learn.microsoft.com/en-us/azure/virtual-machines/linux/scheduled-events

METADATA_ENDPOINT='http://169.254.169.254/metadata/scheduledevents?api-version=2020-07-01'
STOP_SCRIPT="${STOP_SCRIPT:-/opt/stop.sh}"
CURL_TIMEOUT="${CURL_TIMEOUT:-5}"
LOCK_FILE="${LOCK_FILE:-/var/lock/vmss-monitor.lock}"

if command -v flock >/dev/null 2>&1; then
  exec 9>"${LOCK_FILE}"
  if ! flock -n 9; then
    echo "Another vmss_monitor.sh instance is already running; skipping."
    exit 0
  fi
fi

echo "Checking for VMSS scheduled events..."

# Query Azure Instance Metadata Service for scheduled events
EVENTS_JSON=$(curl -sf --max-time "${CURL_TIMEOUT}" "${METADATA_ENDPOINT}" -H 'Metadata: true')

# Extract Terminate and Preempt (Spot eviction) event IDs safely with jq
TERMINATE_IDS=$(printf '%s' "${EVENTS_JSON}" | jq -r '[.Events[]? | select(.EventType == "Terminate" or .EventType == "Preempt") | .EventId]')
TERMINATE_COUNT=$(printf '%s' "${TERMINATE_IDS}" | jq 'length')

if [ "${TERMINATE_COUNT}" -gt 0 ]; then
  echo "Terminate event(s) detected (${TERMINATE_COUNT})! Initiating graceful shutdown..."

  # Start agent shutdown, if script exists and is executable
  if [ -x "${STOP_SCRIPT}" ]; then
    echo "Executing stop script: ${STOP_SCRIPT}"
    "${STOP_SCRIPT}"
  else
    echo "Warning: Stop script not found or not executable: ${STOP_SCRIPT}" >&2
  fi

  # Acknowledge all Terminate events to Azure in a single JSON payload
  JSON_PAYLOAD=$(printf '%s' "${TERMINATE_IDS}" | jq '{StartRequests: map({EventId: .})}')
  echo "Acknowledging terminate event(s): ${TERMINATE_IDS}"
  curl -sf --max-time "${CURL_TIMEOUT}" -X POST "${METADATA_ENDPOINT}" \
    -H 'Metadata: true' \
    -H 'Content-Type: application/json' \
    -d "${JSON_PAYLOAD}" > /dev/null
  echo "Event(s) acknowledged successfully"
else
  echo "No termination events scheduled"
fi

exit 0
