# IPv4 relay

Makes HTTPS sites on a server without a public IPv4 address (CGNAT) reachable
over IPv4, through a Home Assistant whose router does have one:

    visitor -> router :443 -> Home Assistant :8443 -> Tailscale -> server :443

HAProxy reads only the site's name from the TLS handshake and passes the
connection through unopened, so certificates and passwords stay on the server.
Connections for any other name are refused.

## The server must accept PROXY protocol

Each connection starts with a PROXY protocol v1 header holding the visitor's
real address. The server must accept that header, and only from your tailnet.
In Caddy's global options:

    servers :443 {
      listener_wrappers {
        proxy_protocol {
          allow 100.64.0.0/10
        }
        tls
      }
    }

Firewall-level bans (e.g. fail2ban with iptables) can't stop relayed visitors,
because their packets come from Home Assistant. Block them in the web server.

## Setup

1. In the Tailscale add-on, turn off `userspace_networking`, or this add-on
   can't reach the tailnet.
2. Set `server_ip` to the server's Tailscale address (`tailscale ip -4`) and
   `hostnames` to the sites to pass through. Start the add-on.
3. Test it from the same network or the tailnet; this should print 200:

       curl -sS -o /dev/null -w '%{http_code}\n' \
         --connect-to ::<home-assistant-ip>:8443 https://photos.example.com

4. Only then, forward TCP 443 on the router to Home Assistant, port 8443.
5. Point the sites' DNS A records at the router's public IPv4 address.
