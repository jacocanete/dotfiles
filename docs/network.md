# Development VM network

`home-dev` has its own address on the private `homelab-network`. Use
`10.121.16.20` for SSH and browser access both at home and away. ZeroTier uses
a direct peer path over the physical LAN when possible, so the address does not
need to change on the home network.

| Device | Address | Purpose |
|--------|---------|---------|
| Desktop | `10.121.16.18` | Approved development client |
| ProBook | `10.121.16.127` | Approved development client |
| Phone | `10.121.16.132` | SSH and mosh, and HTTPS `dev.test` client |
| `home-dev` | `10.121.16.20` | Stable SSH and browser endpoint |
| `home-dev` | `192.168.122.10` | Libvirt recovery path through `home-server` |
| `home-server` | `10.121.16.22` | Remote VM control path |
| `home-server` | `192.168.1.5` | Home LAN VM control path |

The guest firewall allows inbound traffic from the desktop and ProBook over
ZTNet. The phone can reach VM SSH on TCP 22, mosh on UDP 60000-61000, VM DNS
on TCP/UDP 53, and Traefik HTTPS on TCP 443. TCP 4096 is
still open to it, but nothing has used it since OpenCode Web was removed.
It allows only SSH from the libvirt
host and denies other inbound and routed traffic. The tracked `DOCKER-USER`
rules restrict the phone to the original host HTTPS destination, because
Docker-published ports bypass UFW's normal input rules.

`home-server-dev` connects directly to the VM over ZTNet.
`home-server-dev-recovery` reaches the private libvirt address through the host.
The VM's ED25519 host-key fingerprint is
`SHA256:CkqO/QT55NR8mecAjkSAcOEwJE3qXmWUTqyym7oBda0`; clients such as Termius
may show the ECDSA key instead, whose fingerprint is
`SHA256:wnSYSQ3shyqAsxEmsSFzjVPwPUbaMgx6DP02kh80qII`.
The guest keeps its own regular `~/.ssh/config` for its dedicated GitHub keys;
do not replace it with the workstation SSH configuration.

## Rebuild guest network access

Run these commands inside the Ubuntu guest. Each ZeroTier installation must
generate its own identity; never copy `/var/lib/zerotier-one/identity.*` between
machines.

```bash
curl -sSf https://install.zerotier.com | sudo bash
sudo zerotier-cli join b6ad79b0c8703cd4
sudo zerotier-cli info
```

Authorize the new member in ZTNet, assign the guest `10.121.16.20`, and confirm
that `sudo zerotier-cli listnetworks` reports `OK`. The current network interface
is `ztazsqtda4`; substitute the reported interface name if it differs.

After pulling the dotfiles repository in the guest, configure UFW before
running any browser-facing service:

```bash
sudo apt install ufw mosh
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw default deny routed
sudo ufw allow in on ztazsqtda4 from 10.121.16.18 comment 'desktop via ZTNet'
sudo ufw allow in on ztazsqtda4 from 10.121.16.127 comment 'ProBook via ZTNet'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 4096 proto tcp comment 'phone to OpenCode web'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 53 proto udp comment 'phone dev.test DNS'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 53 proto tcp comment 'phone dev.test DNS'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 22 proto tcp comment 'phone SSH'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 60000:61000 proto udp comment 'phone mosh'
sudo ufw allow in on enp1s0 from 192.168.122.1 to any port 22 proto tcp comment 'libvirt host recovery SSH'
sudo ufw route allow in on ztazsqtda4 from 10.121.16.18 comment 'desktop to containers'
sudo ufw route allow in on ztazsqtda4 from 10.121.16.127 comment 'ProBook to containers'
sudo install -o root -g root -m 0640 ~/dotfiles/home-dev/.local/share/home-dev/ufw-after.rules /etc/ufw/after.rules
sudo ufw --force enable
```

Verify the resulting policy with:

```bash
sudo zerotier-cli listnetworks
sudo zerotier-cli peers
sudo ufw status verbose
sudo iptables -S DOCKER-USER
```

The phone connects with Termius to `jacocanete@10.121.16.20` using key
authentication, with Mosh enabled for the host. Mosh keeps the terminal alive
across network changes and sleep. `.zshrc` opens the same
Herdr session as the desktop, in its narrow layout, so work also survives a lost
Mosh session. The guest accepts
only public-key SSH logins.

Use `ssh home-server-dev-recovery` if ZTNet or UFW configuration needs repair.
As an emergency rollback from that recovery session, run `sudo ufw disable`.

The guest firewall allows the desktop and ProBook by address, so a reinstalled
machine has a new ZeroTier identity and must be given its old address in ZTNet
before `home-dev` accepts it. Verify the VM fingerprint on first connection.

## Browser-facing projects

Bind ordinary development servers to `0.0.0.0` or `10.121.16.20` and open
`http://10.121.16.20:<port>` on an approved client. Browser-side frontend code
must not call a backend at `localhost`, because that resolves on the client.
Prefer relative `/api` requests and a frontend development proxy to a backend
that can remain VM-local.

DDEV sites use private wildcard DNS through `home-dev` and names under
`dev.test`, such as `https://wp-theme-star-engineer.dev.test`. ZTNet distributes
the `dev.test` search domain and `10.121.16.20` DNS server. The desktop and
ProBook install persistent split DNS and trust the DDEV certificate
authority with:

```bash
cd ~/Projects/jacocanete/dotfiles
./link.sh
setup-ddev-client
```

The machine must already be authorized and online in `homelab-network`. The
script exits with join instructions otherwise; it does not join or modify
NetworkManager. It discovers the ZeroTier interface, enables managed DNS,
installs a `systemd-resolved` split-DNS service, verifies the pinned DDEV CA
fingerprint, updates the system trust store, and tests the site. Normal internet
DNS remains unchanged because only `~dev.test` is routed through `home-dev`.

## Host services behind the DDEV router

A root-owned `ddev-router-firewall` reconciler inspects the live
`ddev-router` container and authorizes its current `ddev_default` address only
when its name, DDEV platform label, image family, and one-network shape match.
Its nftables set is empty on Docker errors, router absence, or event-stream loss.
The matching UFW rule allows only that address on the DDEV bridge to host TCP
`4096` and `8082`, where nothing listens at the moment. The phone's separate `DOCKER-USER` exception permits only
the original host HTTPS port to reach the Docker-published Traefik router.

Install the root artifacts after linking `home-dev`, then enable their service and
backstop timer:

```bash
sudo install -d -o root -g root -m 0755 /usr/local/libexec/ddev-router-firewall
sudo install -o root -g root -m 0755 \
  "$HOME/.local/share/home-dev/ddev-router-firewall/reconcile" \
  "$HOME/.local/share/home-dev/ddev-router-firewall/watch" \
  /usr/local/libexec/ddev-router-firewall/
sudo install -o root -g root -m 0755 \
  "$HOME/.local/share/home-dev/ddev-router-firewall/ufw-after.init" \
  /etc/ufw/after.init
sudo install -o root -g root -m 0644 \
  "$HOME/.local/share/home-dev/ddev-router-firewall/"*.service \
  "$HOME/.local/share/home-dev/ddev-router-firewall/"*.timer \
  /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ddev-router-firewall.service \
  ddev-router-firewall-events.service \
  ddev-router-firewall-reconcile.timer
sudo ufw reload
```
