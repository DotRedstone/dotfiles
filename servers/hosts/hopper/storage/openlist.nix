# ---
# Module: Hopper OpenList Service
# Description: OpenList file indexing service and Nginx reverse proxy
# Scope: Host
# ---

{ ... }: {
  dot.services.openlist.enable = true;

  # 复用 Nginx 到 OpenList S3 网关的长连接，减少多线程分片下载与分片上传的本地握手开销。
  services.nginx.upstreams.openlist_s3 = {
    servers."127.0.0.1:5246" = { };
    extraConfig = ''
      keepalive 32;
      keepalive_requests 10000;
      keepalive_timeout 60s;
    '';
  };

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
        proxyPass = "http://openlist_s3";
        extraConfig = ''
          proxy_http_version 1.1;
          proxy_set_header Connection "";
          proxy_redirect off;
          proxy_buffering off;
          proxy_request_buffering off;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
        '';
      };
    };
  };
}
