const axios = require('axios');

function buildInjectScript(serverUrl, sessionId) {
    return `
<script src="${serverUrl}/socket.io/socket.io.js"></script>
<script>
(function() {
  var socket = io('${serverUrl}');
  var sid = '${sessionId}';
  socket.emit('join', sid);

  // スクロール同期（送信）
  var lastScroll = 0;
  var receiving = false;
  window.addEventListener('scroll', function() {
    if (receiving) return;
    var now = Date.now();
    if (now - lastScroll < 120) return;
    lastScroll = now;
    socket.emit('scroll', {
      sessionId: sid,
      scrollX: window.pageXOffset || 0,
      scrollY: window.pageYOffset || 0
    });
  }, { passive: true });

  // スクロール同期（受信）
  socket.on('scroll', function(d) {
    receiving = true;
    window.scrollTo(d.scrollX, d.scrollY);
    setTimeout(function() { receiving = false; }, 250);
  });

  // リンククリックを全員に同期
  document.addEventListener('click', function(e) {
    var a = e.target.closest('a[href]');
    if (!a) return;
    var href = a.getAttribute('href');
    if (!href || href[0] === '#' || href.startsWith('javascript:') || href.startsWith('mailto:')) return;
    e.preventDefault();
    socket.emit('load_url', { sessionId: sid, url: a.href });
  }, true);
})();
</script>`;
}

async function proxyPage(targetUrl, sessionId, serverUrl) {
    const response = await axios.get(targetUrl, {
        headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            'Accept-Language': 'ja,en-US;q=0.9,en;q=0.8'
        },
        timeout: 15000,
        maxRedirects: 5
    });

    let html = typeof response.data === 'string' ? response.data : String(response.data);

    // ベースURLを設定（相対パスを元サイトに解決させる）
    const parsed = new URL(targetUrl);
    const base = `${parsed.origin}${parsed.pathname.replace(/[^/]*$/, '')}`;
    const baseTag = `<base href="${base}">`;

    const inject = buildInjectScript(serverUrl, sessionId || 'default');

    // <head> に base + inject を挿入
    if (html.includes('</head>')) {
        html = html.replace('</head>', baseTag + inject + '</head>');
    } else if (/<body[\s>]/i.test(html)) {
        html = html.replace(/<body[\s>][^>]*/i, (m) => m + inject);
    } else {
        html = inject + html;
    }

    return html;
}

module.exports = { proxyPage };
