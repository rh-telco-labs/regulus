# S1 dataplane suite

This directory maps **S1-001 through S1-092** from the *OpenShift Telco Dataplane Cadence Test Suites* to 56 Regulus jobs. `cases.json` is the ID-to-job catalog.

## Run layout

| IDs | CNI and purpose | Jobs |
| --- | --- | ---: |
| S1-001–018 | OVN-K baseline IPv4 | 12 |
| S1-019–034 | OVN-K baseline IPv6 | 10 |
| S1-035–048 | SR-IOV baseline | 8 |
| S1-049–062 | MACVLAN baseline | 8 |
| S1-063–076 | hostNetwork baseline | 8 |
| S1-077–080 | DPDK Zero-Drop | 4 |
| S1-081–089 | Guaranteed QoS and NUMA | 3 |
| S1-090–092 | Multi-bench | 3 |

Baseline mono-benchmark jobs share the source templates in `templates/s1/`.
Their `reg_expand.sh` wrappers call `generate-job.sh`, which creates `run.sh`
and `mv-params.json`. Each uperf set represents one row of the test suites.
Iperf3 UDP drop uses 32 parallel streams (`nthreads`) and 1024-byte buffers
(`length`). Its bitrate search remains Regulus's 100M–2500M range with 0.1%
maximum loss; the test suites specify neither range nor loss threshold for
those rows.

`6IP` jobs set uperf and iperf IPv6 explicitly. The test suites' `fd00::/64` is
an example network value; Regulus uses the cluster's actual IPv6 pod network.
SR-IOV and MACVLAN jobs use `net1`, hostNetwork jobs use `br-ex`, and OVN-K
jobs use `eth0`. Egress uses `REMOTE_HOST_INTF` on the external server. The
SR-IOV/MACVLAN NetworkAttachmentDefinitions and external hosts must be ready
before their jobs run; job initialization does not install those resources.

The Guaranteed jobs use the PAO runtime required by the test suites, one uperf
thread, requests and limits of 2 CPUs and 2 GiB, and the worker pool's
`single-numa-node` PerformanceProfile. The test suites omit message sizes for
these nine rows, so the templates use the matching IPv4 baseline sizes: stream
32768, RR/CRR 1024/1024. Verify the PerformanceProfile's NUMA policy before
running them.

The DPDK jobs use the repository's TRex/testpmd trafficgen runner and one
profile for each frame size (64, 512, 1518, 9000). The search is configured for
a 0.1% maximum loss. The runner uses its existing 4 GiB of 1 GiB hugepages and
its NIC-specific driver path; the test suites' `HUGEPAGES=1024` and `igb_uio`
settings are not forced onto CX6 hardware. These jobs require the DPDK setup
and a configured external TRex host.

The mixed-workload jobs reuse `templates/mbench-official/`, which defines 20
TCP CRR, 3 large TCP streams, 3 small TCP streams, and 6 UDP iperf instances.
S1 adds a Burstable resource request and per-CNI network attachment. These jobs
require three assigned workers.

## Local generation and validation

From the repository root, source `bootstrap.sh`, then run `make init-jobs`.
This creates the 56 sets of generated job files. Review `jobs.config` and the
selected `JOBS` before `make run-jobs`; all 56 jobs are selected by default.
The test suites specify three samples per test and 120 seconds per sample,
which `jobs.config` sets. Source templates choose 32 threads for the baseline
and one thread for the Guaranteed jobs; `NUM_THREADS` is intentionally empty so
it does not override either.
