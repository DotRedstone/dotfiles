# ---
# Module: Hopper OpenList Service
# Description: OpenList file indexing service and Nginx reverse proxy
# Scope: Host
# ---

{ config, ... }: {
  dot.services.openlist.enable = true;

  # 复用分片请求的上游连接，网页端仍使用 OpenList。
  services.nginx.upstreams.rclone_s3 = {
    servers."127.0.0.1:${toString config.dot.services.rcloneS3.port}" = { };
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
        proxyPass = "http://rclone_s3";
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
