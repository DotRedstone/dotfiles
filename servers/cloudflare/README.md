# Cloudflare Edge

这里存放 Cloudflare 边缘侧的部署适配。它与各台 NixOS 主机配置分离：服务器
负责直连节点和应用，Worker 负责经 Cloudflare 的代理入口与订阅。

- `edge-worker/`：固定独立 `edge-proxy-worker` 提交，提供此部署的参数、SOPS 引用
  与路由器适配。通用源码和测试由独立项目维护。
- Cloudflare API Token、R2 密钥、UUID 和密码不得提交到 Git。
- Worker 变更先在灰度入口验证，保留旧 provider 作为回退路径。

详细部署、回滚和路由器优选 IP 上传方法见
[edge-worker/README.md](./edge-worker/README.md)。

## OpenList S3

`s3.bdot.in` 通过 `bdot.in` 区域的 Cloudflare for SaaS（回源 `sg-origin.bdot.in`）提供
全设备直连入口，DNS 记录为 `CNAME s3.bdot.in -> s3-cf.bdot.in`（`proxied=false`，TTL 60s），
`s3-cf.bdot.in` 维护经国内直连 HTTPS 443 实测验证的 Cloudflare 东京（`NRT`）双向优选 IPv4 池
（`108.162.198.0/24`），避免共享 CNAME 落入下行或上行受限的线路；回退时只需将 `s3.bdot.in`
CNAME 改回 `cdn.bdot.in`。

`bdot.in` 区域的 Cache Rule `OpenList S3: preserve signed HTTP methods`
对 `s3.bdot.in` 和 `s3-origin.bdot.in` 禁用边缘缓存。Cloudflare 会将符合缓存条件
的 `HEAD` 请求转换为 `GET` 回源，导致已签名的 S3 请求验签失败。
[Hopper 的 S3 反代](../hosts/hopper/storage/openlist.nix)关闭响应压缩并启用上游
`keepalive`，以保留客户端校验对象大小所需的 `Content-Length` 并提升并发分片吞吐。
