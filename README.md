# homelab

How I run my own Linux server for personal projects: a single VPS with Docker,
a reverse proxy, a private network for everything administrative, and daily
backups. This repository documents the setup and contains **sanitized
templates**. Domains, IP addresses, hostnames and secrets are replaced by
placeholders on purpose.

## What runs on it

| Category | Examples |
|---|---|
| Own apps | an invoicing tool for a small business (frontend, API, MongoDB), a daily job search pipeline (Python, SQLite, LLM scoring) |
| Developer tools | self-hosted Git server, workflow automation, container management UI |
| Personal services | password manager, a remote MCP server for my notes |

Most services run as Docker Compose stacks under `/opt/stacks/<name>/compose.yaml`;
the job search runs as a plain cron job.

## Architecture

![Architecture: one public entry through the reverse proxy, everything administrative only in the tailnet, nightly backup pulled to my PC](docs/architecture.png)

<details><summary>Same diagram as Mermaid</summary>

```mermaid
flowchart TB
    U[Browser or app] -- "HTTPS 443" --> FW
    PC[My PC and phone<br/>in the tailnet] -- "WireGuard via Tailscale" --> FW
    subgraph VPS["VPS: Ubuntu 24.04"]
        FW["ufw: deny incoming by default"]
        NPM["Reverse proxy: Nginx Proxy Manager<br/>TLS via DNS challenge<br/>access list: tailnet only"]
        subgraph shared["Docker network npm_shared"]
            A1[App frontend]
            A2[App API]
            DB[(MongoDB)]
            G[Git server]
            P[Password manager]
        end
        BK["systemd timer: nightly backup"]
    end
    FW --> NPM
    NPM --> A1
    NPM --> G
    NPM --> P
    A1 --> A2 --> DB
    BK -- "dump and uploads" --> DB
    PC -- "pulls a copy" --> BK
```

</details>

## Access model

- **Tailnet first.** SSH is not reachable from the internet at all; it only
  listens on the Tailscale interface, with key authentication only.
- **One public entry point.** Only ports 80 and 443 are open publicly, and they
  belong to the reverse proxy. Every proxy host gets an access list that only
  allows the Tailscale address range, so a public DNS name does not mean a
  public service.
- **Admin UIs are bound to the Tailscale IP**, never to `0.0.0.0`
  (see the reverse proxy template).
- **TLS through a DNS challenge**, so certificates work for services that are
  never reachable from the internet.
- **Isolation where it matters.** The MCP server for my notes gets its own
  network and its own Tailscale node instead of joining the shared network, so
  a compromise there does not reach the other containers.

## Backups

The business app is the one thing that must not get lost:

1. A systemd timer runs every night (see [`backup/`](backup/)).
2. It dumps the database from inside the container, archives the uploaded
   files and keeps the last 14 days.
3. My PC pulls a copy off the server, so a lost VPS does not mean lost data.
4. When the backup was set up, a restore into a fresh database was tested.

## Lessons learned

These cost me real debugging time, so they are written down:

| Problem | What I learned |
|---|---|
| **Docker bypasses ufw** for published ports | Docker writes its own iptables DNAT rules. A port published as `81:81` is public even if ufw denies it. Private ports must be bound explicitly: `${TAILSCALE_IP}:81:81`. |
| **Hairpin NAT** | A container cannot reach its own published port through the host IP. When the proxy proxies its own admin UI, it has to target the internal address directly. |
| **ufw blocks bridge to native host service** | A container in a bridge network reaches a non-Docker service on the host through the bridge interface, not `tailscale0`, so "allow tailscale0" does not cover it. It needs an explicit rule from the bridge subnet. |
| **A Tailscale update suddenly caused 403s** | After an automatic update, tailnet traffic to Docker was masqueraded, so the proxy saw the Docker gateway instead of a `100.x` address and the access list blocked everyone. Fix: `tailscale set --snat-subnet-routes=false`, then reload the proxy. |
| **External Docker networks** | Compose does not create `external: true` networks. `docker network create npm_shared` has to run once before the first stack. |

## Repository layout

```
compose/reverse-proxy/   reverse proxy, admin UI on the private IP only
compose/app-example/     an app stack (frontend, API, database) behind the proxy
firewall/ufw.sh          the firewall rules as a script
backup/                  backup script plus systemd service and timer
```

## How it was built

I set this up and run it together with Claude Code: I decide what the server
should do and check every change, the agent does most of the typing and reads
logs with me when something breaks.

## License

MIT
