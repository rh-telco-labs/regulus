#!/bin/bash
set -euo pipefail
exec "${REG_ROOT:?Source bootstrap.sh first}/S1_GROUP/generate-job.sh" internode sctp uperf hostnetwork 4
