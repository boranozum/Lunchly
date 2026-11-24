// Serves /media/* (see run_worker_first in wrangler.jsonc) with HTTP byte ranges.
// Workers static assets answer every request with the whole file, and Safari on
// iOS won't play an <video> source that doesn't return 206 for a Range request.
export default {
  async fetch(request, env) {
    const range = request.headers.get("Range");
    const asset = await env.ASSETS.fetch(new Request(request.url, { method: "GET" }));
    if (asset.status !== 200) return asset;

    const headers = new Headers(asset.headers);
    headers.set("Accept-Ranges", "bytes");
    const m = range && /^bytes=(\d*)-(\d*)$/.exec(range.trim());
    if (!m) {
      return new Response(request.method === "HEAD" ? null : asset.body, { status: 200, headers });
    }

    const body = await asset.arrayBuffer();
    const size = body.byteLength;
    let start, end;
    if (m[1] === "") {
      // Suffix range: the last N bytes.
      start = Math.max(0, size - Number(m[2]));
      end = size - 1;
    } else {
      start = Number(m[1]);
      end = m[2] === "" ? size - 1 : Math.min(Number(m[2]), size - 1);
    }
    if (start >= size || start > end) {
      headers.set("Content-Range", `bytes */${size}`);
      headers.delete("Content-Length");
      return new Response(null, { status: 416, headers });
    }

    headers.set("Content-Range", `bytes ${start}-${end}/${size}`);
    headers.set("Content-Length", String(end - start + 1));
    return new Response(request.method === "HEAD" ? null : body.slice(start, end + 1), { status: 206, headers });
  },
};
