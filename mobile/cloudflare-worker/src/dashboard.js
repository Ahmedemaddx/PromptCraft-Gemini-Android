// Built-in lightweight RTL Arabic + English Admin Dashboard for Prompt Gemini.
// Accessible at: https://<your-worker>.workers.dev/admin

export function renderAdminDashboardHtml() {
  return `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Prompt Gemini — لوحة التحكم والإحصائيات</title>
  <style>
    :root {
      --bg: #090d16;
      --surface: #111827;
      --elevated: #172033;
      --border: #1f2d45;
      --text: #f8fafc;
      --muted: #94a3b8;
      --blue: #3b82f6;
      --violet: #8b5cf6;
      --cyan: #0ea5e9;
      --ok: #10b981;
      --warn: #f59e0b;
      --danger: #ef4444;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: system-ui, -apple-system, "Segoe UI", Tahoma, sans-serif;
      background: var(--bg);
      color: var(--text);
      min-height: 100vh;
      padding: 20px;
      line-height: 1.5;
    }
    .container { max-width: 1120px; margin: 0 auto; }
    header {
      display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between;
      gap: 12px; margin-bottom: 22px; padding-bottom: 16px; border-bottom: 1px solid var(--border);
    }
    .brand { display: flex; align-items: center; gap: 12px; }
    .logo {
      width: 44px; height: 44px; border-radius: 13px;
      background: linear-gradient(135deg, var(--violet), var(--blue), var(--cyan));
      display: grid; place-items: center; font-weight: 900; font-size: 19px;
    }
    h1 { font-size: 20px; font-weight: 800; }
    .sub { font-size: 12.5px; color: var(--muted); }
    .card {
      background: var(--surface); border: 1px solid var(--border);
      border-radius: 18px; padding: 18px; margin-bottom: 16px;
    }
    .card h2 { font-size: 15px; font-weight: 800; margin-bottom: 14px; display: flex; align-items: center; gap: 8px; }
    .kpis {
      display: grid; grid-template-columns: repeat(auto-fit, minmax(170px, 1fr));
      gap: 12px; margin-bottom: 16px;
    }
    .kpi {
      background: var(--surface); border: 1px solid var(--border);
      border-radius: 16px; padding: 15px;
    }
    .kpi .label { font-size: 12px; color: var(--muted); font-weight: 600; }
    .kpi .val { font-size: 26px; font-weight: 900; margin-top: 4px; font-variant-numeric: tabular-nums; }
    .kpi .hint { font-size: 11px; color: var(--cyan); margin-top: 2px; }
    .grid2 { display: grid; grid-template-columns: repeat(auto-fit, minmax(320px, 1fr)); gap: 16px; }
    table { width: 100%; border-collapse: collapse; font-size: 13px; }
    th, td { padding: 9px 8px; text-align: right; border-bottom: 1px solid var(--border); }
    th { color: var(--muted); font-weight: 700; font-size: 11.5px; }
    .bar-wrap { background: var(--elevated); border-radius: 99px; height: 7px; overflow: hidden; min-width: 70px; }
    .bar { background: linear-gradient(90deg, var(--violet), var(--blue)); height: 100%; border-radius: 99px; }
    .row-actions { display: flex; gap: 8px; flex-wrap: wrap; }
    input, textarea, select {
      width: 100%; background: var(--elevated); color: var(--text);
      border: 1px solid var(--border); border-radius: 12px; padding: 10px 12px;
      font-size: 13px; outline: none; font-family: inherit;
    }
    input:focus, textarea:focus { border-color: var(--blue); }
    button {
      background: var(--blue); color: #fff; border: none; border-radius: 12px;
      padding: 10px 16px; font-size: 13px; font-weight: 700; cursor: pointer;
    }
    button:hover { opacity: 0.92; }
    button.secondary { background: var(--elevated); border: 1px solid var(--border); color: var(--text); }
    button.ok { background: var(--ok); }
    .login-box { max-width: 400px; margin: 90px auto; }
    .field { margin-bottom: 12px; }
    .field label { display: block; font-size: 12px; color: var(--muted); margin-bottom: 5px; font-weight: 700; }
    .badge {
      display: inline-block; padding: 3px 9px; border-radius: 999px;
      font-size: 11px; font-weight: 800; background: #172554; color: #93c5fd;
    }
    .msg { padding: 10px 12px; border-radius: 12px; font-size: 12.5px; margin-top: 10px; display: none; }
    .msg.ok { display: block; background: #062c22; color: #6ee7b7; border: 1px solid #059669; }
    .msg.err { display: block; background: #311015; color: #fca5a5; border: 1px solid #dc2626; }
    .hidden { display: none !important; }
    .days-chart { display: flex; align-items: flex-end; gap: 6px; height: 120px; padding-top: 12px; }
    .day-col { flex: 1; display: flex; flex-direction: column; align-items: center; gap: 4px; }
    .day-bar { width: 100%; max-width: 34px; border-radius: 8px 8px 3px 3px; background: linear-gradient(180deg, var(--cyan), var(--blue)); min-height: 4px; }
    .day-lbl { font-size: 10px; color: var(--muted); direction: ltr; }
    .day-num { font-size: 10.5px; font-weight: 700; color: var(--text); }
  </style>
</head>
<body>
  <div class="container">
    <!-- Login View -->
    <div id="loginView" class="card login-box">
      <div class="brand" style="margin-bottom: 16px;">
        <div class="logo">PG</div>
        <div>
          <h1>لوحة تحكم Prompt Gemini</h1>
          <div class="sub">ByteAhmed · Cloudflare Workers + D1</div>
        </div>
      </div>
      <div class="field">
        <label>كلمة مرور الإدارة (ADMIN_PASSWORD)</label>
        <input id="passInput" type="password" placeholder="أدخل كلمة المرور..." autocomplete="current-password" />
      </div>
      <button id="loginBtn" style="width:100%">دخول اللوحة</button>
      <div id="loginMsg" class="msg"></div>
    </div>

    <!-- Dashboard View -->
    <div id="dashView" class="hidden">
      <header>
        <div class="brand">
          <div class="logo">PG</div>
          <div>
            <h1>لوحة تحكم Prompt Gemini</h1>
            <div class="sub">إحصائيات حية · الدول · الأجهزة · التحديثات · المفاتيح السحابية</div>
          </div>
        </div>
        <div class="row-actions">
          <span id="keysCountBadge" class="badge">المفاتيح السحابية: -</span>
          <button id="refreshBtn" class="secondary">تحديث البيانات</button>
          <button id="logoutBtn" class="secondary">خروج</button>
        </div>
      </header>

      <div class="kpis">
        <div class="kpi"><div class="label">إجمالي المستخدمين</div><div id="kTotal" class="val">-</div><div class="hint">أجهزة فريدة</div></div>
        <div class="kpi"><div class="label">نشط اليوم (توقيت PT)</div><div id="kDau" class="val">-</div><div id="kDayLbl" class="hint">-</div></div>
        <div class="kpi"><div class="label">نشط آخر 7 أيام</div><div id="kWau" class="val">-</div><div class="hint">Weekly Active</div></div>
        <div class="kpi"><div class="label">نشط آخر 30 يوماً</div><div id="kMau" class="val">-</div><div class="hint">Monthly Active</div></div>
        <div class="kpi"><div class="label">إجمالي استخراج برومبت</div><div id="kExtracts" class="val">-</div><div class="hint">Extract Studio</div></div>
        <div class="kpi"><div class="label">إجمالي دمج الهوية</div><div id="kFusions" class="val">-</div><div class="hint">Identity Studio</div></div>
      </div>

      <div class="card">
        <h2>النشاط اليومي (آخر 14 يوماً)</h2>
        <div id="daysChart" class="days-chart"></div>
      </div>

      <div class="grid2">
        <div class="card">
          <h2>المستخدمون حسب الدولة</h2>
          <table>
            <thead><tr><th>الدولة</th><th>المستخدمون</th><th>النسبة</th></tr></thead>
            <tbody id="countriesBody"></tbody>
          </table>
        </div>
        <div class="card">
          <h2>أكثر موديلات الهواتف وإصدارات التطبيق</h2>
          <table>
            <thead><tr><th>الموديل</th><th>العدد</th></tr></thead>
            <tbody id="modelsBody"></tbody>
          </table>
          <div style="height:14px"></div>
          <table>
            <thead><tr><th>إصدار التطبيق</th><th>العدد</th></tr></thead>
            <tbody id="versionsBody"></tbody>
          </table>
        </div>
      </div>

      <div class="card">
        <h2>التحكم عن بُعد في التطبيق والتحديثات (فوري بدون إعادة رفع Worker)</h2>
        <div class="grid2">
          <div>
            <div class="field">
              <label>الحصة اليومية المجانية للبرنامج (عدد الصور/يوم)</label>
              <input id="cfgLimit" type="number" min="1" max="50" />
            </div>
            <div class="field">
              <label>تحديث إجباري؟ (Force Update)</label>
              <select id="cfgForce">
                <option value="false">لا (اختياري — يمكن للمستخدم التأجيل)</option>
                <option value="true">نعم (إجباري — يطلب التحديث قبل المتابعة)</option>
              </select>
            </div>
            <div class="field">
              <label>تجاوز رقم الإصدار الأحدث يدوياً (اختياري — اتركه فارغاً للقراءة التلقائية من GitHub Releases)</label>
              <input id="cfgLatestVer" placeholder="مثال: 2.2.0" dir="ltr" />
            </div>
            <div class="field">
              <label>رقم البناء الأحدث (Latest Build Number — اختياري)</label>
              <input id="cfgLatestBuild" type="number" placeholder="مثال: 3" dir="ltr" />
            </div>
          </div>
          <div>
            <div class="field">
              <label>ملاحظات التحديث بالعربية (تظهر للمستخدم في نافذة التحديث)</label>
              <textarea id="cfgNotesAr" rows="3" placeholder="مثال: تحسينات في السرعة وإصلاحات مهمة..."></textarea>
            </div>
            <div class="field">
              <label>Release Notes (English)</label>
              <textarea id="cfgNotesEn" rows="2" dir="ltr" placeholder="Performance improvements and bug fixes..."></textarea>
            </div>
            <div class="field">
              <label>رابط APK مخصص (اختياري — اتركه فارغاً لاستخدام GitHub Releases تلقائياً)</label>
              <input id="cfgApkUrl" dir="ltr" placeholder="https://github.com/.../app-arm64-v8a-release.apk" />
            </div>
          </div>
        </div>
        <button id="saveCfgBtn" class="ok">حفظ الإعدادات السحابية الآن</button>
        <div id="cfgMsg" class="msg"></div>
      </div>
    </div>
  </div>

  <script>
    const TOKEN_KEY = 'pg_admin_pass_v1';
    const $ = (id) => document.getElementById(id);

    function flagEmoji(code) {
      if (!code || code.length !== 2 || code === 'XX') return '🌍';
      const base = 127397;
      return String.fromCodePoint(...code.toUpperCase().split('').map(c => base + c.charCodeAt(0)));
    }

    function esc(s) {
      return String(s ?? '').replace(/[&<>"']/g, m => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[m]));
    }

    async function api(path, opts = {}) {
      const pass = sessionStorage.getItem(TOKEN_KEY) || '';
      const headers = Object.assign({ 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + pass }, opts.headers || {});
      const res = await fetch(path, Object.assign({}, opts, { headers }));
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || ('HTTP ' + res.status));
      return data;
    }

    async function loadStats() {
      const d = await api('/admin/api/stats');
      $('kTotal').textContent = d.summary.total_devices.toLocaleString();
      $('kDau').textContent = d.summary.dau.toLocaleString();
      $('kDayLbl').textContent = 'يوم PT: ' + d.pacific_day;
      $('kWau').textContent = d.summary.wau.toLocaleString();
      $('kMau').textContent = d.summary.mau.toLocaleString();
      $('kExtracts').textContent = d.summary.total_extracts.toLocaleString();
      $('kFusions').textContent = d.summary.total_fusions.toLocaleString();
      $('keysCountBadge').textContent = 'المفاتيح السحابية المفعّلة: ' + d.configured_keys_count;

      // Countries
      const total = Math.max(1, d.summary.total_devices);
      $('countriesBody').innerHTML = (d.countries || []).map(c => {
        const pct = Math.round((c.cnt / total) * 100);
        return '<tr><td>' + flagEmoji(c.country) + ' ' + esc(c.country) + '</td><td>' + c.cnt + '</td><td><div class="bar-wrap"><div class="bar" style="width:' + pct + '%"></div></div></td></tr>';
      }).join('') || '<tr><td colspan="3" style="color:var(--muted)">لا توجد بيانات بعد</td></tr>';

      // Models
      $('modelsBody').innerHTML = (d.device_models || []).map(m =>
        '<tr><td dir="ltr" style="text-align:left">' + esc(m.device_model || 'Unknown') + '</td><td>' + m.cnt + '</td></tr>'
      ).join('') || '<tr><td colspan="2" style="color:var(--muted)">لا توجد بيانات بعد</td></tr>';

      // Versions
      $('versionsBody').innerHTML = (d.app_versions || []).map(v =>
        '<tr><td dir="ltr" style="text-align:left">v' + esc(v.app_version || '?') + ' (#' + esc(v.build_number) + ')</td><td>' + v.cnt + '</td></tr>'
      ).join('') || '<tr><td colspan="2" style="color:var(--muted)">لا توجد بيانات بعد</td></tr>';

      // 14-day chart
      const days = (d.daily_series || []).slice().reverse();
      const maxVal = Math.max(1, ...days.map(x => x.active_devices));
      $('daysChart').innerHTML = days.map(x => {
        const h = Math.max(6, Math.round((x.active_devices / maxVal) * 86));
        return '<div class="day-col"><div class="day-num">' + x.active_devices + '</div><div class="day-bar" style="height:' + h + 'px"></div><div class="day-lbl">' + esc(x.pacific_day.slice(5)) + '</div></div>';
      }).join('') || '<div style="color:var(--muted);font-size:12px">ستظهر البيانات اليومية هنا فور استخدام التطبيق</div>';

      // Remote config form
      const cfg = d.config || {};
      $('cfgLimit').value = cfg.daily_free_limit || d.default_daily_limit || 4;
      $('cfgForce').value = cfg.force_update === 'true' ? 'true' : 'false';
      $('cfgLatestVer').value = cfg.latest_version || '';
      $('cfgLatestBuild').value = cfg.latest_build || '';
      $('cfgNotesAr').value = cfg.release_notes_ar || '';
      $('cfgNotesEn').value = cfg.release_notes_en || '';
      $('cfgApkUrl').value = cfg.apk_universal_url || '';
    }

    async function doLogin() {
      const pass = $('passInput').value.trim();
      if (!pass) return;
      sessionStorage.setItem(TOKEN_KEY, pass);
      $('loginMsg').className = 'msg';
      try {
        await loadStats();
        $('loginView').classList.add('hidden');
        $('dashView').classList.remove('hidden');
      } catch (e) {
        sessionStorage.removeItem(TOKEN_KEY);
        $('loginMsg').textContent = 'كلمة المرور غير صحيحة أو حدث خطأ: ' + e.message;
        $('loginMsg').className = 'msg err';
      }
    }

    $('loginBtn').onclick = doLogin;
    $('passInput').onkeydown = (e) => { if (e.key === 'Enter') doLogin(); };
    $('refreshBtn').onclick = loadStats;
    $('logoutBtn').onclick = () => {
      sessionStorage.removeItem(TOKEN_KEY);
      $('dashView').classList.add('hidden');
      $('loginView').classList.remove('hidden');
      $('passInput').value = '';
    };

    $('saveCfgBtn').onclick = async () => {
      $('cfgMsg').className = 'msg';
      try {
        await api('/admin/api/config', {
          method: 'POST',
          body: JSON.stringify({
            daily_free_limit: String($('cfgLimit').value || '4'),
            force_update: $('cfgForce').value,
            latest_version: $('cfgLatestVer').value.trim(),
            latest_build: $('cfgLatestBuild').value.trim(),
            release_notes_ar: $('cfgNotesAr').value.trim(),
            release_notes_en: $('cfgNotesEn').value.trim(),
            apk_universal_url: $('cfgApkUrl').value.trim(),
          }),
        });
        $('cfgMsg').textContent = 'تم حفظ الإعدادات بنجاح وستنعكس فوراً على جميع المستخدمين!';
        $('cfgMsg').className = 'msg ok';
      } catch (e) {
        $('cfgMsg').textContent = 'فشل الحفظ: ' + e.message;
        $('cfgMsg').className = 'msg err';
      }
    };

    if (sessionStorage.getItem(TOKEN_KEY)) {
      loadStats().then(() => {
        $('loginView').classList.add('hidden');
        $('dashView').classList.remove('hidden');
      }).catch(() => sessionStorage.removeItem(TOKEN_KEY));
    }
  </script>
</body>
</html>`;
}
