# Local Kubernetes

**dotfiles makes an empty cluster; os_build gives it a host; kube_local makes it a platform.**

dotfiles creates an empty k3d cluster: no CNI, nodes `NotReady`. On Linux the
host side (rootful Podman socket, logging, `kube.internal` DNS) is in the os_build
image; `kube_local` installs the platform.

## How the repos fit

![How the repos fit: the os_build image gives the rootful Podman socket and the kube.internal DNS rule; dotfiles kube-create makes the network, registry and an empty cluster; kube_local bootstrap.sh adds Gateway API CRDs, Cilium, the LB pool and BIND; Flux applies the rest from GitHub](docs/images/repos-fit.svg)

The three repos don't call each other. They agree on these values, so change both
sides together:

| Value | dotfiles / os_build | kube_local |
| --- | --- | --- |
| Cluster `dev`, context `k3d-dev` | `home/dot_config/k3d/config.yaml` | `bootstrap.sh` default argument |
| API endpoint `k3d-dev-serverlb:6443` | k3d's load balancer | `bootstrap.sh` and `infrastructure/dev/cilium/values.yaml` (`k8sServiceHost`, port) |
| Network `10.89.0.0/24`; Podman leases only `10.89.0.0/25` | `kube-create` in `home/dot_zshrc` | LB pool `10.89.0.200-250` in `overlays/local/lb-ipam.yaml`, in the upper half |
| DNS `10.89.0.250`, zone `kube.internal` | os_build `kube-internal-dns.service` | `overlays/local/dns/bind.yaml` |
| flannel, kube-proxy, servicelb, traefik, network policy off | k3s args | Cilium replaces all of them |
| Registry `k3d-registry.localhost:5000` | `kube-create` | image references, Flux image automation |

## What dotfiles and the image set up

![What dotfiles and the image set up: on the host, the rootful podman.socket, k8s-file logging, DHCP DNS ignored and kube-internal-dns; in rootful Podman, the registry on host port 5050; on network k3d-dev, the server load balancer, server-0 and three agents with EKS-style names and zones](docs/images/host-layout.svg)

| Command | Does |
| --- | --- |
| `90-podman-machine` (chezmoi, macOS) | Makes the Podman machine rootful with 8 GB. Linux uses the image's socket. |
| `30-krew` (chezmoi) | Installs the `access-matrix` and `rbac-tool` kubectl plugins. |
| `kube-create` | Network, registry, cluster, then pins the node IPs. |
| `kube-delete` | Cluster only; network and registry stay. |
| `kube-up` | Starts the registry and the cluster, then lists nodes. |
| `kube-down` | Stops the cluster and the registry. Nothing starts at boot. |

> [!NOTE]
> The k3d containers use `unless-stopped`, so a reboot with the cluster up brings
> back `server-0` alone and the API is unreachable. `kube-up` fixes it, and
> `kube-down` before a reboot keeps everything off.

> [!IMPORTANT]
> Podman gives every node a new IP on each start. etcd records `server-0`'s IP
> as its peer URL, so k3s then won't start ("not a member of the etcd cluster"),
> and Cilium keeps tunnelling to the agents' old IPs, so cross-node pod traffic
> (DNS included) times out. `kube-create` pins the IPs the nodes got. For an
> older cluster, per node: `kpodman stop <node>`,
> `kpodman network disconnect k3d-dev <node>`,
> `kpodman network connect --ip <IP> k3d-dev <node>`, `kpodman start <node>`.
> Use the server's old IP from its "Found [...]" log line. If agents moved, pin
> them where they are and run `kubectl --context k3d-dev -n kube-system rollout restart ds/cilium`.

Then switch to `kube_local` and run `./overlays/local/bootstrap.sh`.

## Decisions

### Runtime

| Decision | Why |
| --- | --- |
| Rootful Podman on every OS | Cilium loads BPF programs, and atomic Fedora disables unprivileged BPF |
| The Linux system socket is open to `wheel` | k3d runs without sudo. `kpodman` reaches it; plain `podman` is rootless and sees nothing |
| Podman from brew on macOS only | Linux uses the OS's. `DOCKER_HOST` points k3d at it |
| Podman logs to files, not journald | Its journald reader breaks k3d; `kube-create` and `kube-up` also retry while k3d waits for the server |

### Cluster shape (`home/dot_config/k3d/config.yaml`)

| Decision | Why |
| --- | --- |
| 1 server + 3 agents, server tainted `NoSchedule`, embedded etcd | Workloads see only worker nodes, as on EKS |
| EKS-style region, zone, instance-type and nodegroup labels on the agents | The labels EKS nodes carry, so scheduling reads the same |
| Workers named like EC2 (`i-0a1b2c3d4e5f60001.eu-west-2.compute.internal`), the server `controlplane` | Node names as on EKS. Containers keep k3d's names (`k3d-dev-agent-0`), so `kpodman` shows those |
| The server container's `HOSTNAME` is `controlplane` too | k3d's entrypoint uncordons and drains the node named after it |
| k3s 1.36 | A minor EKS still supports |
| API server bound to `127.0.0.1` | Only this machine reaches it. Ports 25565 and 30001-30004 are mapped to the host and reachable from the LAN |
| No shared bpffs mount | Each node gets its own, or pinned maps collide |

### Network and DNS

| Decision | Why |
| --- | --- |
| A fixed network | LB IPs and the DNS route never move |
| Podman leases container IPs from `10.89.0.0/25` only | The upper half is the cluster's (LB pool `.200-.250`). `kube-create` warns about a network made without that range; recreating it means a rebuild |
| Kubelet gets its own `resolv.conf` | No LAN search domains reach pods |
| DNS over TLS everywhere | The host, rootless and rootful containers (aardvark-dns forwards to resolved) and pods. Wired connections ignore DHCP-supplied DNS |
| `*.kube.internal` goes to `10.89.0.250` over `k3d0` only, without DoT or DNSSEC | A local zone; nothing answers until kube_local starts BIND |

### Tooling

| Tool | For |
| --- | --- |
| Flux CLI from `fluxcd/tap` | brew's `flux` is InfluxData's |
| `hubble`, `k9s`, `helm`, `cilium-cli` | The cluster. k9s gets the Flux plugins (`home/dot_config/k9s/plugins.yaml`) |
| `mkcert`, `sops`, `age`, `ko`, `kwok` | The kube_local lessons |
| `eks-node-viewer`, `iamlive` | EKS; `iamlive` shows the IAM actions a command needs |
| krew's `access-matrix`, `rbac-tool` | Reading RBAC |
| Starship's kube context | `k3d-*` in the palette's `comment` colour, anything else in `warn`, EKS ARNs shortened to `eks:<cluster>` |

On macOS the cluster runs inside a rootful `applehv` Podman machine, so the
`10.89.0.x` addresses and host DNS rule don't apply; use `kubectl port-forward`.
