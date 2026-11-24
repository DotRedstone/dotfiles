# ---
# Module: Repeater Nginx Ingress
# Description: Terminate TLS with ACME DNS-01, proxy loopback services, and forward EasyTier streams
# Scope: Host
# Notes:
# - HTTP-01 is unavailable because cloud security groups block inbound port 80 checks.
# - Stream upstreams (10.0.0.187) depend on routes learned over EasyTier.
# ---

{ config, ... }:
let
  proxyTo = port: {
    proxyPass = "http://127.0.0.1:${toString port}";
    proxyWebsockets = true;
    recommendedProxySettings = true;
  };

  virtualHost = domain: port: {
    forceSSL = true;
    http2 = true;
    sslCertificate = "/var/lib/acme/${domain}/fullchain.pem";
    sslCertificateKey = "/var/lib/acme/${domain}/key.pem";
    extraConfig = ''
      add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    '';
    locations."/" = proxyTo port;
  };
in
{
  sops.secrets."acme/CF_DNS_API_TOKEN" = { };

  sops.templates."repeater-cloudflare-acme.env" = {
    owner = "root";
    group = "acme";
    mode = "0440";
    content = ''
      CF_DNS_API_TOKEN=${config.sops.placeholder."acme/CF_DNS_API_TOKEN"}
    '';
  };

  security.acme = {
    acceptTerms = true;
    defaults = {
      email = "2724236945@qq.com";
      dnsProvider = "cloudflare";
      environmentFile = config.sops.templates."repeater-cloudflare-acme.env".path;
      dnsResolver = "1.1.1.1:53";
    };
    certs = {
      "monitor.bdot.in" = {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
      };
      "astrbot.bdot.in" = {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
      };
      "codearts.bdot.in" = {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
      };
      "c2a.bdot.in" = {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
      };
      "oj.bdot.in" = {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
      };
    };
  };

  services.nginx = {
    enable = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    clientMaxBodySize = "50m";

    streamConfig = ''
      upstream minecraft_backend {
        server 10.0.0.187:25565;
      }

      server {
        listen 25565;
        proxy_connect_timeout 5s;
        proxy_timeout 1h;
        proxy_pass minecraft_backend;
      }

      upstream voice_backend {
        server 10.0.0.187:24454;
      }

      server {
        listen 24454 udp reuseport;
        proxy_timeout 1m;
        proxy_pass voice_backend;
      }
    '';

    virtualHosts = {
      "monitor.bdot.in" = virtualHost "monitor.bdot.in" 25774;
      "astrbot.bdot.in" = virtualHost "astrbot.bdot.in" 6185;
      "oj.bdot.in" = virtualHost "oj.bdot.in" 8888;
      "c2a.bdot.in" = {
        forceSSL = true;
        http2 = true;
        sslCertificate = "/var/lib/acme/c2a.bdot.in/fullchain.pem";
        sslCertificateKey = "/var/lib/acme/c2a.bdot.in/key.pem";
        extraConfig = ''
          add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
        '';
        locations."/" = {
          proxyPass = "http://127.0.0.1:7866";
          proxyWebsockets = true;
          recommendedProxySettings = true;
          extraConfig = ''
            proxy_buffering off;
            proxy_request_buffering off;
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
          '';
        };
      };
      "codearts.bdot.in" = {
        onlySSL = true;
        http2 = true;
        listen = [
          { addr = "0.0.0.0"; port = 8443; ssl = true; }
          { addr = "[::]"; port = 8443; ssl = true; }
        ];
        sslCertificate = "/var/lib/acme/codearts.bdot.in/fullchain.pem";
        sslCertificateKey = "/var/lib/acme/codearts.bdot.in/key.pem";
        extraConfig = ''
          add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
        '';
        locations."/" = {
          proxyPass = "http://127.0.0.1:7866";
          proxyWebsockets = true;
          recommendedProxySettings = true;
          extraConfig = ''
            proxy_buffering off;
            proxy_request_buffering off;
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
          '';
        };
      };
    };
  };

  systemd.services.nginx = {
    after = [
      "easytier-repeater.service"
      "komari-server.service"
      "coding2api.service"
      "hydro.service"
    ];
    wants = [
      "easytier-repeater.service"
      "komari-server.service"
      "coding2api.service"
      "hydro.service"
    ];
  };
}
