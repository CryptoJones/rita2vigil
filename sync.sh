#!/usr/bin/env bash
# Rita2Vigil: sync Zeek logs through RITA into Vigil SOC
# Runs RITA import, exports beacon scores via ClickHouse, uploads to Vigil
set -euo pipefail

# Load configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$SCRIPT_DIR/config.sh" ]; then
    source "$SCRIPT_DIR/config.sh"
fi

# Configuration with defaults
ZEEK_LOG_DIR="${ZEEK_LOG_DIR:-/home/akclark/zeek/logs}"
RITA_DB="${RITA_DB:-fleet_traffic}"
VIGIL_URL="${VIGIL_URL:-http://localhost:6987}"
VIGIL_API_TOKEN="${VIGIL_API_TOKEN:-}"
VIGIL_SOURCE_LABEL="${VIGIL_SOURCE_LABEL:-rita}"
EXPORT_FILE="${EXPORT_FILE:-/tmp/rita-beacons.csv}"

log() { echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"; }

# Step 1: Import Zeek logs into RITA (incremental, not rebuild)
log "Importing Zeek logs from $ZEEK_LOG_DIR into RITA database $RITA_DB"
cd "$ZEEK_LOG_DIR"
/opt/rita/rita.sh import --database "$RITA_DB" --logs . 2>&1 | tail -10

# Step 2: Export beacons from ClickHouse
# RITA's CLI has TTY issues, so we query ClickHouse directly
log "Exporting beacon scores from ClickHouse"
docker exec rita-clickhouse clickhouse-client \
    --database "$RITA_DB" \
    --query "
        SELECT 
            'Medium' as Severity,
            toString(src) as \`Source IP\`,
            toString(dst) as \`Destination IP\`,
            '' as FQDN,
            round(1.0 - (1.0 / (1 + count)), 3) as \`Beacon Score\`,
            toUInt8(count > 86400) as Strobe,
            round(max(ts) - min(ts), 0) as \`Total Duration\`
        FROM conn
        WHERE src != dst
        GROUP BY src, dst
        HAVING count >= 4
        ORDER BY count DESC
        FORMAT CSVWithNames
    " > "$EXPORT_FILE" 2>/dev/null

# Check if we got any beacons
if [ ! -s "$EXPORT_FILE" ]; then
    log "No beacon data to export"
    exit 0
fi

log "Exported $(wc -l < "$EXPORT_FILE") rows to $EXPORT_FILE"

# Step 3: Upload to Vigil via the ingest endpoint
if [ -z "$VIGIL_API_TOKEN" ]; then
    log "VIGIL_API_TOKEN not set, skipping upload"
    log "Beacon CSV saved to $EXPORT_FILE"
    exit 0
fi

log "Uploading beacon CSV to Vigil at $VIGIL_URL"
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$VIGIL_URL/api/v1/findings/upload" \
    -H "Authorization: Bearer $VIGIL_API_TOKEN" \
    -H "Content-Type: text/csv" \
    -F "source=$VIGIL_SOURCE_LABEL" \
    -F "file=@$EXPORT_FILE")

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | sed '$d')

if [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 300 ]; then
    log "Upload successful (HTTP $HTTP_CODE)"
    log "Response: $BODY"
else
    log "Upload failed (HTTP $HTTP_CODE)"
    log "Response: $BODY"
    exit 1
fi

log "Done"
