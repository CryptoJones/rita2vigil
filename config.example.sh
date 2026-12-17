#!/usr/bin/env bash
# Rita2Vil configuration
# Copy to config.sh and edit with your values

# Zeek log directory (where conn.log lives)
export ZEEK_LOG_DIR=/home/akclark/zeek/logs

# RITA database name (will be created if it doesn't exist)
export RITA_DB=fleet_traffic

# Vigil SOC URL
export VIGIL_URL=http://localhost:6987

# Vigil API token (get from Vigil web UI: Settings → API Tokens)
export VIGIL_API_TOKEN=

# Source label for Vigil findings
export VIGIL_SOURCE_LABEL=rita

# Temporary export file
export EXPORT_FILE=/tmp/rita-beacons.csv
