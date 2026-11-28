// SPDX-License-Identifier: MPL-2.0
// Uses only disposable QA profiles. It never opens a personal browser profile.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import fs from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';

const [bundleArg, evidenceArg] = process.argv.slice(2);
if (!bundleArg || !evidenceArg) throw new Error('Usage: node verify-browser.mjs <bundle> <evidence>');
const bundle = path.resolve(bundleArg);
const engine = path.join(bundle, 'Application', 'brave.exe');
await fs.access(engine);
const evidence = path.join(path.resolve(evidenceArg), 'browser-' + Date.now());
await fs.mkdir(evidence, { recursive: true });
const results = [];
const page = `<!doctype html><meta charset="utf-8"><pre id="result">RUNNING</pre><script>
(async () => {
  const label = new URL(location.href).searchParams.get('write');
  if (label) { document.cookie = 'katqa=' + label + '; path=/; SameSite=Lax'; localStorage.setItem('katqa', label); }
  const db = await new Promise((resolve, reject) => {
    const req = indexedDB.open('katqa', 1);
    req.onupgradeneeded = () => req.result.createObjectStore('kv');
    req.onsuccess = () => resolve(req.result); req.onerror = () => reject(req.error);
  });
  let indexed = null;
  await new Promise((resolve, reject) => {
    const tx = db.transaction('kv', label ? 'readwrite' : 'readonly');
    const store = tx.objectStore('kv');
    if (label) store.put(label, 'label');
    const get = store.get('label'); get.onsuccess = () => { indexed = get.result ?? null; };
    tx.oncomplete = resolve; tx.onerror = () => reject(tx.error);
  });
  db.close();
  const cache = await caches.open('katqa');
  if (label) await cache.put('/sentinel', new Response(label));
  const cached = await cache.match('/sentinel');
  document.getElementById('result').textContent = JSON.stringify({
    cookie: document.cookie, local: localStorage.getItem('katqa'), indexed,
    cache: cached ? await cached.text() : null
  });
})().catch(error => document.getElementById('result').textContent = 'ERROR:' + error.message);
</script>`;
const server = http.createServer((_req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(page);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const origin = 'http://127.0.0.1:' + server.address().port;

async function visit(profile, query, sequence) {
  const args = ['--headless=new', '--no-first-run', '--no-default-browser-check',
    '--user-data-dir=' + path.join(evidence, 'profiles', profile),
    '--dump-dom', '--timeout=15000', '--virtual-time-budget=5000', origin + '/' + query];
  const env = { ...process.env, PATH: 'C:\\Windows\\System32;C:\\Windows' };
  delete env.Path;
  const child = spawn(engine, args, { cwd: bundle, env, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'] });
  let stdout = '', stderr = '';
  child.stdout.on('data', part => { stdout += part; });
  child.stderr.on('data', part => { stderr += part; });
  const outcome = await new Promise((resolve, reject) => {
    let expired = false;
    const timer = setTimeout(() => {
      expired = true;
      // Only the exact test process tree is terminated on timeout.
      spawn('C:\\Windows\\System32\\taskkill.exe', ['/PID', String(child.pid), '/T', '/F'], { windowsHide: true });
    }, 45000);
    child.once('error', error => { clearTimeout(timer); reject(error); });
    child.once('close', (code, signal) => { clearTimeout(timer); resolve({ code, signal, expired }); });
  });
  await fs.writeFile(path.join(evidence, sequence + '.html'), stdout);
  await fs.writeFile(path.join(evidence, sequence + '.stderr.txt'), stderr);
  assert.equal(outcome.expired, false, 'Browser timed out: ' + sequence);
  assert.equal(outcome.code, 0, 'Browser failed: ' + sequence);
  const match = stdout.match(/<pre id="result">([^<]*)<\/pre>/);
  assert.ok(match, 'No test result: ' + sequence);
  const result = JSON.parse(match[1].replaceAll('&quot;', '"').replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>'));
  results.push({ sequence, profile, result });
  return result;
}

function expectLabel(result, expected) {
  assert.equal(result.local, expected);
  assert.equal(result.indexed, expected);
  assert.equal(result.cache, expected);
  assert.equal(result.cookie, expected ? 'katqa=' + expected : '');
}

try {
  expectLabel(await visit('A', '?write=A', '01-write-A'), 'A');
  expectLabel(await visit('B', '', '02-read-fresh-B'), null);
  expectLabel(await visit('A', '', '03-restart-A'), 'A');
  expectLabel(await visit('B', '?write=B', '04-write-B'), 'B');
  expectLabel(await visit('A', '', '05-read-A-again'), 'A');
  expectLabel(await visit('B', '', '06-restart-B'), 'B');
  await fs.writeFile(path.join(evidence, 'result.json'), JSON.stringify({
    passed: true, engine, bundle, cwd: bundle, strippedPath: true,
    sandboxDisabled: false, tests: results,
    scope: 'Cookie, localStorage, IndexedDB and Cache Storage separation and persistence; not an anonymity audit.'
  }, null, 2));
  console.log('PASS: independent engine starts with stripped PATH; two QA profiles keep cookie/localStorage/IndexedDB/Cache Storage separate across restarts.');
  console.log(evidence);
} catch (error) {
  await fs.writeFile(path.join(evidence, 'result.json'), JSON.stringify({ passed: false, error: String(error), tests: results }, null, 2));
  throw error;
} finally { await new Promise(resolve => server.close(resolve)); }
