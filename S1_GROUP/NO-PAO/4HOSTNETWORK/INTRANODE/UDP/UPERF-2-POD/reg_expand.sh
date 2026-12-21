#!/bin/bash
set -euo pipefail
exec "${REG_ROOT:?Source bootstrap.sh first}/S1_GROUP/generate-job.sh" intranode udp uperf hostnetwork 4
