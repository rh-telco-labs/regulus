#!/bin/bash
# S1-077..080: TRex zero-drop search against testpmd.
set -eo pipefail
REG_ROOT=${REG_ROOT:?Source bootstrap.sh first}
source "${REG_ROOT}/lab.config"
frame_size=${1:?Frame size required}
case "$frame_size" in
    64|512|1518) export TPL_TESTPMD_MTU=1500 TPL_HUGEPAGES_1GI=4Gi ;;
    9000) export TPL_TESTPMD_MTU=9000 TPL_HUGEPAGES_1GI=8Gi ;;
    *) echo "Unsupported S1 frame size: $frame_size" >&2; exit 1 ;;
esac
# Regulus scales the profile packet rate by its --rate percentage. Set the
# profile's 100% rate to the per-port wire bandwidth for this link.
link_gbps=${TPL_LINK_GBPS:-25}
if ! [[ "$link_gbps" =~ ^[1-9][0-9]*$ ]]; then
    echo "TPL_LINK_GBPS must be a positive integer (got '$link_gbps')" >&2
    exit 1
fi
export TPL_PROFILE_RATE=$((link_gbps * 1000000000 / ((frame_size + 20) * 8)))
export TPL_FRAME_SIZE="$frame_size" TPL_FWD_MODE=mac TPL_NUMCPUS=4
export TPL_MLXSUP=${TPL_MLXSUP:-off} TPL_SW_MODE=${TPL_SW_MODE:-on}
if [[ "${TREX_DPDK_NIC_MODEL:-}" == CX6 ]]; then
    export TPL_MLXSUP=on TPL_SW_MODE=off
fi
cp "${REG_ROOT}/templates/trafficgen/run.sh.template" run.sh
envsubst '$TPL_FWD_MODE,$TPL_SW_MODE,$TPL_MLXSUP,$TPL_TESTPMD_MTU' \
    < "${REG_ROOT}/templates/s1/dpdk-zero-drop-mv-params.json.template" > mv-params.json
envsubst '$TPL_FRAME_SIZE,$TPL_PROFILE_RATE' \
    < "${REG_ROOT}/templates/s1/dpdk-zero-drop-profile.json.template" > trafficgen.profile
envsubst '$TPL_NUMCPUS,$TPL_HUGEPAGES_1GI' \
    < "${REG_ROOT}/templates/trafficgen/resources.json.template" > resources.json
cp "${REG_ROOT}/templates/trafficgen/annotations.json.template" annotations.json
cp "${REG_ROOT}/templates/trafficgen/volumes.json.template" volumes.json
cp "${REG_ROOT}/templates/common/tool-params.json.template" tool-params.json
cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
