#!/bin/bash
set -euo pipefail
exec "${REG_ROOT:?Source bootstrap.sh first}/S1_GROUP/generate-job.sh" egress tcp uperf ovnk 6
