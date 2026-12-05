#!/usr/bin/env node
// R53 e2e: uji end-to-end backend live view (live_state + live_signals + snapshot + precap).
// Pakai: node r53_e2e.mjs <BASE_URL> login <kode_workspace> <pin>
//    atau: node r53_e2e.mjs <BASE_URL> activate <pin_bootstrap>   (buat workspace uji baru)
// Semua uji bersifat additive + dibersihkan di akhir (bye) — aman untuk workspace produksi.

const BASE = process.argv[2] || 'http://127.0.0.1:8099';
const MODE = process.argv[3] || 'activate';
const ARG2 = process.argv[4] || '';
const ARG3 = process.argv[5] || '';

let cookie = '';
let pass = 0, fail = 0;

async function call(method, path, body, opts = {}) {
  const headers = { ...(opts.noOrigin ? {} : { origin: BASE }) };
  if (cookie) headers.cookie = cookie;
  if (body !== undefined) headers['content-type'] = 'application/json';
  const res = await fetch(BASE + path, {
    method, headers,
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(15000),
  });
  const setc = res.headers.get('set-cookie');
  if (setc) cookie = setc.split(';')[0];
  let data = null;
  try { data = await res.json(); } catch { /* kosong */ }
  return { status: res.status, data };
}

function check(name, ok, detail = '') {
  if (ok) { pass++; console.log(`  ${name}: PASS${detail ? ' — ' + detail : ''}`); }
  else { fail++; console.log(`  ${name}: FAIL${detail ? ' — ' + detail : ''}`); }
}

const main = async () => {
  console.log(`== R53 e2e live view backend ==`);
  console.log(`Target: ${BASE} (mode: ${MODE})`);

  // T0: server hidup
  const st = await call('GET', '/api/system/status', undefined, { noOrigin: true });
  check('T0 server hidup', st.status === 200, JSON.stringify(st.data).slice(0, 60));

  // T1: masuk
  let auth;
  if (MODE === 'login') {
    auth = await call('POST', '/api/auth/login', { code: ARG2, pin: ARG3, device: 'e2e-r53', deviceId: 'e2e-r53-dev' });
  } else {
    auth = await call('POST', '/api/auth/activate', { name: 'UJI-R53', bootstrapPin: ARG2 || '123456', newPin: '654321', device: 'e2e-r53', deviceId: 'e2e-r53-dev' });
  }
  check('T1 masuk workspace', auth.status === 200 || auth.status === 201, `status ${auth.status} ${auth.data?.error?.code ?? ''}`);

  // T2: hello hp
  const h1 = await call('POST', '/api/live/hello', { role: 'hp' });
  check('T2 hello hp', h1.status === 200 && h1.data?.hp_alive === true && h1.data?.pc_alive === false,
    `hp=${h1.data?.hp_alive} pc=${h1.data?.pc_alive}`);

  // T3: hello pc
  const h2 = await call('POST', '/api/live/hello', { role: 'pc' });
  check('T3 hello pc', h2.status === 200 && h2.data?.hp_alive === true && h2.data?.pc_alive === true,
    `hp=${h2.data?.hp_alive} pc=${h2.data?.pc_alive}`);

  // T4: pc kirim offer
  const offer = JSON.stringify({ type: 'offer', sdp: 'v=0\r\no=- 1 1 IN IP4 127.0.0.1\r\ns=-\r\n' });
  const s1 = await call('POST', '/api/live/signal', { role: 'pc', kind: 'offer', payload: offer });
  check('T4 pc kirim offer', s1.status === 200 && s1.data?.ok === true, `status ${s1.status}`);

  // T5: hp poll → dapat offer
  const p1 = await call('GET', '/api/live/signal?role=hp');
  const m1 = p1.data?.messages ?? [];
  check('T5 hp terima offer', p1.status === 200 && m1.length === 1 && m1[0].kind === 'offer' && m1[0].payload === offer,
    `${m1.length} pesan [${m1.map((m) => m.kind).join(',')}]`);

  // T6: hp poll lagi → kosong (konsum-sekali)
  const p2 = await call('GET', '/api/live/signal?role=hp');
  check('T6 konsum-sekali', (p2.data?.messages ?? []).length === 0, `${(p2.data?.messages ?? []).length} pesan`);

  // T7: hp kirim answer + 2 ice
  const a1 = await call('POST', '/api/live/signal', { role: 'hp', kind: 'answer', payload: '{"type":"answer"}' });
  const a2 = await call('POST', '/api/live/signal', { role: 'hp', kind: 'ice', payload: '[{"candidate":"c1"},{"candidate":"c2"}]' });
  const a3 = await call('POST', '/api/live/signal', { role: 'hp', kind: 'ice', payload: '[{"candidate":"c3"}]' });
  check('T7 hp kirim answer+ice', a1.status === 200 && a2.status === 200 && a3.status === 200,
    `${a1.status}/${a2.status}/${a3.status}`);

  // T8: pc poll → 3 pesan berurutan
  const p3 = await call('GET', '/api/live/signal?role=pc');
  const m3 = p3.data?.messages ?? [];
  check('T8 pc terima answer+ice', m3.length === 3 && m3[0].kind === 'answer' && m3[1].kind === 'ice' && m3[2].kind === 'ice',
    `${m3.length} pesan [${m3.map((m) => m.kind).join(',')}]`);

  // T9: hint laju (rate) dari pc → hp
  await call('POST', '/api/live/signal', { role: 'pc', kind: 'rate', payload: '{"ms":1200}' });
  const p4 = await call('GET', '/api/live/signal?role=hp');
  const m4 = p4.data?.messages ?? [];
  check('T9 hint laju snapshot', m4.length === 1 && m4[0].kind === 'rate' && m4[0].payload === '{"ms":1200}',
    `payload ${m4[0]?.payload ?? ''}`);

  // T10: fallback snapshot — hp dorong, pc tarik
  const snap = 'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAA';
  const s2 = await call('POST', '/api/live/snapshot', { data: snap });
  const g1 = await call('GET', '/api/live/snapshot');
  check('T10 snapshot dorong-tarik', s2.status === 200 && g1.data?.data === snap && (g1.data?.ts ?? 0) > 0,
    `ts=${g1.data?.ts} len=${(g1.data?.data ?? '').length}`);

  // T11: snapshot stabil (ts tak berubah tanpa dorongan baru) + hp_alive tetap
  const g2 = await call('GET', '/api/live/snapshot');
  check('T11 snapshot stabil', g2.data?.ts === g1.data?.ts && g2.data?.hp_alive === true,
    `ts sama=${g2.data?.ts === g1.data?.ts} hp=${g2.data?.hp_alive}`);

  // T12: validasi role & kind
  const v1 = await call('POST', '/api/live/signal', { role: 'tablet', kind: 'offer', payload: '{}' });
  const v2 = await call('POST', '/api/live/signal', { role: 'pc', kind: 'hack', payload: '{}' });
  check('T12 validasi role/kind', v1.status === 400 && v2.status === 400, `role=${v1.status} kind=${v2.status}`);

  // T13: muatan sinyal kebesaran (70 KB > 64 KB)
  const big = 'x'.repeat(70_000);
  const v3 = await call('POST', '/api/live/signal', { role: 'pc', kind: 'ice', payload: big });
  check('T13 muatan besar ditolak', v3.status === 413, `status ${v3.status}`);

  // T14: snapshot bukan data URL
  const v4 = await call('POST', '/api/live/snapshot', { data: 'bukan-data-url' });
  check('T14 snapshot invalid ditolak', v4.status === 400, `status ${v4.status}`);

  // T15: tanpa cookie → 401
  const saved = cookie; cookie = '';
  const v5 = await call('GET', '/api/live/signal?role=hp');
  cookie = saved;
  check('T15 tanpa sesi ditolak', v5.status === 401, `status ${v5.status}`);

  // T16: POST tanpa Origin → 403
  const v6 = await call('POST', '/api/live/hello', { role: 'hp' }, { noOrigin: true });
  check('T16 tanpa Origin ditolak', v6.status === 403, `status ${v6.status}`);

  // T17: alur jepret remote + form Ruang Kendali + precap
  const sh = await call('POST', '/api/shutter', { childName: 'Anak Uji R53', childClass: 'Kelas A', activity: 'Bermain Balon' });
  const cmdId = sh.data?.id ?? '';
  const pend = await call('GET', '/api/shutter/pending');
  const pre = 'data:image/jpeg;base64,QUJDREVGR0hJSktMTU5PUFFSU1RVVldYWQ==';
  const pc1 = await call('POST', '/api/shutter/precap', { id: cmdId, data: pre });
  const pc2 = await call('GET', `/api/shutter/precap?id=${cmdId}`);
  check('T17 jepret+form+precap', sh.status === 200 && !!cmdId && pend.data?.pending === true && pend.data?.id === cmdId
    && pend.data?.childName === 'Anak Uji R53' && pend.data?.childClass === 'Kelas A' && pend.data?.activity === 'Bermain Balon'
    && pc1.data?.matched === true && pc2.data?.precap === pre,
    `id=${cmdId.slice(0, 8)}… form=${pend.data?.childName}/${pend.data?.childClass}/${pend.data?.activity} matched=${pc1.data?.matched}`);

  // T17b: perintah tanpa form (jalur lama) → field null, preset HP tak tersentuh
  const sh2 = await call('POST', '/api/shutter', {});
  const pend2a = await call('GET', '/api/shutter/pending');
  check('T17b jepret jalur lama (form null)', !!sh2.data?.id && pend2a.data?.pending === true
    && pend2a.data?.childName === null && pend2a.data?.childClass === null && pend2a.data?.activity === null,
    `form=${pend2a.data?.childName}/${pend2a.data?.childClass}/${pend2a.data?.activity}`);

  // T18: perintah terkonsumsi sekali
  const pend2 = await call('GET', '/api/shutter/pending');
  check('T18 jepret konsum-sekali', pend2.data?.pending === false, `pending=${pend2.data?.pending}`);

  // T19: bye signal + bersih-bersih
  await call('POST', '/api/live/signal', { role: 'pc', kind: 'bye', payload: '{}' });
  const p5 = await call('GET', '/api/live/signal?role=hp');
  const m5 = p5.data?.messages ?? [];
  const bye = await call('POST', '/api/live/bye', {});
  const g3 = await call('GET', '/api/live/snapshot');
  check('T19 bye + bersih-bersih', m5.length === 1 && m5[0].kind === 'bye' && bye.status === 200
    && g3.data?.ts === 0 && g3.data?.data === '',
    `bye-msg=${m5[0]?.kind ?? '-'} status=${bye.status} ts=${g3.data?.ts}`);

  // T20: hello ulang setelah bye = keadaan segar (idempoten)
  const h3 = await call('POST', '/api/live/hello', { role: 'hp' });
  check('T20 hello ulang pasca-bye', h3.status === 200 && h3.data?.hp_alive === true && h3.data?.pc_alive === false,
    `hp=${h3.data?.hp_alive} pc=${h3.data?.pc_alive}`);

  // T21-T23: isolasi antar-workspace — sinyal & snapshot workspace ini tidak bocor ke workspace lain.
  await call('POST', '/api/live/signal', { role: 'pc', kind: 'offer', payload: '{"type":"offer","sdp":"RahasiaWS1"}' });
  const snapWs1 = 'data:image/jpeg;base64,V1MxU05BUFNIT1Q=';
  await call('POST', '/api/live/snapshot', { data: snapWs1 });
  const cookie1 = cookie;
  const ws2 = MODE === 'login' ? null : await call('POST', '/api/auth/activate', { name: 'UJI-R53-B', bootstrapPin: (MODE === 'login' ? '' : ARG2) || '123456', newPin: '654321', device: 'e2e-r53-b', deviceId: 'e2e-r53-dev-b' });
  if (ws2) {
    const leak1 = await call('GET', '/api/live/signal?role=hp');
    const leak2 = await call('GET', '/api/live/snapshot');
    check('T21 isolasi sinyal', (leak1.data?.messages ?? []).length === 0, `${(leak1.data?.messages ?? []).length} pesan bocor`);
    check('T22 isolasi snapshot', (leak2.data?.ts ?? 0) === 0 && (leak2.data?.data ?? '') === '', `ts=${leak2.data?.ts}`);
    const precapLeak = await call('GET', `/api/shutter/precap?id=${cmdId}`);
    check('T23 isolasi precap', (precapLeak.data?.precap ?? 'x') === '', `precap len=${(precapLeak.data?.precap ?? '').length}`);
    await call('POST', '/api/live/bye', {});
    cookie = cookie1; // kembali ke workspace utama
  } else {
    console.log('  T21-T23 isolasi: LEWATI (mode login tunggal)');
  }

  // T24: bersih-bersih akhir workspace utama
  const fin = await call('POST', '/api/live/bye', {});
  check('T24 bersih-bersih akhir', fin.status === 200, `status ${fin.status}`);

  console.log(`\n== HASIL: ${pass} PASS / ${fail} FAIL ==`);
  process.exit(fail === 0 ? 0 : 1);
};

main().catch((e) => { console.error('e2e error:', e.message); process.exit(1); });
