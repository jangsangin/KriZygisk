// KriZygisk WebUI tests in Chromium (Playwright) with a mocked root bridge.
// Browser checks, not a physical KernelSU/ColorOS WebView run.
// Usage: node module/test/webui/run.js [webroot] [screenshot-dir]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const WEB = path.resolve(process.argv[2] || path.join(__dirname, '../../src/webroot'));
const SHOTS = process.argv[3] || '';
let pass = 0, fail = 0;
const ok = (c, m) => { if (c) { pass++; } else { fail++; console.log('FAIL ' + m); } };

const b64 = (s) => Buffer.from(s, 'utf8').toString('base64');
const PROP = 'version=v2.7\nmonitor_status=running\nzygote_64_status=injected\ndaemon_64_status=running\nroot_implementation=KernelSU\ndevice_kernel=6.6.66-android15-8-gabcdef\ndevice_sdk=36\ndevice_abi=arm64-v8a\nmodules_list=[{"name":"lsposed","type":"zygisk","companion":true},{"name":"znmod","type":"next","target":"surfaceflinger"}]\n';
const MODULES = '@@NZMOD@@ lsposed\nname=LSPosed\nversion=v1.10\nauthor=LSPosed Developers\ndescription=A Riru/Zygisk module\n@@NZMOD@@ znmod\nname=ZN Module\nversion=1\nauthor=someone\n';
const WATCH_OK = 'schema=1\nwatcher_mode=inotify\nwatcher_watch_state=active\nreload_total=3\nreload_success=2\nreload_unchanged=1\nreload_error=0\ncoalesced_events_total=7\noverflow_total=0\nrewatch_total=0\nlast_result=applied\nlast_error=none\nlast_reload_monotonic_ms=123456\ngeneration=2\n';
const SRP_OK = 'schema=1\nstate=already_ok\naction=boot\ndevice=oneplus\ncompat=untested\napplied=0\nalready_ok=3\nskipped_absent=1\nwould_set=0\nerrors=0\nlegacy_spoof_prop=present_not_applied\nkey.ro.debuggable=already_ok\nkey.ro.secure=already_ok\nkey.ro.adb.secure=already_ok\nkey.ro.force.debuggable=skipped_absent\n';
const MEM = 'zygisk-ptrace64 1180\nzygiskd64 1720\nzygiskd64-lsposed 650\nnot-ours 99999\nzygiskd64 x\n';
const APPS = 'package:com.example.app\npackage:org.very.long.package.name.that.keeps.going.and.going.forever.app\npackage:com.shared.one\n---UIDS---\ncom.example.app 10123\norg.very.long.package.name.that.keeps.going.and.going.forever.app 10124\ncom.shared.one 10200\ncom.shared.two 10200\nandroid 1000\n';

function statusOut(o) {
  o = Object.assign({ prop: PROP, root: 'root=KernelSU\nversion_text=ksud 1.0.0\n', rom: 'ro.build.version.oplusrom.display=ColorOS 16.0\n', config: 'exclude_apps=com.example.app\n', modules: MODULES, watch: WATCH_OK, srp: SRP_OK, asb: '', kh: '', cp: '', ms: '', bg: '', mm: '', mem: MEM }, o || {});
  return ['PROP', 'ROOT', 'ROM', 'ASB', 'CONFIG', 'MODULES', 'WATCH', 'SRP', 'KH', 'CP', 'MS', 'BG', 'MM', 'MEM'].map((k) => `---${k}---\n${o[k.toLowerCase()] ? b64(o[k.toLowerCase()]) : ''}`).join('\n') + '\n';
}

async function open(browser, opt) {
  opt = opt || {};
  const ctx = await browser.newContext({ viewport: { width: opt.width || 360, height: opt.height || 780 }, colorScheme: opt.scheme || 'dark', reducedMotion: opt.motion || 'no-preference', locale: opt.locale || 'en-US' });
  const p = await ctx.newPage();
  const errs = []; p.on('pageerror', (e) => errs.push(String(e)));
  await p.addInitScript((o) => {
    window.__cmds = []; window.__timers = 0;
    const st = window.setTimeout; window.setTimeout = function () { window.__timers++; return st.apply(this, arguments); };
    window.setInterval = function () { window.__interval = true; throw new Error('setInterval is not allowed'); };
    if (o.storage) Object.keys(o.storage).forEach((k) => localStorage.setItem(k, o.storage[k]));
    if (o.navLang) Object.defineProperty(navigator, 'language', { get: () => o.navLang });
    if (o.noBridge) return;
    window.ksu = { exec(cmd) {
      window.__cmds.push(cmd);
      if (o.hang) return new Promise(() => {});
      if (/pm list packages/.test(cmd)) return Promise.resolve({ code: 0, stdout: o.apps !== undefined ? o.apps : window.__APPS });
      if (/---PROP---/.test(cmd)) return Promise.resolve({ code: 0, stdout: window.__STATUS });
      if (/diagnostics\.sh export/.test(cmd)) return Promise.resolve(o.report || { code: 0, stdout: '/sdcard/Download/KriZygisk-report-20261130-120000.tar.gz\n' });
      return Promise.resolve({ code: 0, stdout: '' });
    } };
  }, opt);
  await p.addInitScript((s) => { window.__STATUS = s.status; window.__APPS = s.apps; }, { status: statusOut(opt.status), apps: APPS });
  await p.goto('file://' + path.join(WEB, 'index.html'));
  await p.waitForTimeout(opt.wait || 300);
  return { p, ctx, errs };
}

(async () => {
  const browser = await chromium.launch();
  const src = fs.readFileSync(path.join(WEB, 'script.js'), 'utf8');
  const html = fs.readFileSync(path.join(WEB, 'index.html'), 'utf8');
  const css = fs.readFileSync(path.join(WEB, 'style.css'), 'utf8');

  // ---- static: parity, keys used, no polling, no foreign identity
  {
    const { p } = await open(browser);
    const r = await p.evaluate(() => ({ langs: Object.keys(I18N), ru: Object.keys(I18N.ru), en: Object.keys(I18N.en), zh: Object.keys(I18N.zh), ar: Object.keys(I18N.ar), ko: Object.keys(I18N.ko),
      ph: Object.keys(I18N.ru).filter((k) => ['en', 'zh', 'ar', 'ko'].some((l) => (String(I18N.ru[k]).match(/\{[a-z]\}/g) || []).sort().join() !== (String(I18N[l][k]).match(/\{[a-z]\}/g) || []).sort().join())) }));
    const set = (a) => new Set(a);
    const diff = (a, b) => a.filter((k) => !set(b).has(k));
    ok(r.langs.slice().sort().join() === 'ar,en,ko,ru,zh', 'exactly five languages: ' + r.langs);
    ok(!diff(r.ru, r.en).length && !diff(r.en, r.ru).length, 'RU/EN key parity: ' + diff(r.ru, r.en) + ' / ' + diff(r.en, r.ru));
    ok(!diff(r.ru, r.zh).length && !diff(r.zh, r.ru).length, 'RU/ZH key parity: ' + diff(r.ru, r.zh) + ' / ' + diff(r.zh, r.ru));
    ok(!diff(r.ru, r.ar).length && !diff(r.ar, r.ru).length, 'RU/AR key parity: ' + diff(r.ru, r.ar) + ' / ' + diff(r.ar, r.ru));
    ok(!diff(r.ru, r.ko).length && !diff(r.ko, r.ru).length, 'RU/KO key parity: ' + diff(r.ru, r.ko) + ' / ' + diff(r.ko, r.ru));
    ok(!r.ph.length, 'placeholders differ between languages: ' + r.ph);
    ok([...html.matchAll(/data-lang="([a-zA-Z-]+)"/g)].map((m) => m[1]).join() === 'ru,en,zh,ar,ko', 'language selector RU, EN, 中文, العربية, 한국어');
    const used = new Set([...html.matchAll(/data-i18n(?:-placeholder|-aria)?="([a-z_]+)"/g)].map((m) => m[1]).concat([...src.matchAll(/\bt\("([a-z_]+)"/g)].map((m) => m[1])));
    ['wm_', 'ws_', 'wr_', 'we_', 'srp_st_', 'srp_k_', 'status_'].forEach(() => {});
    const missing = [...used].filter((k) => !r.ru.includes(k));
    ok(!missing.length, 'keys used but not in ru: ' + missing);
    const dyn = { wm_: ['inotify', 'degraded', 'error', 'starting', 'stopped', 'missing'], ws_: ['active', 'ancestor', 'lost'], wr_: ['initial', 'applied', 'unchanged', 'error', 'none'],
      we_: ['io', 'permission', 'too_large', 'not_utf8', 'nul', 'malformed', 'bad_package', 'bad_value', 'packages_list', 'inotify_init', 'watch_add', 'poll', 'read'],
      srp_st_: ['off', 'unsupported_device', 'unknown', 'conflicting', 'waiting_boot', 'dry_run', 'already_ok', 'applied', 'partial', 'error', 'error_no_resetprop', 'busy', 'none'],
      srp_k_: ['already_ok', 'skipped_absent', 'would_set', 'applied', 'error_read_mismatch', 'error_write'] };
    const dmiss = Object.keys(dyn).flatMap((pre) => dyn[pre].map((c) => pre + c)).filter((k) => !r.ru.includes(k));
    ok(!dmiss.length, 'dynamic status keys missing in ru: ' + dmiss);
    ok(!/setInterval\s*\(/.test(src), 'setInterval in script.js');
    ok(!/NyaZygisk|nkbe\.top/i.test(html + css) && !/NyaZygisk|nkbe\.top/.test(src.replace(/nyazygisk\.lang/g, '')), 'foreign branding or URL in the WebUI');
    ok(/<html lang="ru">/.test(html) && /<title>KriZygisk<\/title>/.test(html) && /content="#000000"/.test(html), 'lang/title/theme-color');
    await p.context().close();
  }

  // ---- language choice
  for (const [name, opt, want] of [
    ['default (en-US system)', { navLang: 'en-US' }, 'ru'], ['ru-RU system', { navLang: 'ru-RU' }, 'ru'], ['ru system', { navLang: 'ru' }, 'ru'],
    ['zh-CN system', { navLang: 'zh-CN' }, 'zh'], ['zh-TW system', { navLang: 'zh-TW' }, 'zh'], ['ar-SA system', { navLang: 'ar-SA' }, 'ar'], ['ko-KR system', { navLang: 'ko-KR' }, 'ko'], ['saved ko', { storage: { 'krizygisk.lang': 'ko' }, navLang: 'en-US' }, 'ko'],
    ['saved en', { storage: { 'krizygisk.lang': 'en' }, navLang: 'ru-RU' }, 'en'],
    ['saved zh-Hans (earlier build)', { storage: { 'krizygisk.lang': 'zh-Hans' } }, 'zh'],
    ['legacy NyaZygisk choice', { storage: { 'nyazygisk.lang': 'zh-Hant' } }, 'zh'], ['saved wins over legacy', { storage: { 'krizygisk.lang': 'ar', 'nyazygisk.lang': 'en' } }, 'ar'],
    ['bogus saved value', { storage: { 'krizygisk.lang': '__proto__' }, navLang: 'en-GB' }, 'ru']]) {
    const { p, ctx } = await open(browser, opt);
    const r = await p.evaluate(() => ({ lang: document.documentElement.lang, dir: document.documentElement.dir, cur: currentLang, pressed: document.querySelector('#lang-select [aria-pressed="true"]').dataset.lang }));
    ok(r.lang === want && r.cur === want && r.pressed === want && r.dir === (want === 'ar' ? 'rtl' : 'ltr'), `language ${name}: ${JSON.stringify(r)}`);
    await ctx.close();
  }
  {
    const { p, ctx } = await open(browser);
    await p.click('#btn-lang'); await p.click('#lang-select [data-lang="ar"]');
    let r = await p.evaluate(() => ({ lang: document.documentElement.lang, dir: document.documentElement.dir, saved: localStorage.getItem('krizygisk.lang'), hero: document.getElementById('hero-title').textContent, kernelDir: getComputedStyle(document.getElementById('v-kernel')).direction }));
    ok(r.lang === 'ar' && r.dir === 'rtl' && r.saved === 'ar' && r.hero === 'كل شيء يعمل' && r.kernelDir === 'ltr', 'switch to AR: rtl, storage, text, code values ltr ' + JSON.stringify(r));
    await p.click('#btn-lang'); await p.click('#lang-select [data-lang="zh"]');
    r = await p.evaluate(() => ({ dir: document.documentElement.dir, hero: document.getElementById('hero-title').textContent }));
    ok(r.dir === 'ltr' && r.hero === '运行正常', 'switch to ZH: back to ltr ' + JSON.stringify(r));
    await p.click('#btn-lang'); await p.click('#lang-select [data-lang="en"]');
    r = await p.evaluate(() => ({ dir: document.documentElement.dir, lang: document.documentElement.lang, saved: localStorage.getItem('krizygisk.lang'), hero: document.getElementById('hero-title').textContent }));
    ok(r.dir === 'ltr' && r.lang === 'en' && r.saved === 'en' && r.hero === 'All systems working', 'switch to EN ' + JSON.stringify(r));
    await ctx.close();
  }

  // ---- no stray English/Chinese in RU
  {
    const { p, ctx } = await open(browser, { wait: 500 });
    const allow = /^(bit|root|KriZygisk|Zygisk|Zygote|ZN|Root|KernelSU|ABI|SDK|Android|PLT|YukiPLT|ByteHook|LSPlt|Liquid|Glass|ASB|AutoSystemBoost|DenyList|system_server|dmesg|UID|inotify|resetprop|OnePlus|ColorOS|config\.prop|spoof\.prop|packages\.list|UTF|NUL|RU|EN|ro\.[a-z_.]+|ksud|LSPosed|ZN Module|Developers|someone|Riru|module|surfaceflinger|arm64|android15|gabcdef|kri|abc1234|release|com\.[a-z_.]+|org\.[a-z_.]+)$/;
    const bad = await p.evaluate((allowSrc) => {
      const allowRe = new RegExp(allowSrc);
      const out = [];
      const walk = (root) => {
        const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
        for (let n = w.nextNode(); n; n = w.nextNode()) {
          const el = n.parentElement; if (!el || el.closest('[hidden]') || el.closest('#lang-select') || el.closest('script,style') || el.closest('.mono,.module-name,.module-desc,.module-version,.app-pkg,.app-label,.subtitle,.tile-value,.fold-sub')) continue;
          (n.nodeValue.match(/[A-Za-z][A-Za-z0-9_.\-]{2,}/g) || []).map((wd) => wd.replace(/[.\-]+$/, '')).forEach((wd) => { if (!allowRe.test(wd)) out.push(wd); });
          if (/[一-鿿]/.test(n.nodeValue)) out.push('CJK:' + n.nodeValue.trim());
        }
        document.querySelectorAll('[aria-label],[placeholder]').forEach((e) => { const v = (e.getAttribute('aria-label') || '') + ' ' + (e.getAttribute('placeholder') || ''); (v.match(/[A-Za-z]{3,}/g) || []).forEach((wd) => { if (!allowRe.test(wd)) out.push('attr:' + wd); }); });
      };
      walk(document.body);
      document.querySelector('[data-tab="apps"]').click();
      walk(document.body);
      return out;
    }, allow.source);
    ok(!bad.length, 'hardcoded non-Russian words in the RU UI: ' + [...new Set(bad)].join(', '));
    await ctx.close();
  }

  // ---- layout matrix
  let cases = 0;
  for (const scheme of ['dark', 'light']) for (const lang of ['ru', 'en', 'ar', 'ko']) for (const width of [320, 360, 390, 412, 560]) for (const fs of [1, 1.3]) {
    if (scheme === 'light' && (fs !== 1 || width === 390)) continue;
    const { p, ctx, errs } = await open(browser, { scheme, width, height: 800, storage: { 'krizygisk.lang': lang }, wait: 400 });
    cases++;
    for (const tab of ['overview', 'apps']) {
      const r = await p.evaluate(async ({ tab, fs }) => {
        if (fs !== 1) document.documentElement.style.fontSize = (15 * fs) + 'px', document.body.style.fontSize = (15 * fs) + 'px';
        setTab(tab); await new Promise((res) => requestAnimationFrame(() => requestAnimationFrame(res)));
        const o = { overflow: document.documentElement.scrollWidth > innerWidth + 1, small: [], spill: [] };
        document.querySelectorAll('.view:not([hidden]) button, .tabbar button, .icon-button, .view:not([hidden]) .toggle-row').forEach((b) => { const r = b.getBoundingClientRect(); if (r.width && r.height < 43.5) o.small.push((b.id || b.dataset.lang || b.dataset.engine || b.dataset.filter || b.className) + ':' + r.height.toFixed(0)); });
        document.querySelectorAll('.view:not([hidden]) .card, .view:not([hidden]) .hero').forEach((c) => { const cr = c.getBoundingClientRect(); c.querySelectorAll('*').forEach((e) => { const r = e.getBoundingClientRect(); if (r.width && (r.right > cr.right + 1 || r.left < cr.left - 1)) o.spill.push(e.className || e.tagName); }); });
        return o;
      }, { tab, fs });
      ok(!r.overflow, `page overflow ${scheme} ${lang} ${width} fs${fs} ${tab}`);
      ok(!r.small.length, `touch target < 44px ${scheme} ${lang} ${width} fs${fs} ${tab}: ${r.small.slice(0, 5)}`);
      ok(!r.spill.length, `element outside its card ${scheme} ${lang} ${width} fs${fs} ${tab}: ${[...new Set(r.spill)].slice(0, 5)}`);
    }
    ok(!errs.length, 'page errors ' + errs);
    if (SHOTS && fs === 1 && (width === 360 || width === 412)) {
      await p.evaluate(() => setTab('overview'));
      await p.screenshot({ path: `${SHOTS}/krz-${scheme}-${lang}-${width}-overview.png`, fullPage: true });
      await p.evaluate(() => setTab('apps'));
      await p.screenshot({ path: `${SHOTS}/krz-${scheme}-${lang}-${width}-apps.png`, fullPage: true });
    }
    await ctx.close();
  }
  console.log(`layout cases: ${cases} (x2 tabs)`);

  // ---- AMOLED, reduced motion, focus, contrast
  {
    const { p, ctx } = await open(browser, { scheme: 'dark' });
    const r = await p.evaluate(() => ({ body: getComputedStyle(document.body).backgroundColor, html: getComputedStyle(document.documentElement).backgroundColor, tab: getComputedStyle(document.querySelector('.tabbar')).backgroundColor, card: getComputedStyle(document.querySelector('.card')).backgroundColor, toastBlur: getComputedStyle(document.getElementById('toast')).backdropFilter }));
    ok(r.body === 'rgb(0, 0, 0)' && r.html === 'rgb(0, 0, 0)' && r.tab === 'rgb(0, 0, 0)', 'AMOLED black page/tabbar ' + JSON.stringify(r));
    ok(r.card !== 'rgb(0, 0, 0)' && r.toastBlur === 'none', 'cards a step above black, no blur ' + JSON.stringify(r));
    await p.keyboard.press('Tab');
    const f = await p.evaluate(() => { const e = document.activeElement; return { tag: e.tagName, outline: getComputedStyle(e).outlineStyle }; });
    ok(f.outline !== 'none', 'keyboard focus ring ' + JSON.stringify(f));
    await ctx.close();
    const m = await open(browser, { motion: 'reduce' });
    const anim = await m.p.evaluate(() => getComputedStyle(document.querySelector('.view')).animationName + '|' + getComputedStyle(document.querySelector('.switch')).transitionDuration);
    ok(anim.startsWith('none|0s'), 'reduced motion ' + anim);
    await m.ctx.close();
    for (const scheme of ['dark', 'light']) {
      const c = await open(browser, { scheme });
      const res = await c.p.evaluate(() => {
        const v = (n) => getComputedStyle(document.documentElement).getPropertyValue(n).trim();
        const rgb = (h) => { h = h.replace('#', ''); return [0, 2, 4].map((i) => parseInt(h.substr(i, 2), 16) / 255).map((x) => (x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4))); };
        const L = (h) => { const [r, g, b] = rgb(h); return 0.2126 * r + 0.7152 * g + 0.0722 * b; };
        const cr = (a, b) => { const x = L(v(a)), y = L(v(b)); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
        return [['--text', '--panel', 4.5], ['--text', '--bg', 4.5], ['--muted', '--panel', 4.5], ['--muted', '--bg', 4.5], ['--muted', '--sunk', 4.5], ['--good', '--panel', 4.5], ['--warn', '--panel', 4.5],
          ['--bad', '--panel', 4.5], ['--accent-text', '--accent-soft', 4.5], ['--good', '--good-bg', 4.5], ['--warn', '--warn-bg', 4.5], ['--bad', '--bad-bg', 4.5], ['--on-accent', '--accent', 4.5], ['--accent', '--bg', 3]]
          .map(([a, b, need]) => [a + '/' + b, +cr(a, b).toFixed(2), need]);
      });
      res.forEach(([pair, ratio, need]) => ok(ratio >= need, `contrast ${scheme} ${pair} ${ratio} < ${need}`));
      if (scheme === 'dark') console.log('contrast dark: ' + res.map((x) => x[0] + ' ' + x[1]).join(', '));
      await c.ctx.close();
    }
  }

  // ---- theme switch (dark / light / Liquid Glass), edge to edge
  {
    // No stored choice: follows the system scheme.
    for (const scheme of ['dark', 'light']) {
      const c = await open(browser, { scheme });
      const r = await c.p.evaluate(() => ({ theme: document.documentElement.dataset.theme, checked: [...document.querySelectorAll('#theme-toggle [aria-checked="true"]')].map((b) => b.dataset.themeChoice), meta: document.querySelector('meta[name="theme-color"]').content }));
      ok(r.theme === scheme && r.checked.length === 1 && r.checked[0] === scheme && r.meta === (scheme === 'light' ? '#F1F2F4' : '#000000'), 'theme follows system ' + scheme + ' ' + JSON.stringify(r));
      await c.ctx.close();
    }
    // Switching: attribute, stored choice, switch state; survives a reload.
    const { p, ctx, errs } = await open(browser, { scheme: 'dark' });
    await p.click('#theme-toggle [data-theme-choice="glass"]');
    let r = await p.evaluate(() => {
      const cs = (s) => getComputedStyle(document.querySelector(s));
      return { theme: document.documentElement.dataset.theme, stored: localStorage.getItem('krizygisk.theme'), checked: document.querySelector('#theme-toggle [aria-checked="true"]').dataset.themeChoice,
        cardBlur: cs('.card').backdropFilter, heroBlur: cs('.hero').backdropFilter, tabBlur: cs('.tabbar').backdropFilter, tileBlur: cs('.tile').backdropFilter, cardBg: cs('.card').backgroundColor, body: cs('body').backgroundImage };
    });
    ok(r.theme === 'glass' && r.stored === 'glass' && r.checked === 'glass', 'glass selected and stored ' + JSON.stringify(r));
    ok(/blur/.test(r.cardBlur) && /blur/.test(r.heroBlur) && /blur/.test(r.tabBlur) && r.tileBlur === 'none', 'glass blurs large surfaces only ' + JSON.stringify(r));
    ok(/rgba\(.*0\.[3-7]\d*\)$/.test(r.cardBg) && /radial-gradient/.test(r.body), 'glass surfaces translucent over a lit backdrop ' + JSON.stringify(r));
    await p.reload(); await p.waitForTimeout(300);
    ok(await p.evaluate(() => document.documentElement.dataset.theme === 'glass'), 'glass survives reload');
    await p.focus('#theme-toggle [data-theme-choice="glass"]');
    await p.keyboard.press('ArrowRight');
    r = await p.evaluate(() => ({ theme: document.documentElement.dataset.theme, focus: document.activeElement.dataset.themeChoice }));
    ok(r.theme === 'dark' && r.focus === 'dark', 'arrow keys move the theme radio ' + JSON.stringify(r));
    await p.click('#theme-toggle [data-theme-choice="light"]');
    r = await p.evaluate(() => ({ bg: getComputedStyle(document.body).backgroundColor, blur: getComputedStyle(document.querySelector('.card')).backdropFilter, meta: document.querySelector('meta[name="theme-color"]').content }));
    ok(r.bg === 'rgb(241, 242, 244)' && r.blur === 'none' && r.meta === '#F1F2F4', 'light theme opaque ' + JSON.stringify(r));
    ok(!errs.length, 'no page errors while switching themes ' + errs);
    // Liquid Glass keeps the dark text palette: same contrast tokens as dark.
    const tok = await p.evaluate(() => { document.documentElement.dataset.theme = 'glass'; const v = (n) => getComputedStyle(document.documentElement).getPropertyValue(n).trim(); return ['--text', '--muted', '--panel', '--accent-text', '--good', '--warn', '--bad'].map(v).join(' '); });
    ok(tok === '#ECEEF1 #A3AAB5 #0A0C0F #5FF5CF #72D898 #F2B366 #FF9E94', 'glass text tokens = dark ' + tok);
    // Edge to edge: insets from the manager move the content clear of the system bars.
    const pad = await p.evaluate(() => {
      const s = document.createElement('style'); s.textContent = ':root{--window-inset-top:40px;--window-inset-bottom:24px}'; document.head.appendChild(s);
      return { main: getComputedStyle(document.querySelector('main')).paddingTop, tab: getComputedStyle(document.querySelector('.tabbar')).bottom, htmlBg: getComputedStyle(document.documentElement).backgroundImage };
    });
    ok(pad.main === '56px' && pad.tab === '34px', 'insets applied top/bottom ' + JSON.stringify(pad));
    ok(/mui\.kernelsu\.org\/internal\/insets\.css/.test(html) && html.indexOf('insets.css') < html.indexOf('<link rel="stylesheet" href="style.css">'), 'insets stylesheet requested before style.css');
    await ctx.close();
    for (const w of [320, 360, 412]) {
      const c = await open(browser, { width: w, storage: { 'krizygisk.theme': 'glass' } });
      const g = await c.p.evaluate(() => { const h = document.querySelector('.header').getBoundingClientRect(); const t = document.getElementById('theme-toggle').getBoundingClientRect(); const rl = document.getElementById('btn-reload').getBoundingClientRect(); return { sw: document.documentElement.scrollWidth, cw: document.documentElement.clientWidth, inside: t.right <= h.right + 0.5 && rl.right <= h.right + 0.5 && t.right <= rl.left }; });
      ok(g.sw <= g.cw && g.inside, `header fits at ${w}px with the switch ` + JSON.stringify(g));
      if (SHOTS && w === 360) await c.p.screenshot({ path: path.join(SHOTS, 'krizygisk-glass-360.png'), fullPage: false });
      await c.ctx.close();
    }
  }

  // ---- ASB module tile, no hiding disclaimer, ASB-style switches
  {
    ok(!/srp_not_hiding|не скрывает root|does not hide root/.test(html + src), 'hiding disclaimer removed from the WebUI');
    ok(/---ASB---/.test(src) && /AutoSystemBoost\/module\.prop|ASB_MODULE_DIR/.test(src) && !/rm |touch |mv .*AutoSystemBoost/.test(src.split('---ASB---')[1].split('---CONFIG---')[0]), 'ASB probe is read-only');
    const cases = [
      ['absent', '', /^Не установлен$/, /провайдером Zygisk/, false],
      ['enabled + zygisk', 'installed=1\nversion=V66-test31\nversion_code=660\nzygisk=present\n', /^AutoSystemBoost V66-test31 · Включён$/, /Zygisk-часть ASB установлена/, true],
      ['parked', 'installed=1\nversion=V66\nzygisk=parked\n', /Включён$/, /отложена \(zygisk\.off\)/, true],
      ['disabled', 'installed=1\nversion=V66\ndisabled=1\nzygisk=absent\n', /Выключен$/, /не установлена/, false],
      ['remove', 'installed=1\nversion=V66\nremove=1\n', /Будет удалён после перезагрузки$/, /^$/, false],
      ['hostile', 'installed=1\nversion=<img src=x onerror=alert(1)>$(reboot)\nzygisk=present\n', /^AutoSystemBoost img srcx onerroralert\(1\)\(reboot\) · Включён$/, /установлена/, true],
    ];
    for (const [name, asb, main, sub, on] of cases) {
      const c = await open(browser, { status: { asb } });
      const r = await c.p.evaluate(() => ({ v: document.getElementById('v-asb').textContent, s: document.getElementById('v-asb-sub').textContent, on: document.getElementById('t-asb').classList.contains('is-on'), img: document.querySelectorAll('#t-asb img').length }));
      ok(main.test(r.v) && sub.test(r.s) && r.on === on && r.img === 0, `ASB tile ${name} ` + JSON.stringify(r));
      await c.ctx.close();
    }
    for (const scheme of ['dark', 'light']) {
      const c = await open(browser, { scheme });
      const r = await c.p.evaluate(() => {
        const sw = document.querySelector('label[for="custom-linker"] .switch');
        const off = getComputedStyle(sw); const res = { w: off.width, h: off.height, radius: off.borderRadius, offBg: off.backgroundImage };
        document.getElementById('custom-linker').checked = true;
        const on = getComputedStyle(sw); res.onBg = on.backgroundImage; res.knob = getComputedStyle(sw, '::after').transform;
        return res;
      });
      ok(r.w === '46px' && r.h === '27px' && r.radius === '14px' && /linear-gradient/.test(r.onBg) && r.knob !== 'none', `ASB-style switch ${scheme} ` + JSON.stringify(r));
      const d = await c.p.evaluate(() => {
        const bar = getComputedStyle(document.querySelector('.tabbar'));
        const act = document.querySelector('.tabbar [aria-current="page"] .tab-ico'), idle = document.querySelector('.tabbar button:not([aria-current="page"]) .tab-ico');
        const b = document.querySelector('.tabbar').getBoundingClientRect();
        return { radius: bar.borderRadius, pos: bar.position, floating: innerHeight - b.bottom >= 9.5 && b.left >= 11.5, active: getComputedStyle(act).backgroundImage, idle: getComputedStyle(idle).backgroundImage, h: document.querySelector('.tabbar button').getBoundingClientRect().height };
      });
      ok(d.radius === '31px' && d.pos === 'fixed' && d.floating && /linear-gradient/.test(d.active) && d.idle === 'none' && d.h >= 60, `ASB-style dock ${scheme} ` + JSON.stringify(d));
      await c.ctx.close();
    }
  }

  // ---- "All working" hero in ASB's hue (AMOLED and Liquid Glass), darker cards
  for (const theme of ['dark', 'glass']) {
    const c = await open(browser, { scheme: 'dark', storage: { 'krizygisk.theme': theme } });
    const r = await c.p.evaluate(() => { const h = document.getElementById('hero'); const cs = getComputedStyle(h);
      return { tone: h.className, bg: cs.backgroundImage + ' ' + cs.backgroundColor, title: getComputedStyle(document.getElementById('hero-title')).color,
        value: getComputedStyle(document.getElementById('v-monitor')).color, card: getComputedStyle(document.querySelector('.card')).backgroundImage + ' ' + getComputedStyle(document.querySelector('.card')).backgroundColor }; });
    ok(/tone-ok/.test(r.tone) && /rgba\(0, 240, 180/.test(r.bg) && !/rgb\(13, 31, 20\)/.test(r.bg) && r.title === 'rgb(0, 240, 180)' && r.value === 'rgb(95, 245, 207)', `ASB-hue hero ${theme} ` + JSON.stringify(r));
    if (theme === 'dark') ok(/rgb\(6, 8, 10\)/.test(r.card), 'darker AMOLED cards ' + r.card);
    await c.ctx.close();
  }

  // ---- watcher and safe resetprop rendering, hostile values, actions
  {
    const hostile = 'state=applied\napplied=<img src=x onerror=alert(1)>\nalready_ok=1\nskipped_absent=0\nerrors=0\nkey.ro.debuggable=applied:0\nkey.ro.secure=<b>x</b>\nkey.ro.build.type=applied:user\nkey.persist.x=applied:1\nlegacy_spoof_prop=absent\n';
    const { p, ctx } = await open(browser, { status: { srp: hostile, watch: 'watcher_mode=<script>x</script>\nlast_result=error\nlast_error=malformed\nreload_total=9\n' }, wait: 500 });
    const r = await p.evaluate(() => ({ state: document.getElementById('v-srp-state').textContent, counts: document.getElementById('v-srp-counts').textContent,
      keys: [...document.querySelectorAll('#srp-keys li')].map((l) => l.textContent), imgs: document.querySelectorAll('#srp-keys img, .card img').length,
      mode: document.getElementById('v-watch-mode').textContent, last: document.getElementById('v-watch-last').textContent }));
    ok(r.imgs === 0 && !/[<>]/.test(r.counts + r.keys.join('') + r.mode), 'hostile status values inert ' + JSON.stringify(r));
    ok(r.keys.length === 1 && /ro\.debuggable/.test(r.keys[0]) && !r.keys.join('').includes('ro.build') && !r.keys.join('').includes('persist'), 'only allowlisted keys shown ' + JSON.stringify(r.keys));
    ok(/Отклонено/.test(r.last) && /повреждённая строка/.test(r.last), 'watcher error shown with the kept list ' + r.last);
    await ctx.close();
  }
  for (const [name, srp, wantState, notState] of [
    ['all already ok', SRP_OK, 'Всё уже в норме: ничего не изменено', 'Применено'],
    ['applied', SRP_OK.replace('state=already_ok', 'state=applied').replace('applied=0', 'applied=2'), 'Применено', 'Всё уже в норме'],
    ['partial', SRP_OK.replace('state=already_ok', 'state=partial'), 'Применено частично: есть ошибки', 'Применено\u0000'],
    ['unsupported', 'state=unsupported_device\napplied=0\nalready_ok=0\nskipped_absent=0\nerrors=0\n', 'Устройство не OnePlus: ничего не меняется', 'Применено'],
    ['none', '', 'Ещё не запускалось', 'Применено']]) {
    const { p, ctx } = await open(browser, { status: { srp }, wait: 400 });
    const s = await p.evaluate(() => document.getElementById('v-srp-state').textContent);
    ok(s === wantState && s !== notState, `srp state ${name}: ${s}`);
    await ctx.close();
  }
  {
    const { p, ctx } = await open(browser, { wait: 400 });
    let r = await p.evaluate(() => ({ off: document.getElementById('safe-resetprop').checked, disabled: document.getElementById('btn-srp-apply').disabled }));
    ok(!r.off && r.disabled, 'switch OFF by default and manual apply disabled ' + JSON.stringify(r));
    await p.click('#btn-srp-dry'); await p.waitForTimeout(200);
    let cmds = await p.evaluate(() => window.__cmds.filter((c) => /safe-resetprop\.sh/.test(c)));
    ok(cmds.length === 1 && cmds[0] === 'sh /data/adb/modules/zygisksu/safe-resetprop.sh dry-run', 'dry-run command ' + cmds);
    await p.click('label[for="safe-resetprop"]'); await p.waitForTimeout(200);
    cmds = await p.evaluate(() => window.__cmds.filter((c) => /safe_resetprop=1/.test(c)));
    ok(cmds.length === 1 && /config\.prop\.tmp/.test(cmds[0]) && /mv \/data\/system_de\/nyazygisk\/config\.prop\.tmp/.test(cmds[0]), 'switch writes safe_resetprop=1 atomically');
    await p.click('#btn-srp-apply'); await p.waitForTimeout(100);
    r = await p.evaluate(() => ({ shown: !document.getElementById('srp-confirm').hidden, ran: window.__cmds.some((c) => /apply --confirm/.test(c)) }));
    ok(r.shown && !r.ran, 'apply asks first, runs nothing yet ' + JSON.stringify(r));
    await p.click('#btn-srp-cancel'); await p.waitForTimeout(100);
    ok(await p.evaluate(() => document.getElementById('srp-confirm').hidden && !window.__cmds.some((c) => /apply --confirm/.test(c))), 'cancel runs nothing');
    await p.click('#btn-srp-apply'); await p.click('#btn-srp-confirm'); await p.waitForTimeout(200);
    cmds = await p.evaluate(() => window.__cmds.filter((c) => /apply --confirm/.test(c)));
    ok(cmds.length === 1 && cmds[0] === 'sh /data/adb/modules/zygisksu/safe-resetprop.sh apply --confirm', 'confirmed apply runs once ' + cmds);
    // no background work: no timer after the page settled
    const t0 = await p.evaluate(() => window.__timers); const n0 = await p.evaluate(() => window.__cmds.length);
    await p.waitForTimeout(3000);
    const t1 = await p.evaluate(() => window.__timers); const n1 = await p.evaluate(() => window.__cmds.length);
    ok(n1 === n0 && t1 - t0 <= 1, `idle page: commands ${n0}->${n1}, timers ${t0}->${t1}`);
    await ctx.close();
  }
  // ---- unmount owner tile (kernel_hiding.status)
  {
    const KH_KERNEL = 'schema=1\nmode=auto\nsusfs=detected\nsusfs_version=v1.5.9\nunmount_owner=kernel\n';
    const KH_OWN = 'schema=1\nmode=auto\nsusfs=absent\nsusfs_version=\nunmount_owner=krizygisk\n';
    const read = (p) => p.evaluate(() => ({ hidden: document.getElementById('t-hiding').hidden, v: document.getElementById('v-hiding').textContent,
      sub: document.getElementById('v-hiding-sub').textContent, tone: document.getElementById('v-hiding').dataset.tone || '' }));
    for (const [name, kh, lang, check] of [
      ['kernel ru', KH_KERNEL, 'ru', (r) => !r.hidden && r.v === 'Ядро · ⁦SUSFS v1.5.9⁩' && /не дублирует/.test(r.sub) && r.tone === 'good'],
      ['kernel en', KH_KERNEL, 'en', (r) => !r.hidden && r.v === 'Kernel · ⁦SUSFS v1.5.9⁩' && /does not repeat/.test(r.sub)],
      ['kernel forced, no susfs', KH_KERNEL.replace('susfs=detected', 'susfs=no_answer').replace('v1.5.9', ''), 'ru', (r) => !r.hidden && r.v === 'Ядро'],
      ['own', KH_OWN, 'ru', (r) => !r.hidden && r.v === 'KriZygisk' && r.sub === 'Размонтирует KriZygisk' && r.tone === ''],
      ['own zh', KH_OWN, 'zh', (r) => !r.hidden && r.sub === '由 KriZygisk 卸载'],
      ['missing file', '', 'ru', (r) => r.hidden],
      ['unknown owner', 'unmount_owner=magisk\n', 'ru', (r) => r.hidden],
      ['hostile version', KH_KERNEL.replace('v1.5.9', '<img src=x onerror=alert(1)>'), 'ru', (r) => !r.hidden && r.v === 'Ядро · ⁦SUSFS⁩' && !/[<>]/.test(r.v)],
    ]) {
      const { p, ctx } = await open(browser, { status: { kh }, storage: { 'krizygisk.lang': lang }, wait: 400 });
      const r = await read(p);
      ok(check(r), `hiding tile ${name} ` + JSON.stringify(r));
      await ctx.close();
    }
    const { p, ctx } = await open(browser, { wait: 400 });
    const cmd = await p.evaluate(() => window.__cmds.find((c) => /---PROP---/.test(c)) || '');
    ok(/---KH---/.test(cmd) && /base64 < \/data\/system_de\/nyazygisk\/kernel_hiding\.status/.test(cmd), 'status command reads kernel_hiding.status');
    await ctx.close();
  }
  // ---- module results, crash suspension, new settings, report
  {
    const MS = 'schema=1\nreporter=system_server\nmodule=lsposed|loaded\nmodule=znmod|no_entry\n';
    const CP = 'schema=1\nenabled=1\nboot_id=b\nsuspended=znmod\n';
    {
      const { p, ctx } = await open(browser, { status: { ms: MS }, storage: { 'krizygisk.lang': 'ru' }, wait: 400 });
      const r = await p.evaluate(() => ({ states: [...document.querySelectorAll('#module-list [data-state]')].map((b) => b.dataset.state + ':' + b.textContent),
        banner: document.getElementById('v-suspended').hidden }));
      ok(r.states.join(',') === 'loaded:Загружен,no_entry:Нет точки входа' && r.banner, 'module result badges ' + JSON.stringify(r));
      await ctx.close();
    }
    {
      const { p, ctx } = await open(browser, { status: { ms: MS, cp: CP }, storage: { 'krizygisk.lang': 'en' }, wait: 400 });
      const r = await p.evaluate(() => ({ states: [...document.querySelectorAll('#module-list [data-state]')].map((b) => b.dataset.state),
        banner: document.getElementById('v-suspended').textContent, hidden: document.getElementById('v-suspended').hidden }));
      ok(r.states.join(',') === 'loaded,suspended' && !r.hidden && /^ZN Module: crashed Zygote/.test(r.banner), 'suspension beats the load result and shows a banner ' + JSON.stringify(r));
      await ctx.close();
    }
    {
      const evil = 'module=lsposed|<img src=x onerror=alert(1)>\nmodule=x"><b>|loaded\nmodule=znmod|pwned\nsuspended=../../etc\n';
      const { p, ctx } = await open(browser, { status: { ms: evil, cp: evil }, wait: 400 });
      const r = await p.evaluate(() => ({ n: document.querySelectorAll('#module-list [data-state]').length, imgs: document.querySelectorAll('#module-list img, #module-list b').length,
        hidden: document.getElementById('v-suspended').hidden }));
      ok(r.n === 0 && r.imgs === 0 && r.hidden, 'hostile module status is ignored ' + JSON.stringify(r));
      await ctx.close();
    }
    {
      const { p, ctx } = await open(browser, { status: { config: 'denylist_mode=1\ncrash_protection=0\ndmesg_log=1\n' }, storage: { 'krizygisk.lang': 'ru' }, wait: 400 });
      let r = await p.evaluate(() => ({ cp: document.getElementById('crash-protection').checked, dm: document.getElementById('dmesg-log').checked,
        pressed: [...document.querySelectorAll('#denylist-mode-select button')].map((b) => b.getAttribute('aria-pressed')).join(','),
        hint: document.getElementById('denylist-mode-hint').textContent }));
      ok(!r.cp && r.dm && r.pressed === 'false,true,false' && r.hint === 'Размонтировать и не загружать модули', 'settings read from config.prop ' + JSON.stringify(r));
      await p.click('#denylist-mode-select button[data-mode="0"]'); await p.waitForTimeout(200);
      await p.click('label[for="crash-protection"]'); await p.waitForTimeout(200);
      await p.click('label[for="dmesg-log"]'); await p.waitForTimeout(200);
      const cmds = await p.evaluate(() => window.__cmds.filter((c) => /config\.prop\.tmp/.test(c)).map((c) => (c.match(/printf '([a-z_]+=[0-9])/) || [])[1]));
      ok(cmds.join(',') === 'denylist_mode=0,crash_protection=1,dmesg_log=0', 'settings written ' + cmds.join(','));
      r = await p.evaluate(() => document.getElementById('denylist-mode-hint').textContent);
      ok(r === 'KriZygisk не размонтирует их и загружает модули', 'hint follows the mode ' + r);
      await ctx.close();
    }
    {
      const { p, ctx } = await open(browser, { wait: 400 });
      const def = await p.evaluate(() => ({ cp: document.getElementById('crash-protection').checked, dm: document.getElementById('dmesg-log').checked,
        mode: document.querySelector('#denylist-mode-select button[aria-pressed="true"]').dataset.mode }));
      ok(def.cp && !def.dm && def.mode === '2', 'defaults: protection on, dmesg off, mode 2 ' + JSON.stringify(def));
      const before = await p.evaluate(() => window.__cmds.filter((c) => /diagnostics/.test(c)).length);
      ok(before === 0, 'no report is built without a tap');
      await p.click('#btn-report'); await p.waitForTimeout(300);
      const r = await p.evaluate(() => ({ cmds: window.__cmds.filter((c) => /diagnostics/.test(c)), out: document.getElementById('v-report').textContent }));
      ok(r.cmds.length === 1 && r.cmds[0] === 'sh /data/adb/modules/zygisksu/diagnostics.sh export' && r.out === '/sdcard/Download/KriZygisk-report-20261130-120000.tar.gz', 'report on tap ' + JSON.stringify(r));
      await ctx.close();
    }
    for (const [name, report] of [['failed', { code: 1, stdout: '' }], ['odd path', { code: 0, stdout: '<b>x</b>; rm -rf /\n' }]]) {
      const { p, ctx } = await open(browser, { report, wait: 400 });
      await p.click('#btn-report'); await p.waitForTimeout(300);
      const r = await p.evaluate(() => ({ out: document.getElementById('v-report').textContent, toast: document.getElementById('toast').className }));
      ok(r.out === '' && /error/.test(r.toast), `report ${name}: no path shown, error toast ` + JSON.stringify(r));
      await ctx.close();
    }
  }
  // ---- loading, error, empty states
  {
    const a = await open(browser, { hang: true, wait: 300 });
    ok(await a.p.evaluate(() => document.getElementById('v-watch-mode').textContent.length > 0 && document.getElementById('btn-reload').disabled), 'loading state');
    await a.ctx.close();
    const b = await open(browser, { noBridge: true, wait: 300 });
    ok(await b.p.evaluate(() => /Не найден поддерживаемый мост/.test(document.getElementById('toast').textContent) && document.getElementById('v-srp-state').textContent === 'Ещё не запускалось'), 'no bridge: error toast and neutral states');
    await b.ctx.close();
    const c = await open(browser, { apps: '---UIDS---\n', status: { modules: '', prop: PROP.replace(/modules_list=.*\n/, ''), watch: '' }, wait: 400 });
    const e = await c.p.evaluate(() => { setTab('apps'); return { apps: document.getElementById('app-list').textContent.trim(), mods: document.getElementById('module-list').textContent.trim(), watch: document.getElementById('v-watch-mode').textContent }; });
    ok(e.apps === 'Нет пользовательских приложений' && e.mods === 'Нет активных модулей Zygisk' && /Статуса пока нет/.test(e.watch), 'empty states ' + JSON.stringify(e));
    await c.ctx.close();
  }
  // ---- v2.7: short version, memory line, folded details
  {
    const { p, ctx } = await open(browser, { storage: { 'krizygisk.lang': 'en' } });
    let r = await p.evaluate(() => ({ sub: document.getElementById('v-subtitle').textContent, mem: document.getElementById('v-mem').textContent, memHidden: document.getElementById('v-mem').hidden }));
    ok(r.sub === 'v2.7 · KernelSU ksud 1.0.0', 'subtitle carries the short version: ' + r.sub);
    ok(!r.memHidden && r.mem === 'KriZygisk memory: 3.5 MB · monitor 1.2 · daemon 1.7 · companions 0.6', 'memory line sums only KriZygisk processes: ' + r.mem);
    r = await p.evaluate(() => ({ s: shortVersion('v2.6-kri.1 (433-c58f29e-release)'), d: shortVersion('v2.7-debug'), e: shortVersion('') }));
    ok(r.s === 'v2.6-kri.1' && r.d === 'v2.7-debug' && r.e === '', 'older long versions are shortened: ' + JSON.stringify(r));
    r = await p.evaluate(() => [...document.querySelectorAll('#view-overview > section')].map((x) => x.id || x.getAttribute('aria-labelledby')));
    ok(r.join() === 'hero,h-settings,folds,h-srp,h-diag', 'overview order: status, settings, device/modules row, resetprop, diagnostics: ' + r);
    r = await p.evaluate(() => { const a = document.getElementById('btn-fold-env').getBoundingClientRect(), b = document.getElementById('btn-fold-modules').getBoundingClientRect(), st = document.querySelector('[aria-labelledby="h-settings"]').getBoundingClientRect();
      return { row: Math.abs(a.top - b.top) < 1 && a.right <= b.left + 0.5, under: a.top > st.bottom, env: document.getElementById('panel-env').hidden, mods: document.getElementById('panel-modules').hidden,
        ms: document.getElementById('v-modules-sub').textContent, es: document.getElementById('v-env-sub').textContent, n: document.getElementById('v-modules-count').textContent }; });
    ok(r.row && r.under && r.env && r.mods && r.ms === 'LSPosed · ZN Module' && r.es === 'KernelSU · ColorOS 16.0 · SDK 36' && r.n === '2', 'device and modules: one row under the settings, closed, with a digest: ' + JSON.stringify(r));
    await p.click('#btn-fold-env');
    r = await p.evaluate(() => ({ env: !document.getElementById('panel-env').hidden && document.getElementById('v-kernel').getBoundingClientRect().height > 0, exp: document.getElementById('btn-fold-env').getAttribute('aria-expanded') }));
    ok(r.env && r.exp === 'true', 'tapping the device button opens its panel: ' + JSON.stringify(r));
    await p.click('#btn-fold-modules');
    r = await p.evaluate(() => ({ env: document.getElementById('panel-env').hidden, mods: !document.getElementById('panel-modules').hidden }));
    ok(r.env && r.mods, 'one panel at a time: ' + JSON.stringify(r));
    await p.click('#btn-fold-modules');
    ok(await p.evaluate(() => document.getElementById('panel-modules').hidden), 'a second tap closes it');
    r = await p.evaluate(() => { const s = [...document.querySelectorAll('[aria-labelledby="h-settings"] .strong')].map((e) => e.id || e.getAttribute('data-i18n')); return s.slice(0, 2).join(); });
    ok(r === 'plt-engine-label,anonymous_memory', 'PLT hook engine comes first in the settings: ' + r);
    await p.click('#btn-lang');
    r = await p.evaluate(() => { const b = document.getElementById('btn-lang').getBoundingClientRect(), t = document.getElementById('theme-toggle').getBoundingClientRect(), m = document.getElementById('lang-select');
      return { right: b.left >= t.right - 0.5, open: !m.hidden && document.getElementById('btn-lang').getAttribute('aria-expanded') === 'true', inView: m.getBoundingClientRect().left >= 0, code: document.getElementById('v-lang-code').textContent }; });
    ok(r.right && r.open && r.inView && r.code === 'EN', 'language button right of the theme switch opens its menu: ' + JSON.stringify(r));
    await p.mouse.click(5, 700);
    ok(await p.evaluate(() => document.getElementById('lang-select').hidden), 'a tap elsewhere closes the language menu');
    ok(await p.evaluate(() => !document.querySelector('[aria-labelledby="h-settings"] #lang-select')), 'no language row in the settings any more');
    ok(await p.evaluate(() => document.querySelector('[data-tab="apps"] .tab-label').textContent.trim().startsWith('Apps · ')), 'nav bar says Apps');
    r = await p.evaluate(() => ({ srp: document.getElementById('v-srp-state').closest('summary') !== null, watch: document.getElementById('v-watch-state').closest('summary') !== null, open: document.querySelectorAll('details.more[open]').length }));
    ok(r.srp && r.watch && r.open === 0, 'key values stay in the folded summaries: ' + JSON.stringify(r));
    await ctx.close();
    const g = await open(browser, { storage: { 'krizygisk.lang': 'en' }, status: { mm: 'exec_gate\n', prop: PROP.replace('monitor_status=running', 'monitor_status=tracing') } });
    ok(await g.p.evaluate(() => document.getElementById('v-monitor').textContent === 'Exec gate' && document.getElementById('v-monitor').classList.contains('value-good')), 'exec gate shown instead of tracing');
    await g.ctx.close();
    const sm = await open(browser, { storage: { 'krizygisk.lang': 'en' }, status: { bg: 'schema=1\nstate=safe\nfailed_boots=2\nlimit=2\n' } });
    let q = await sm.p.evaluate(() => ({ shown: !document.getElementById('v-safe').hidden, cls: document.getElementById('hero').className, title: document.getElementById('hero-title').textContent, sub: document.getElementById('hero-sub').textContent }));
    ok(q.shown && /tone-warn/.test(q.cls) && q.title === 'Safe mode' && /2 boots in a row/.test(q.sub), 'safe mode hero: ' + JSON.stringify(q));
    await sm.p.click('#btn-safe-retry'); await sm.p.waitForTimeout(150);
    q = await sm.p.evaluate(() => ({ cmd: window.__cmds.some((c) => /diagnostics\.sh guard-clear$/.test(c)), hidden: document.getElementById('v-safe').hidden }));
    ok(q.cmd && q.hidden, 'Try again runs guard-clear: ' + JSON.stringify(q));
    await sm.ctx.close();
    const am = await open(browser, { status: { bg: 'schema=1\nstate=armed\nfailed_boots=1\n' } });
    ok(await am.p.evaluate(() => document.getElementById('v-safe').hidden), 'no safe-mode block when armed');
    await am.ctx.close();
    const n = await open(browser, { status: { mem: '' } });
    ok(await n.p.evaluate(() => document.getElementById('v-mem').hidden), 'no memory line without readings');
    await n.ctx.close();
  }

  await browser.close();
  console.log(`webui: ${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
