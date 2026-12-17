const $ = id => document.getElementById(id);
let token = sessionStorage.getItem('botrix_t') || "";

async function api(path, opt = {}) {
  const r = await fetch(SUPABASE_URL + path, {
    ...opt,
    headers: {
      apikey: SUPABASE_KEY,
      'Content-Type': 'application/json',
      ...(token && { Authorization: 'Bearer ' + token }),
      ...opt.headers
    }
  });
  const t = await r.text();
  if (!r.ok) throw { status: r.status, body: t };
  return t ? JSON.parse(t) : null;
}

function el(tag, props = {}, ...kids) {
  const e = Object.assign(document.createElement(tag), props);
  e.append(...kids);
  return e;
}

const say = t => { if ($('msg')) $('msg').textContent = t; };

function logout(text = "") {
  token = "";
  sessionStorage.removeItem('botrix_t');
  $('app').hidden = true;
  $('login').hidden = false;
  say(text);
}

function auth(check, denied, start) {
  const enter = async () => {
    try {
      if (!await check()) { logout(denied); return; }
      $('login').hidden = true;
      $('app').hidden = false;
      say('');
      start();
    } catch (e) {
      logout(e.status === 401 ? 'Your session ended. Sign in again.' : 'Sign-in could not finish. Check that upgrade.sql has been run.');
    }
  };
  $('login').onsubmit = async e => {
    e.preventDefault();
    token = "";
    try {
      const s = await api('/auth/v1/token?grant_type=password', {
        method: 'POST',
        body: JSON.stringify({ email: $('em').value, password: $('pw').value })
      });
      token = s.access_token;
      sessionStorage.setItem('botrix_t', token);
      $('pw').value = '';
      await enter();
    } catch (_) {
      logout('Check your email and password.');
    }
  };
  $('out').onclick = () => logout();
  if (token) enter();
}

function requestsView(box, canDelete) {
  let rows = [];
  const q = el('input', { placeholder: 'Search by name, phone or type...', type: 'search', style: 'flex:1;min-width:190px' });
  const f = el('select', {},
    el('option', { value: 'new', textContent: 'New only' }),
    el('option', { value: 'done', textContent: 'Done only' }),
    el('option', { value: 'all', textContent: 'All requests' })
  );
  const kpis = el('div', { className: 'kpi-grid' });
  const list = el('div', { className: 'stack' });
  const act = async fn => { try { await fn(); await load(); } catch (_) { say('That did not work. Try again.'); } };

  const csv = () => {
    const cell = v => { v = String(v ?? ''); if (/^[=+\-@]/.test(v)) v = "'" + v; return '"' + v.replace(/"/g, '""') + '"'; };
    const data = [['Date', 'Name', 'Phone', 'Request', 'Details', 'Done'], ...rows.map(x => [new Date(x.created_at).toLocaleString('en-GB'), x.name, x.phone, x.kind, x.details, x.done ? 'Yes' : 'No'])];
    const a = el('a', { href: URL.createObjectURL(new Blob(['\ufeff' + data.map(r => r.map(cell).join(',')).join('\n')], { type: 'text/csv' })), download: 'botrix-requests.csv' });
    a.click();
  };

  const draw = () => {
    const newCount = rows.filter(x => !x.done).length;
    const doneCount = rows.filter(x => x.done).length;
    kpis.replaceChildren(
      el('div', { className: 'kpi new' }, el('span', { textContent: 'New Requests' }), el('strong', { textContent: newCount })),
      el('div', { className: 'kpi done-k' }, el('span', { textContent: 'Completed' }), el('strong', { textContent: doneCount })),
      el('div', { className: 'kpi' }, el('span', { textContent: 'Total' }), el('strong', { textContent: rows.length }))
    );

    const s = q.value.trim().toLowerCase();
    const shown = rows.filter(x => (f.value === 'all' || x.done === (f.value === 'done')) && (x.name + x.phone + x.kind + (x.details || '')).toLowerCase().includes(s));

    list.replaceChildren(...shown.map(x => {
      let n = x.phone.replace(/\D/g, '');
      if (n.startsWith('0')) n = '2' + n;
      const waText = encodeURIComponent(`أهلاً ${x.name}، بنتواصل معاك من Botrix بخصوص طلبك: ${x.kind}`);
      const bar = el('div', { className: 'row' },
        el('button', {
          textContent: x.done ? 'Mark as new' : 'Mark as done',
          onclick: () => act(() => api('/rest/v1/requests?id=eq.' + x.id, { method: 'PATCH', body: JSON.stringify({ done: !x.done }) }))
        }),
        el('a', { className: 'btn ghost', href: 'tel:' + x.phone.replace(/[^\d+]/g, ''), textContent: 'Call' }),
        el('a', { className: 'btn ghost', href: `https://wa.me/${n}?text=${waText}`, target: '_blank', rel: 'noopener', textContent: 'WhatsApp' })
      );
      if (canDelete) bar.append(el('button', {
        className: 'danger',
        textContent: 'Delete',
        onclick: () => confirm('Delete this request for good?') && act(() => api('/rest/v1/requests?id=eq.' + x.id, { method: 'DELETE' }))
      }));

      return el('article', { className: 'card stack' + (x.done ? ' done' : '') },
        el('div', { className: 'row', style: 'justify-content:space-between' },
          el('h3', { textContent: x.kind }),
          el('span', { className: 'badge' + (x.done ? '' : ' led'), textContent: x.done ? 'Done' : 'New' })
        ),
        el('p', { style: 'color:var(--fg);font-weight:700;margin:0', textContent: x.name + ' · ' + x.phone }),
        x.details ? el('p', { textContent: x.details }) : '',
        el('p', { style: 'font-size:0.85rem', textContent: new Date(x.created_at).toLocaleString('en-GB') }),
        bar
      );
    }));
    if (!shown.length) list.append(el('div', { className: 'card' }, el('p', { style: 'margin:0', textContent: 'No requests found here.' })));
  };

  async function load() {
    if (!token) return;
    try {
      rows = await api('/rest/v1/requests?select=*&order=created_at.desc');
      draw();
    } catch (e) {
      e.status === 401 ? logout('Your session ended. Sign in again.') : say('Could not load requests.');
    }
  }

  q.oninput = f.onchange = draw;
  box.replaceChildren(
    kpis,
    el('div', { className: 'card row' }, q, f, el('button', { className: 'ghost', textContent: 'Refresh', onclick: load }), el('button', { className: 'ghost', textContent: 'Export CSV', onclick: csv })),
    list
  );
  load();
  setInterval(load, 30000);
}