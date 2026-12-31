(function () {
  function show(msg) {
    try {
      // Keep diagnostics from covering the app after its own UI has mounted.
      var app = document.getElementById('app');
      if (app && app.childElementCount > 0) return;
      var pre = document.getElementById('preloader');
      if (pre) pre.style.display = 'none';
      var existing = document.getElementById('boot-fix-overlay');
      if (existing) { existing.querySelector('.msg').textContent = msg; return; }
      var d = document.createElement('div');
      d.id = 'boot-fix-overlay';
      d.style.cssText = 'position:fixed;inset:0;z-index:999999;background:#111;color:#fff;font:14px/1.4 Arial,sans-serif;padding:24px;overflow:auto;';
      d.innerHTML = '<div style="max-width:900px;margin:0 auto"><h2 style="margin:0 0 12px">Blacket local boot diagnostic</h2>' +
        '<p style="margin:0 0 12px;color:#ccc">The game is taking too long or hit an error. This local copy needs the mock server and may still not fully match the original backend.</p>' +
        '<pre class="msg" style="white-space:pre-wrap;background:#1b1b1b;border:1px solid #333;padding:12px;border-radius:8px"></pre>' +
        '<p style="margin-top:12px;color:#ccc">Check DevTools Console/Network for the first failing request. Make sure you opened <code>http://localhost:8080/</code> via run-server.bat.</p></div>';
      d.querySelector('.msg').textContent = msg;
      document.body.appendChild(d);
    } catch (e) { /* ignore */ }
  }

  window.addEventListener('error', function (e) {
    var m = (e && e.message) ? e.message : String(e);
    var src = (e && e.filename) ? ('\n' + e.filename + ':' + e.lineno + ':' + e.colno) : '';
    show('Error: ' + m + src);
  });
  window.addEventListener('unhandledrejection', function (e) {
    var r = e && e.reason;
    var m = (r && (r.stack || r.message)) ? (r.stack || r.message) : String(r);
    show('Unhandled promise rejection: ' + m);
  });

  setTimeout(function () {
    var pre = document.getElementById('preloader');
    if (pre && getComputedStyle(pre).display !== 'none') {
      show('Still loading after 8 seconds. The frontend boot likely failed due to a missing/mismatched mock API response. Open DevTools Network and look for a red /api request.');
    }
  }, 8000);
})();
