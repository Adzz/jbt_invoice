// When the page is served by server.js on this computer, save to the project folder.
// It stands in for the storage and download features that Claude provides to the artifact.
if (!window.claude && /^(localhost|127\.0\.0\.1)$/.test(location.hostname)) {
  const call = async (method, url, body, type) => {
    let r;
    try { r = await fetch(url, { method, body, headers: { 'X-JBT': '1', 'Content-Type': type || 'application/json' } }); }
    catch { throw { code: 'unavailable', message: 'The invoice maker is not running' }; }
    if (!r.ok) throw { code: r.status >= 500 ? 'unavailable' : 'invalid_argument', message: await r.text() };
    return r.json();
  };
  const state = fetch('/api/state').then(r => { if (!r.ok) throw { code: 'unavailable' }; return r.json(); });
  const meta = { fromCache: false, hasPendingWrites: false };
  const snap = (id, v) => ({ id, exists: v !== undefined, data: () => v, metadata: meta });
  const url = p => p === 'settings/business' ? '/api/business' : '/api/' + p;
  const db = {
    doc: p => ({
      set: v => call('PUT', url(p), JSON.stringify(v)),
      delete: () => call('DELETE', url(p)),
      onSnapshot: (next, error) => { state.then(s => next(snap('business', s.business)), error); },
    }),
    collection: () => ({
      onSnapshot: (next, error) => { state.then(s => next({ docs: Object.entries(s.invoices).map(([id, v]) => snap(id, v)), metadata: meta }), error); },
    }),
  };
  const downloads = {
    save: async ({ filename, data }) => ({ status: 'saved', ...(await call('POST', '/api/pdf?name=' + encodeURIComponent(filename), data, 'application/pdf')) }),
  };
  window.claude = { use: async name => name === 'db' ? db : name === 'downloads' ? downloads : null };
}
