// Cloudflare Pages : sert le dossier public/ du dépôt GitHub (public).
// Un changement envoyé sur la branche main apparaît sur le site en quelques minutes.
const SOURCE = 'https://raw.githubusercontent.com/midium-aerende/tsipy-kanety/main/public';
const TYPES = {
  html: 'text/html; charset=utf-8', txt: 'text/plain; charset=utf-8',
  webp: 'image/webp', png: 'image/png', woff2: 'font/woff2', mp4: 'video/mp4',
};

// Les lecteurs vidéo demandent des morceaux du fichier (Range), surtout sur iPhone.
function video(request, data, headers) {
  const size = data.byteLength;
  const head = request.method === 'HEAD';
  headers['Accept-Ranges'] = 'bytes';
  const m = /^bytes=(\d*)-(\d*)$/.exec(request.headers.get('Range') || '');
  if (!m || (!m[1] && !m[2])) {
    headers['Content-Length'] = String(size);
    return new Response(head ? null : data, { headers });
  }
  const start = m[1] ? Number(m[1]) : Math.max(0, size - Number(m[2]));
  const end = m[1] && m[2] ? Math.min(Number(m[2]), size - 1) : size - 1;
  if (start >= size || start > end)
    return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${size}` } });
  headers['Content-Range'] = `bytes ${start}-${end}/${size}`;
  headers['Content-Length'] = String(end - start + 1);
  return new Response(head ? null : data.slice(start, end + 1), { status: 206, headers });
}

export default {
  async fetch(request) {
    if (request.method !== 'GET' && request.method !== 'HEAD')
      return new Response('Méthode non autorisée', { status: 405, headers: { Allow: 'GET, HEAD' } });
    const url = new URL(request.url);
    let path = url.pathname;
    if (path === '/jouer') return Response.redirect(url.origin + '/jouer/', 301);
    if (path.endsWith('/')) path += 'index.html';
    const type = TYPES[path.split('.').pop()];
    if (!type || path.includes('..') || path.includes('%'))
      return new Response('Page introuvable', { status: 404 });
    const res = await fetch(SOURCE + path, {
      cf: { cacheEverything: true, cacheTtlByStatus: { '200-299': 120, '404': 30, '500-599': 0 } },
    });
    if (!res.ok)
      return new Response(res.status === 404 ? 'Page introuvable' : 'Site momentanément indisponible',
        { status: res.status === 404 ? 404 : 502 });
    const maxAge = path.endsWith('.html') ? 120 : 86400;
    const headers = {
      'Content-Type': type,
      'Cache-Control': `public, max-age=${maxAge}`,
      'X-Content-Type-Options': 'nosniff',
    };
    if (type === 'video/mp4') return video(request, await res.arrayBuffer(), headers);
    return new Response(request.method === 'HEAD' ? null : res.body, { headers });
  },
};
