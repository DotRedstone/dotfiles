# ---
# Module: Hopper OpenList Service
# Description: OpenList file indexing service and Nginx reverse proxy
# Scope: Host
# ---

{ ... }: {
  dot.services.openlist.enable = true;

  services.nginx.virtualHosts = {
    "openlist.bdot.in" = {
      serverAliases = [ "openlist-origin.bdot.in" ];
      extraConfig = "client_max_body_size 0;";
      locations."/" = {
        proxyPass = "http://127.0.0.1:5244";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_buffering off;
          proxy_request_buffering off;
        '';
      };
    };

    # OpenList S3 协议网关（127.0.0.1:5246），通过 Cloudflare SaaS 优选回源提供服务
    "s3.bdot.in" = {
      serverAliases = [ "s3-origin.bdot.in" ];
      extraConfig = ''
        client_max_body_size 0;

        # S3 客户端使用 HEAD 的 Content-Length 校验上传后的对象大小。
        gzip off;
        gzip_static off;
        add_header Cache-Control "no-transform" always;
      '';
      locations."/" = {
        proxyPass = "http://127.0.0.1:5246";
        extraConfig = ''
          proxy_http_version 1.1;
          proxy_redirect off;
          proxy_buffering off;
          proxy_request_buffering off;
          proxy_read_timeout 300s;
          proxy_send_timeout 300s;
        '';
      };
    };
  };
}
