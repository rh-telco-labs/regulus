#!/bin/bash
# Generate an S1 mono-benchmark from its versioned parameter template.
set -euo pipefail

REG_ROOT=${REG_ROOT:?Source bootstrap.sh first}
topo=${1:?topology required}
protocol=${2:?protocol required}
tool=${3:?tool required}
cni=${4:-ovnk}
ipv=${5:-4}
qos=${6:-burstable}
source_template="${REG_ROOT}/templates/s1/${topo}-${protocol}-${tool}.json.template"
runner_template="${REG_ROOT}/templates/${tool}/run.sh.template"

[[ -f "$source_template" && -f "$runner_template" ]] || {
    echo "Missing S1 source or runner template" >&2
    exit 1
}
[[ "$ipv" == 4 || "$ipv" == 6 ]] || { echo "Invalid IP version: $ipv" >&2; exit 1; }
[[ "$qos" == burstable || "$qos" == guaranteed ]] || { echo "Invalid QoS: $qos" >&2; exit 1; }

export TPL_SCALE_UP_FACTOR=1 TPL_TOPO="$topo" TPL_IPV="$ipv"
export TPL_INTF=eth0
flags=("TPL_IPV=$ipv" "TPL_QOS=$qos" "TPL_PAO=0" "TPL_NUMCPUS=0" "TPL_SRIOV=0" "TPL_MACVLAN=0" "TPL_HOSTNETWORK=0")
case "$cni" in
    ovnk) ;;
    sriov)
        export TPL_INTF=net1
        flags+=("TPL_SRIOV=1")
        cp "${REG_ROOT}/templates/common/annotations-sriov.json.template" annotations.json
        cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
        ;;
    macvlan)
        export TPL_INTF=net1
        flags+=("TPL_MACVLAN=1")
        cp "${REG_ROOT}/templates/s1/annotations-macvlan.json.template" annotations.json
        cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
        ;;
    hostnetwork)
        export TPL_INTF=br-ex
        flags+=("TPL_HOSTNETWORK=1")
        cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
        ;;
    *) echo "Unsupported CNI: $cni" >&2; exit 1 ;;
esac
if [[ "$topo" == egress ]]; then
    export TPL_INTF=${REMOTE_HOST_INTF:?Set REMOTE_HOST_INTF in jobs.config for egress}
fi
if [[ "$qos" == guaranteed ]]; then
    flags+=("TPL_PAO=1" "TPL_NUMCPUS=2")
    if [[ "$cni" == ovnk ]]; then
        cp "${REG_ROOT}/templates/common/annotations-pao-qos.json.template" annotations.json
        cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
    elif [[ "$cni" == sriov ]]; then
        cp "${REG_ROOT}/templates/common/annotations-sriov-pao-qos.json.template" annotations.json
    elif [[ "$cni" == macvlan ]]; then
        cp "${REG_ROOT}/templates/common/annotations-macvlan-pao-qos.json.template" annotations.json
    fi
fi

envsubst '$TPL_SCALE_UP_FACTOR,$TPL_TOPO' < "$runner_template" > run.sh
# Keep each job's network and QoS settings in the generated script. The jobs
# may run sequentially in one make invocation, so global exports would leak.
for ((i=${#flags[@]}-1; i>=0; i--)); do
    sed -i "2i export ${flags[$i]}" run.sh
done
if [[ "$qos" == guaranteed ]]; then
    sed -i '/numa_mode="$(get_pp_policy)"/a\    if [ "$numa_mode" != "single-numa-node" ]; then echo "S1 requires single-numa-node PerformanceProfile" >&2; exit 1; fi' run.sh
fi
if [[ "$cni" == macvlan && "$qos" == burstable ]]; then
    sed -i '3i securityContext_file="$(pwd)/securityContext.json"' run.sh
fi

envsubst '$TPL_INTF,$TPL_IPV' < "$source_template" > mv-params.json
if [[ "$ipv" == 6 && "$tool" == uperf ]]; then
    jq '."global-options"[0].params += [{"arg":"ipv","vals":["6"],"role":"all"}]' mv-params.json > mv-params.json.tmp
    mv mv-params.json.tmp mv-params.json
fi
if [[ "$qos" == guaranteed ]]; then
    jq '(."global-options"[0].params[] | select(.arg == "nthreads")).vals = ["1"]' mv-params.json > mv-params.json.tmp
    mv mv-params.json.tmp mv-params.json
fi
cp "${REG_ROOT}/templates/common/tool-params.json.template" tool-params.json
