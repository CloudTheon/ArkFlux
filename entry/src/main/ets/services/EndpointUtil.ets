/**
 * Endpoint 归一化
 * 用户填写的 Endpoint 可能已包含 /v1（如 https://api.deepseek.com/v1），
 * 直接拼 /v1/xxx 会变成 /v1/v1/xxx 导致 404。
 */

/** 去掉末尾斜杠与末尾的 /v1，得到服务根地址 */
export function baseUrl(endpoint: string): string {
  let e = endpoint.trim();
  while (e.length > 1 && e.endsWith('/')) {
    e = e.substring(0, e.length - 1);
  }
  if (e.endsWith('/v1')) {
    e = e.substring(0, e.length - 3);
  }
  return e;
}

/** 拼接 OpenAI 兼容接口路径，path 形如 'chat/completions' 或 'models' */
export function apiUrl(endpoint: string, path: string): string {
  const base = baseUrl(endpoint);
  const p = path.startsWith('/') ? path.substring(1) : path;
  return `${base}/v1/${p}`;
}
