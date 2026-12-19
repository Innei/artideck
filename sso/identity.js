// Injected into the top-level viewer HTML by sso/proxy.mjs. Shows the verified
// SSO identity and a logout control, and flips to an expired state when the
// session ends (API 401 or the WebSocket closing with the proxy's 4401).
// Provider-specific wording arrives in <script data-sso-provider-name="...">;
// this file stays provider-agnostic.
(() => {
  if (window.__artideckSsoIdentityLoaded) return;
  window.__artideckSsoIdentityLoaded = true;
  if (window.top !== window.self) return;

  const script = document.currentScript;
  const providerName = script?.dataset.ssoProviderName || 'SSO';
  const loginUrl = '/oauth/login?' + new URLSearchParams({ return_to: location.pathname + location.search + location.hash });
  const originalFetch = window.fetch.bind(window);
  const OriginalWebSocket = window.WebSocket;
  let authExpired = false;
  let label;
  let logout;
  let profile;
  let emailTooltip;
  let expiryTimer;

  function expired() {
    authExpired = true;
    profile?.classList.remove('has-email');
    if (label) { label.textContent = 'Session expired · sign in again'; label.href = loginUrl; label.removeAttribute('aria-disabled'); }
    if (logout) logout.hidden = true;
    clearTimeout(expiryTimer);
  }

  if (typeof OriginalWebSocket === 'function') {
    const inertSocket = (url) => ({
      url: String(url),
      readyState: OriginalWebSocket.CLOSED,
      bufferedAmount: 0,
      extensions: '',
      protocol: '',
      binaryType: 'blob',
      onopen: null,
      onmessage: null,
      onerror: null,
      onclose: null,
      send() {},
      close() {},
      addEventListener() {},
      removeEventListener() {},
      dispatchEvent() { return false; },
    });
    const GuardedWebSocket = function WebSocket(url, protocols) {
      let target;
      try { target = new URL(String(url), location.href); } catch {}
      const isViewerWs = target && target.host === location.host && target.pathname === '/ws';
      if (isViewerWs && authExpired) return inertSocket(url);
      const ws = protocols === undefined ? new OriginalWebSocket(url) : new OriginalWebSocket(url, protocols);
      if (isViewerWs) {
        ws.addEventListener('close', (event) => { if (event.code === 4401) expired(); });
      }
      return ws;
    };
    GuardedWebSocket.prototype = OriginalWebSocket.prototype;
    Object.defineProperties(GuardedWebSocket, {
      CONNECTING: { value: OriginalWebSocket.CONNECTING },
      OPEN: { value: OriginalWebSocket.OPEN },
      CLOSING: { value: OriginalWebSocket.CLOSING },
      CLOSED: { value: OriginalWebSocket.CLOSED },
    });
    window.WebSocket = GuardedWebSocket;
  }
  window.fetch = async (...args) => {
    const response = await originalFetch(...args);
    if (response.status === 401 && new URL(response.url, location.origin).origin === location.origin) expired();
    return response;
  };

  async function mount() {
    const host = document.createElement('div');
    host.id = 'artideck-sso-identity-root';
    const root = host.attachShadow({ mode: 'open' });
    const style = document.createElement('style');
    style.textContent = `
      :host { all: initial; font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; }
      .badge { position: fixed; left: 14px; bottom: 14px; z-index: 2147483000; display: flex; align-items: center; gap: 10px; padding: 7px 11px; border-radius: 999px; border: 1px solid rgba(15,23,42,.12); background: rgba(255,255,255,.94); color: #1f2937; box-shadow: 0 2px 10px rgba(15,23,42,.08); font-size: 12px; }
      a { color: inherit; max-width: min(300px,60vw); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-decoration: none; }
      a[href] { color: #245bdb; text-decoration: underline; }
      .profile { position: relative; display: flex; min-width: 0; }
      .email { position: absolute; left: 0; bottom: calc(100% + 14px); width: max-content; max-width: min(340px, calc(100vw - 50px)); box-sizing: border-box; padding: 9px 12px; border-radius: 8px; border: 1px solid #dce1e8; background: #fff; color: #1f2937; box-shadow: 0 3px 14px rgba(15,23,42,.14); font-size: 12px; line-height: 1.5; overflow-wrap: anywhere; visibility: hidden; }
      .has-email:hover .email, .has-email:focus-within .email { visibility: visible; }
      .email::after { content: ''; position: absolute; left: 0; right: 0; top: 100%; height: 15px; }
      button { border: 0; background: transparent; color: #526071; cursor: pointer; font: inherit; padding: 2px; }
      button:focus-visible, a:focus-visible { outline: 2px solid #3370ff; outline-offset: 3px; }
      @media (prefers-color-scheme: dark) { .badge { background: rgba(24,24,27,.94); color: #f4f4f5; border-color: rgba(255,255,255,.14); } .email { background: #27272a; color: #f4f4f5; border-color: #52525b; } button { color: #cbd5e1; } a[href] { color: #93b4ff; } }
    `;
    const badge = document.createElement('div');
    badge.className = 'badge';
    label = document.createElement('a');
    label.tabIndex = 0;
    label.textContent = 'Reading SSO identity…';
    label.setAttribute('aria-disabled', 'true');
    logout = document.createElement('button');
    logout.type = 'button';
    logout.textContent = 'Sign out';
    logout.hidden = true;
    logout.addEventListener('click', async () => {
      logout.disabled = true;
      try {
        const response = await originalFetch('/oauth/logout', { method: 'POST' });
        if (!response.ok) throw new Error('Logout failed');
        location.replace('/oauth/logged-out');
      } catch { logout.disabled = false; logout.textContent = 'Sign out failed · retry'; }
    });
    profile = document.createElement('span');
    profile.className = 'profile';
    emailTooltip = document.createElement('span');
    emailTooltip.className = 'email';
    emailTooltip.id = 'artideck-sso-profile-email';
    emailTooltip.setAttribute('role', 'tooltip');
    label.setAttribute('aria-describedby', emailTooltip.id);
    profile.append(label, emailTooltip);
    badge.append(profile, logout);
    root.append(style, badge);
    document.body.appendChild(host);
    try {
      const response = await originalFetch('/oauth/me');
      if (response.status === 401) { expired(); return; }
      if (!response.ok) throw new Error('Identity unavailable');
      const { user, expiresAt } = await response.json();
      label.textContent = user.name;
      label.setAttribute('aria-label', `${user.name} · ${providerName} SSO`);
      emailTooltip.textContent = user.email;
      profile.classList.add('has-email');
      logout.hidden = false;
      expiryTimer = setTimeout(expired, Math.max(0, expiresAt - Date.now()));
    } catch { label.textContent = 'Identity unavailable · refresh'; }
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', mount, { once: true });
  else mount();
})();
