// SPDX-License-Identifier: MPL-2.0
// Uses only disposable QA profiles. It never opens a personal browser profile.
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const [bundleArg, evidenceArg, qaToolsArg] = process.argv.slice(2);
if (!bundleArg || !evidenceArg || !qaToolsArg) throw new Error('Usage: node verify-browser.mjs <bundle> <evidence> <qa-tools>');
const { default: puppeteer } = await import(pathToFileURL(path.join(path.resolve(qaToolsArg), 'node_modules/puppeteer-core/lib/puppeteer/puppeteer-core.js')).href);
const bundle = path.resolve(bundleArg);
const engine = path.join(bundle, 'Application', 'brave.exe');
await fs.access(engine);
const evidence = path.join(path.resolve(evidenceArg), 'browser-' + Date.now());
await fs.mkdir(evidence, { recursive: true });
process.chdir(bundle);
const results = [];
const page = `<!doctype html><meta charset="utf-8"><pre id="result">RUNNING</pre><script>
(async () => {
  const label = new URL(location.href).searchParams.get('write');
  if (label) { document.cookie = 'katqa=' + label + '; path=/; SameSite=Lax; Max-Age=86400'; localStorage.setItem('katqa', label); }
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
  if (label) {
    await navigator.serviceWorker.register('/sw.js');
    await navigator.serviceWorker.ready;
  }
  const workers = await navigator.serviceWorker.getRegistrations();
  document.getElementById('result').textContent = JSON.stringify({
    cookie: document.cookie, local: localStorage.getItem('katqa'), indexed,
    cache: cached ? await cached.text() : null, serviceWorkers: workers.length
  });
})().catch(error => document.getElementById('result').textContent = 'ERROR:' + error.message);
</script>`;
const server = http.createServer((req, res) => {
  if (req.url === '/sw.js') {
    res.writeHead(200, { 'Content-Type': 'application/javascript', 'Cache-Control': 'no-store' });
    res.end("self.addEventListener('install', () => self.skipWaiting()); self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));");
    return;
  }
  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(page);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const origin = 'http://127.0.0.1:' + server.address().port;

async function visit(profile, query, sequence) {
  const env = Object.fromEntries(Object.entries(process.env).filter(([key]) => key.toUpperCase() !== 'PATH'));
  env.PATH = path.join(process.env.SystemRoot, 'System32') + ';' + process.env.SystemRoot;
  // Only the CDP pipe and normal headless flags are added: no sandbox or TLS bypass.
  const args = ['--headless=new', '--remote-debugging-pipe', '--no-first-run',
    '--no-default-browser-check', '--user-data-dir=' + path.join(evidence, 'profiles', profile), 'about:blank'];
  const browser = await puppeteer.launch({ executablePath: engine, browser: 'chrome',
    ignoreDefaultArgs: true, args, pipe: true, env, timeout: 45000,
    headless: true });
  try {
    const actualArgs = browser.process().spawnargs;
    assert.ok(!actualArgs.some(arg => /no-sandbox|disable-setuid-sandbox|ignore-certificate-errors/.test(arg)));
    await fs.writeFile(path.join(evidence, sequence + '.command.json'), JSON.stringify(actualArgs, null, 2));
    const tab = await browser.newPage();
    await tab.goto(origin + '/' + query, { waitUntil: 'domcontentloaded', timeout: 30000 });
    await tab.waitForFunction(() => {
      const result = document.querySelector('#result');
      return result && result.textContent !== 'RUNNING';
    }, { timeout: 30000 });
    await fs.writeFile(path.join(evidence, sequence + '.html'), await tab.content());
    const result = JSON.parse(await tab.$eval('#result', el => el.textContent));
    results.push({ sequence, profile, result });
    return result;
  } finally { await browser.close(); }
}

function expectLabel(result, expected) {
  assert.equal(result.local, expected);
  assert.equal(result.indexed, expected);
  assert.equal(result.cache, expected);
  assert.equal(result.cookie, expected ? 'katqa=' + expected : '');
  assert.equal(result.serviceWorkers, expected ? 1 : 0);
}

try {
  expectLabel(await visit('A', '?write=A', '01-write-A'), 'A');
  expectLabel(await visit('B', '', '02-read-fresh-B'), null);
  expectLabel(await visit('A', '', '03-restart-A'), 'A');
  expectLabel(await visit('B', '?write=B', '04-write-B'), 'B');
  expectLabel(await visit('A', '', '05-read-A-again'), 'A');
  expectLabel(await visit('B', '', '06-restart-B'), 'B');
  const simultaneous = await Promise.all([
    visit('A', '', '07-concurrent-A'), visit('B', '', '08-concurrent-B')
  ]);
  expectLabel(simultaneous[0], 'A');
  expectLabel(simultaneous[1], 'B');
  await fs.writeFile(path.join(evidence, 'result.json'), JSON.stringify({
    passed: true, engine, bundle, cwd: bundle, strippedPath: true,
    sandboxDisabled: false, tests: results,
    scope: 'Cookie, localStorage, IndexedDB, Cache Storage and service worker separation and persistence, including simultaneous processes; not an anonymity audit.'
  }, null, 2));
  console.log('PASS: packaged engine starts with stripped PATH; two QA profiles keep cookie/localStorage/IndexedDB/Cache Storage/service workers separate across restarts and simultaneous processes.');
  console.log(evidence);
} catch (error) {
  await fs.writeFile(path.join(evidence, 'result.json'), JSON.stringify({ passed: false, error: String(error), tests: results }, null, 2));
  throw error;
} finally { await new Promise(resolve => server.close(resolve)); }
