# Rita2Vigil

Pipe Zeek network logs through RITA's beacon scoring engine into Vigil SOC.

## What it does

1. **Zeek** monitors network traffic and writes `conn.log`
2. **RITA** (Real Intelligence Threat Analytics) analyzes the connection log and scores beacons — connections that repeat on a regular rhythm, like command-and-control check-ins
3. **Rita2Vigil** exports RITA's beacon scores as CSV and uploads them to Vigil's findings ingest endpoint

The beacon scoring is RITA's arithmetic — the same engine SOC analysts already use. A high score means the rhythm is regular. The far end may be an attacker, a time server, an update check, or a monitoring agent. Vigil's existing beacon review then classifies the flow.

## Memorial

This project is named for **Rita Strand**, John Strand's mother. John created RITA (Real Intelligence Threat Analytics) at Active Countermeasures, and it has become one of the most important open-source tools in the SOC toolkit. Every beacon score this pipeline imports carries her name forward.

## Prerequisites

- Zeek running and writing `conn.log`
- RITA v5.x installed and configured with your internal subnets
- Vigil SOC with the RITA CSV import path deployed (PR #5566 or later)
- Vigil API token with findings write access

## Installation

```bash
git clone https://github.com/CryptoJones/rita2vigil.git
cd rita2vigil
cp config.example.sh config.sh
# Edit config.sh with your paths and Vigil API token
chmod +x sync.sh
```

## Usage

### Manual run

```bash
./sync.sh
```

### Automated (systemd timer)

```bash
# Copy unit files to ~/.config/systemd/user/
mkdir -p ~/.config/systemd/user
cp rita2vigil.service rita2vigil.timer ~/.config/systemd/user/
systemctl --user enable --now rita2vigil.timer
```

The default schedule is every 15 minutes. Adjust in `rita2vigil.timer`.

## Configuration

Edit `config.sh` or set environment variables:

```bash
ZEEK_LOG_DIR=/home/akclark/zeek/logs
RITA_DB=fleet_traffic
VIGIL_URL=http://localhost:6987
VIGIL_API_TOKEN=your-token-here
VIGIL_SOURCE_LABEL=rita
```

## How it works

The sync script:

1. Imports Zeek logs into RITA incrementally (does not rebuild the database)
2. Exports beacon scores as CSV
3. POSTs the CSV to Vigil's `/api/v1/findings/upload` endpoint with `source=rita`
4. Vigil deduplicates by row content, so re-uploading the same data is safe

## Architecture

```
Zeek (conn.log) → RITA (beacon scoring) → CSV export → Vigil SOC (findings)
```

The scoring engine is RITA's, not Vigil's. Vigil imports the scores through its existing CSV upload path, which was enhanced in PR #5566 to handle RITA's titled-header format correctly.

## License

Apache 2.0 — see LICENSE file.

## Related

- [Vigil Scores the Phone-Home](https://cryptojones.dev/Vigil-Scores-the-Phone-Home/) — blog post describing the Vigil beacon import path
- [RITA](https://github.com/activecm/rita) — Real Intelligence Threat Analytics
- [Zeek](https://zeek.org/) — Network security monitor
- [Vigil SOC](https://vigilsoc.org/) — Open-source security operations center
- [Vigil PR #5566](https://github.com/Vigil-SOC/vigil/pull/5566) — RITA CSV import fixes

---

*Proudly Made in Nebraska. Go Big Red! 🌽 <https://xkcd.com/2347/>*
