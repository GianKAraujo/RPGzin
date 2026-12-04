/* Sincroniza a ficha com o Supabase.
   Cada ficha ganha um id e uma chave secreta (o "código da ficha").
   Sem config.js preenchido, a ficha continua funcionando só no navegador. */
(function () {
  const CFG = window.UZ_CONFIG || {};
  const ON = !!(CFG.url && CFG.anonKey);
  const TIPO = window.UZ_TIPO || 'local';
  const UZ = window.UZ;
  if (!UZ) return;

  /* ---------- API ---------- */
  async function rpc(fn, body) {
    const r = await fetch(CFG.url.replace(/\/$/, '') + '/rest/v1/rpc/' + fn, {
      method: 'POST',
      headers: Object.assign({ apikey: CFG.anonKey, 'Content-Type': 'application/json' }, /^eyJ/.test(CFG.anonKey) ? { Authorization: 'Bearer ' + CFG.anonKey } : {}),
      body: JSON.stringify(body)
    });
    const txt = await r.text();
    let data = null; try { data = txt ? JSON.parse(txt) : null } catch (e) { data = txt }
    if (!r.ok) throw new Error((data && (data.message || data.hint)) || ('Erro ' + r.status));
    return data;
  }
  const rnd = n => { const a = new Uint8Array(n); crypto.getRandomValues(a); return Array.from(a, b => 'abcdefghijkmnpqrstuvwxyz23456789'[b % 32]).join('') };
  const uuid = () => crypto.randomUUID ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, c => { const r = Math.random() * 16 | 0; return (c === 'x' ? r : (r & 3 | 8)).toString(16) });
  const codeOf = c => c.cloud ? c.cloud.id + '.' + c.cloud.key : '';
  const strip = c => { const o = JSON.parse(JSON.stringify(c)); delete o.cloud; return o };

  /* ---------- interface ---------- */
  const css = document.createElement('style');
  css.textContent = `
  #uz-btn .st{font-size:13px;color:var(--dim);margin-left:6px}
  #uz-btn.err .st{color:var(--red)}
  #uz-dlg{background:var(--panel);color:var(--ink);border:1px solid var(--line);border-radius:6px;max-width:min(520px,92vw);padding:22px}
  #uz-dlg::backdrop{background:#000a}
  #uz-dlg h2{margin-bottom:6px}
  #uz-dlg .code{font-family:ui-monospace,Menlo,monospace;font-size:14px;word-break:break-all;background:#100f0d;border:1px solid var(--line);border-radius:4px;padding:10px;margin:8px 0}
  #uz-dlg .row2{display:flex;gap:8px;flex-wrap:wrap;margin-top:8px}
  #uz-dlg input{width:100%}
  #uz-dlg hr{border:0;border-top:1px solid var(--line);margin:18px 0}`;
  document.head.appendChild(css);

  const anchor = document.getElementById('exportbtn');
  const btn = document.createElement('button');
  btn.id = 'uz-btn'; btn.type = 'button';
  btn.innerHTML = 'Nuvem<span class="st"></span>';
  if (anchor) anchor.parentElement.insertBefore(btn, anchor);

  const dlg = document.createElement('dialog');
  dlg.id = 'uz-dlg';
  document.body.appendChild(dlg);

  function status(t, err) { btn.querySelector('.st').textContent = t ? '· ' + t : ''; btn.classList.toggle('err', !!err) }

  function renderDlg() {
    const C = UZ.C;
    if (!ON) {
      dlg.innerHTML = `<h2>Nuvem</h2><p class="dim">A nuvem não está configurada neste site. A ficha fica salva só neste navegador. Use “Backup” pra guardar uma cópia.</p><div class="row2"><button class="prim" data-x>Fechar</button></div>`;
      return;
    }
    const code = C ? codeOf(C) : '';
    dlg.innerHTML = `<h2>Nuvem</h2>
      <p class="dim">Sua ficha é salva automaticamente e o mestre consegue ver.</p>
      ${C ? (code ? `<span class="lab">Código desta ficha</span><div class="code" id="uz-code">${code}</div>
      <p class="dim small">Guarde esse código. Ele abre a ficha em outro celular ou computador. Não mande pra ninguém além do mestre.</p>
      <div class="row2"><button id="uz-copy">Copiar código</button><button id="uz-now">Salvar agora</button></div>`
        : `<p class="dim small">Esta ficha ainda não foi pra nuvem.</p><div class="row2"><button id="uz-now" class="prim">Enviar agora</button></div>`) : ''}
      <hr>
      <label><span class="lab">Abrir ficha de outro aparelho</span><input id="uz-in" placeholder="cole o código aqui" autocomplete="off"></label>
      <div class="row2"><button id="uz-load">Abrir</button></div>
      <hr>
      <label><span class="lab">Trazer ficha do arquivo antigo</span><textarea id="uz-bk" placeholder="no arquivo antigo: Copiar backup, e cole aqui" style="min-height:90px"></textarea></label>
      <div class="row2"><button id="uz-imp">Trazer ficha</button><button class="ghost" data-x>Fechar</button></div>`;
  }

  btn.onclick = () => { renderDlg(); dlg.showModal() };
  const es = document.querySelector('#emptystate [data-go="criar"]');
  if (es && ON) {
    const b2 = document.createElement('button');
    b2.type = 'button'; b2.style.marginLeft = '8px';
    b2.textContent = 'Já tenho ficha';
    b2.onclick = () => { renderDlg(); dlg.showModal() };
    es.after(b2);
  }
  dlg.addEventListener('click', async e => {
    if (e.target === dlg || e.target.closest('[data-x]')) { dlg.close(); return }
    if (e.target.id === 'uz-copy') { try { await navigator.clipboard.writeText(codeOf(UZ.C)); UZ.toast('Código copiado') } catch (er) { getSelection().selectAllChildren(document.getElementById('uz-code')) } }
    if (e.target.id === 'uz-now') { last = ''; await push(); renderDlg() }
    if (e.target.id === 'uz-load') await loadCode(document.getElementById('uz-in').value.trim());
    if (e.target.id === 'uz-imp') importBackup(document.getElementById('uz-bk').value.trim());
  });

  /* ---------- envio ---------- */
  let timer = null, last = '', busy = false;
  async function push() {
    const C = UZ.C;
    if (!ON || !C || busy) return;
    if (!C.nome) { status('sem nome'); return }
    const body = JSON.stringify(strip(C));
    if (body === last && C.cloud) return;
    busy = true; status('salvando…');
    try {
      if (!C.cloud) C.cloud = { id: uuid(), key: rnd(24), t: '' };
      const t = await rpc('salvar_ficha', { p_id: C.cloud.id, p_key: C.cloud.key, p_tipo: TIPO, p_data: JSON.parse(body) });
      C.cloud.t = t; last = body;
      localSave();
      status('salvo');
    } catch (e) { status('erro', true); console.warn('[nuvem]', e) }
    busy = false;
  }
  // salva no localStorage sem disparar outro envio
  function localSave() { const h = window.UZ_onSave; window.UZ_onSave = null; UZ.save(); window.UZ_onSave = h }

  window.UZ_onSave = () => { clearTimeout(timer); status('…'); timer = setTimeout(push, 1500) };

  /* ---------- abrir pelo código ---------- */
  async function loadCode(code) {
    const m = /^([0-9a-f-]{36})\.([a-z0-9]{16,})$/i.exec(code || '');
    if (!m) { UZ.toast('Código inválido'); return }
    try {
      const r = await rpc('carregar_ficha', { p_id: m[1], p_key: m[2] });
      const row = Array.isArray(r) ? r[0] : r;
      if (!row) { UZ.toast('Ficha não encontrada'); return }
      const DB = UZ.DB;
      const exist = Object.values(DB.chars).find(c => c.cloud && c.cloud.id === m[1]);
      const c = Object.assign({}, row.data, { id: exist ? exist.id : Math.random().toString(36).slice(2, 9), cloud: { id: m[1], key: m[2], t: row.updated_at } });
      DB.chars[c.id] = c; UZ.setC(c);
      last = JSON.stringify(strip(c));
      localSave(); UZ.renderAll(); dlg.close(); location.hash = 'ficha';
      UZ.toast('Ficha aberta'); status('salvo');
    } catch (e) { UZ.toast(/chave/.test(e.message) ? 'Código errado' : 'Não deu pra abrir a ficha') }
  }

  /* ---------- trazer ficha do HTML antigo (botão "Copiar backup") ---------- */
  function importBackup(txt) {
    let c;
    try { c = JSON.parse(txt) } catch (e) { UZ.toast('Esse texto não é um backup válido'); return }
    if (!c || typeof c !== 'object' || !('attrs' in c)) { UZ.toast('Esse texto não é um backup válido'); return }
    delete c.cloud;
    c.id = Math.random().toString(36).slice(2, 9);
    UZ.DB.chars[c.id] = c; UZ.setC(c);
    UZ.save(); UZ.renderAll(); dlg.close(); location.hash = 'ficha';
    UZ.toast(c.nome ? 'Ficha trazida. Já está indo pra nuvem.' : 'Ficha trazida. Dê um nome pra ela ir pra nuvem.');
  }

  /* ---------- ao abrir a página: puxa versão mais nova ---------- */
  async function pull() {
    const C = UZ.C;
    if (!ON || !C || !C.cloud) return;
    try {
      const r = await rpc('carregar_ficha', { p_id: C.cloud.id, p_key: C.cloud.key });
      const row = Array.isArray(r) ? r[0] : r;
      if (row && (!C.cloud.t || new Date(row.updated_at) > new Date(C.cloud.t))) {
        const c = Object.assign({}, row.data, { id: C.id, cloud: { ...C.cloud, t: row.updated_at } });
        UZ.DB.chars[c.id] = c; UZ.setC(c); localSave(); UZ.renderAll();
        UZ.toast('Ficha atualizada da nuvem');
      }
      last = JSON.stringify(strip(UZ.C));
      status('salvo');
    } catch (e) { status('offline', true) }
  }
  if (ON) pull(); else status('desligada');
})();
