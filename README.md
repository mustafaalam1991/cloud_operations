# cloud_operations
 
A working collection of notes, runbooks and helper scripts for operating **OpenStack-based private clouds** and the **Ceph / Kubernetes storage** that sits underneath them. Much of it grew out of day-to-day work on Nokia CloudBand (CBIS) environments, and the Ceph material was first written around 2020 and has been modernized since.
 
Feedback and corrections are welcome. Open an issue or a pull request.
 
---
 
## Contents
 
| Path | Type | What it is |
|---|---|---|
| [`CEPH administrator guide.md`](CEPH%20administrator%20guide.md) | Guide | Ceph administration and monitoring reference for CBIS environments (~930 lines) |
| [`rook-ceph-handbook`](rook-ceph-handbook) | Handbook | Deploying and operating Ceph on Kubernetes with Rook (~1,200 lines, 20 sections) |
| [`redhat_ceph_SDS.pdf`](redhat_ceph_SDS.pdf) | Slides | 35-slide introduction to Ceph as software-defined storage (Jan 2020) |
| [`Istio Certified Associate Exam - KodeKloud - Mock 1`](Istio%20Certified%20Associate%20Exam%20-%20KodeKloud%20-%20Mock%201) | Study notes | Istio (ICA) mock exam tasks with solution walkthroughs |
| [`xtract_PortBindingSRIOV.sh`](xtract_PortBindingSRIOV.sh) | Script | Lists Neutron port bindings for an SR-IOV compute node (Nuage) |
| [`get_ip_mac_formatted.sh`](get_ip_mac_formatted.sh) | Script | Prints a table of `eth*` interfaces with IP and MAC address |
| [`hostname2IP.py`](hostname2IP.py) | Script | Resolves a list of hostnames to IP addresses |
| [`encryptor.py`](encryptor.py), [`decryptor.py`](decryptor.py) | Script | Fernet-based file encrypt/decrypt helpers |
 
---
 
## Documentation
 
### Ceph Administration and Monitoring Guide
 
[`CEPH administrator guide.md`](CEPH%20administrator%20guide.md) is a practical reference for managing Ceph in CBIS environments. It was last revised in June 2026 and targets current Ceph releases (Squid 19.2.x / Tentacle 20.2.x), with command syntax that has been stable since Luminous unless noted.
 
It covers:
 
- A quick-reference cheat sheet (cluster health, pools and PGs, OSDs, auth, scrubbing, admin sockets)
- Prerequisites, required capabilities per task, and a Ceph version compatibility table
- Architecture overview
- Ten administration tasks: changing the replication factor, calculating and modifying PG numbers, pool details, mapping OSDs to disks, restarting an OSD, admin sockets, reverting lost objects, scrubbing PGs, and handling high-utilization OSDs
- A troubleshooting guide, performance tuning, RBAC and auditing, and monitoring and alerting integration
 
Destructive operations are flagged with ⚠️. Read the risk notes before running them in production. Pool names such as `volumes` and `volumes-fast` follow the CBIS convention, so substitute your own.
 
### Rook-Ceph Handbook
 
[`rook-ceph-handbook`](rook-ceph-handbook) is a production-oriented reference for deploying and operating Ceph on Kubernetes with Rook. It targets Rook v1.14–v1.15, Ceph Reef/Squid (18.x/19.x) and Kubernetes 1.28–1.31 on dedicated nodes with raw local block devices. Version-specific behavior is marked **[VERSION NOTE]** and destructive commands **[DANGEROUS]**.
 
The 20 sections run from concepts and planning through installation, provisioning (RBD, CephFS, RGW), Kubernetes integration, operations, monitoring, troubleshooting, tuning, security, backup and DR, upgrades, runbooks and best practices. The handbook ends with a one-page quick-start, a production-readiness checklist, a troubleshooting cheat sheet and a "Top 20 Commands" list.
 
### Ceph SDS slides
 
[`redhat_ceph_SDS.pdf`](redhat_ceph_SDS.pdf) is an introductory deck on Ceph as software-defined storage: its philosophy and design goals, and who uses it.
 
### Istio Certified Associate (ICA) mock exam
 
[`Istio Certified Associate Exam - KodeKloud - Mock 1`](Istio%20Certified%20Associate%20Exam%20-%20KodeKloud%20-%20Mock%201) holds 24 hands-on tasks from a KodeKloud mock exam, with worked solutions. Topics include Istio Operator customization, mTLS and PeerAuthentication, sidecar injection, gateways and VirtualServices, load balancing, egress gateways, traffic mirroring, rate limiting, fault injection and timeouts, retries, and AuthorizationPolicy.
 
---
 
## Scripts
 
### `xtract_PortBindingSRIOV.sh`: SR-IOV port bindings
 
Given a compute hostname, extracts the Neutron port binding details for the SR-IOV ports on that host. The flow is:
 
1. Find the compute's unique switch ports from `nuage-switchport-mapping-list`
2. Find the Neutron ports bound to those switch ports
3. Print each port's binding profile, VIF details, VIF type, VNIC type, status, IP and MAC
 
```bash
./xtract_PortBindingSRIOV.sh <compute-hostname>
```
 
Requires an OpenStack environment with the Nuage-enabled Neutron CLI and an `overcloudrc` in the working directory. It assumes each compute connects to **two** switch ports.
 
### `get_ip_mac_formatted.sh`: interface table
 
Prints a formatted table of `eth*` interfaces with their IP and MAC addresses.
 
```bash
./get_ip_mac_formatted.sh
```
 
Requires `ip` and `ifconfig`.
 
### `hostname2IP.py`: bulk hostname resolution
 
Reads hostnames from a text file and prints the resolved IP for each, reporting failures. Adapted from [simplified.guide](https://www.simplified.guide/python/hostname-to-ip).
 
```bash
python3 hostname2IP.py
```
 
The input file path is currently hardcoded near the top of the script. Edit it before running.
 
### `encryptor.py` and `decryptor.py`: file encryption
 
Small helpers built on Python's `cryptography.fernet`.
 
```bash
pip install cryptography
 
sudo python encryptor.py <file_name>   # reads <file_name>, writes <file_name>.enc
sudo python decryptor.py <file_name>   # reads <file_name>.enc, writes <file_name>.dec
```
 
**Notes**
 
- Files are read from and written to `/home/stack/` (hardcoded).
- Each run generates a new key and overwrites `mykey.key`, and `decryptor.py` re-runs the encrypt step when it imports `encryptor.py`. Keys from earlier runs are not kept, so don't rely on these for data you can't recreate. A refactor into a reusable `crypto_core.py` plus a CLI is planned.
 
---
 
## Requirements at a glance
 
| Tool | Needs |
|---|---|
| `xtract_PortBindingSRIOV.sh` | OpenStack with Nuage Neutron CLI, `overcloudrc` |
| `get_ip_mac_formatted.sh` | `bash`, `ip`, `ifconfig` |
| `hostname2IP.py` | Python 3 |
| `encryptor.py` / `decryptor.py` | Python, `cryptography` |
 
---
 
## Contributing
 
Issues and pull requests are welcome, especially corrections to command syntax or version notes in the guides.
 
## Maintainer
 
Mustafa ([@mustafaalam1991](https://github.com/mustafaalam1991))
