// Cloudflare Pages : sert le dossier public/ du dépôt GitHub (public).
// Un changement envoyé sur la branche main apparaît sur le site en quelques minutes.
const SOURCE = 'https://raw.githubusercontent.com/midium-aerende/tsipy-kanety/main/public';
const TYPES = {
  html: 'text/html; charset=utf-8', txt: 'text/plain; charset=utf-8',
  webp: 'image/webp', png: 'image/png', woff2: 'font/woff2',
};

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
    return new Response(request.method === 'HEAD' ? null : res.body, {
      headers: {
        'Content-Type': type,
        'Cache-Control': `public, max-age=${maxAge}`,
        'X-Content-Type-Options': 'nosniff',
      },
    });
  },
};
