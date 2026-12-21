#!/bin/bash
# S1-090..092: 20 CRR + 3 large stream + 3 small stream + 6 UDP iperf.
set -eo pipefail
REG_ROOT=${REG_ROOT:?Source bootstrap.sh first}
cni=${1:?CNI required}
source "${REG_ROOT}/lab.config"
source_dir="${REG_ROOT}/templates/mbench-official"

export TPL_NODE_CONF=node-config TPL_INTF=eth0 TPL_IPV=4
export TPL_SRIOV=0 TPL_MACVLAN=0 TPL_PAO=0
case "$cni" in
    ovnk) ;;
    sriov)
        export TPL_SRIOV=1 TPL_INTF=net1
        cp "${REG_ROOT}/templates/common/annotations-sriov.json.template" annotations.json
        cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
        ;;
    macvlan)
        export TPL_MACVLAN=1 TPL_INTF=net1
        cp "${REG_ROOT}/templates/s1/annotations-macvlan.json.template" annotations.json
        cp "${REG_ROOT}/templates/common/securityContext.json.template" securityContext.json
        ;;
    *) echo "Unsupported CNI: $cni" >&2; exit 1 ;;
esac

envsubst '$TPL_NODE_CONF' < "${source_dir}/run.sh.template" > run.sh
envsubst '' < "${source_dir}/run-3types.sh.template" > run-3types.sh
sed -i "2i export TPL_SRIOV=$TPL_SRIOV TPL_MACVLAN=$TPL_MACVLAN TPL_PAO=0" run-3types.sh
envsubst '' < "${REG_ROOT}/templates/s1/mbench-node-config.template" > node-config
sed -i "s/tags=datapath:mbench/tags=datapath:mbench,s1-cni:$cni/" node-config
cp "${source_dir}/standard-32pairs.placement.template" pairs.placement
cp "${REG_ROOT}/templates/s1/resource-burstable.json.template" resource-burstable.json
envsubst '$TPL_INTF,$TPL_IPV' < "${source_dir}/iperf-mv-params.json.template" > iperf-mv-params.json
envsubst '$TPL_INTF,$TPL_IPV' < "${source_dir}/uperf-mv-params.json.template" > uperf-mv-params.json
cp "${REG_ROOT}/templates/common/tool-params.json.template" tool-params.json
for i in 0 1 2; do
    worker_var="OCP_WORKER_$i"
    export TPL_WORKER=${!worker_var:?Set all three OCP_WORKER variables}
    envsubst '$TPL_WORKER' < "${source_dir}/nodeSelector-worker-n.json.template" > "nodeSelector-worker-$i.json"
done
