# 通过标准输入交给 Hopper 的 bash。仅返回汇总，不传回路径、凭据和原始错误。
set -euo pipefail
rc() {
  sudo -n curl -q -fsS --noproxy '*' --max-time 6 -K /run/rclone-s3/rc.curl \
    --data "${2:-}" "http://127.0.0.1:5573/$1"
}
rc vfs/queue | jq -ec '
  (.queue // []) as $q |
  {waiting: ([$q[] | select(.uploading != true)] | length),
   active: ([$q[] | select(.uploading == true)] | length),
   retries: ([$q[].tries] | max // 0),
   temporary: ([$q[] | select(.name | split("/") | last | startswith(".rclone_temp_multipart_"))] | length),
   bytes: ([$q[].size] | add // 0)}'
rc vfs/stats | jq -ec '.diskCache | select(.erroredFiles != null) | {errored: .erroredFiles, full: .outOfSpace}'
rc core/stats | jq -ec '{throttled: ((.lastError // "") | test("HTTP response code 429|Too Many Requests|rateLimitExceeded";"i"))}'
if [[ $1 == quota ]]; then
  rc operations/about 'fs=gd:' | jq -ec 'select(.total > 0 and .used >= 0) | {total,used,free}' || true
fi
