#!/bin/sh
# Writes haproxy.cfg from the add-on's options and runs HAProxy.
set -eu
options=${OPTIONS:-/data/options.json}
cfg=${CFG:-/tmp/haproxy.cfg}
ip=$(jq -er '.server_ip | select(length > 0)' "$options") || {
  echo "Set server_ip to the server's Tailscale address (tailscale ip -4)."
  exit 1
}
names=$(jq -er '.hostnames | select(length > 0) | join(" ")' "$options") || {
  echo "Add at least one site to hostnames, e.g. photos.example.com."
  exit 1
}

cat > "$cfg" <<EOF
global
  log stdout format raw local0
  maxconn 500

defaults
  mode tcp
  log global
  option tcplog
  option dontlognull
  timeout connect 10s
  timeout client 1h
  timeout server 1h

frontend https
  bind 0.0.0.0:${PORT:-8443}
  # Only TLS connections for the listed sites go through; the name is read
  # from the TLS handshake, without decrypting anything.
  tcp-request inspect-delay 5s
  tcp-request content accept if { req.ssl_sni -i $names }
  tcp-request content reject
  default_backend server

backend server
  # send-proxy: tells the server the visitor's real address.
  server server $ip:${BACKEND_PORT:-443} send-proxy
EOF
exec haproxy -W -db -f "$cfg"
