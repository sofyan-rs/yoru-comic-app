import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';
import worker from '../src/index.js';

const ctx = { waitUntil() {} };
// Tests never reach the network: a test that needs an answer mocks fetch.
const offline = async () => new Response('offline', { status: 503 });
globalThis.fetch = offline;
afterEach(() => {
  globalThis.fetch = offline;
});

const get = (path) =>
  worker.fetch(new Request(`https://yoru.kurodev.org${path}`), {}, ctx);

function mockApi(status, data) {
  globalThis.fetch = async (url) => {
    assert.equal(
      String(url),
      'https://api-bacakomik.kurodev.org/series/magic-emperor',
    );
    return new Response(JSON.stringify({ data }), { status });
  };
}

test('assetlinks.json names the app and its signing key', async () => {
  const res = await get('/.well-known/assetlinks.json');
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('Content-Type'), 'application/json');
  const entries = await res.json();
  assert.deepEqual(
    entries.map((e) => e.target.package_name),
    ['org.kurodev.yoru', 'org.kurodev.bacakomik'],
  );
  for (const entry of entries) {
    assert.equal(entry.target.sha256_cert_fingerprints.length, 1);
  }
});

test('series page carries the Open Graph preview', async () => {
  mockApi(200, {
    title: 'Magic <Emperor>',
    synopsis: 'Zhuo Yifan is a magic emperor.',
    cover: 'https://api-bacakomik.kurodev.org/img/x',
    format: 'manhua',
    status: 'ongoing',
    releaseDate: '2018',
  });
  const res = await get('/series/magic-emperor?ref=wa');
  const body = await res.text();

  assert.equal(res.status, 200);
  assert.match(
    body,
    /<meta property="og:title" content="Magic &lt;Emperor&gt; — Yoru">/,
  );
  assert.match(
    body,
    /<meta property="og:image" content="https:\/\/api-bacakomik\.kurodev\.org\/img\/x">/,
  );
  assert.match(
    body,
    /og:url" content="https:\/\/yoru\.kurodev\.org\/series\/magic-emperor"/,
  );
  assert.match(
    body,
    /intent:\/\/yoru\.kurodev\.org\/series\/magic-emperor#Intent;scheme=https;package=org\.kurodev\.yoru;/,
  );
  assert.match(body, /manhua · ongoing · 2018/);
});

test('unknown series is a 404 without an open-in-app button', async () => {
  mockApi(404, null);
  const res = await get('/series/magic-emperor');
  assert.equal(res.status, 404);
  assert.doesNotMatch(await res.text(), /Open in the app/);
});

test('API failure still serves a page that opens the app', async () => {
  globalThis.fetch = async () => {
    throw new Error('down');
  };
  const res = await get('/series/magic-emperor');
  const body = await res.text();
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('Cache-Control'), 'no-store');
  assert.match(body, /<h1>Magic Emperor<\/h1>/);
  assert.match(body, /Open in the app/);
});

test('privacy policy names the Drive scope', async () => {
  for (const path of ['/privacy-policy', '/privacy-policy/', '/privacy']) {
    const res = await get(path);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('Content-Type'), 'text/html; charset=utf-8');
    const body = await res.text();
    assert.match(body, /<h1>Privacy Policy<\/h1>/);
    assert.match(body, /drive\.appdata/);
    assert.match(body, /Limited Use/);
  }
});

test('home page describes the app and links the privacy policy', async () => {
  const res = await get('/');
  const body = await res.text();
  assert.equal(res.status, 200);
  assert.match(body, /<h1>Yoru<\/h1>/);
  assert.match(body, /href="\/privacy-policy"/);
  assert.match(body, /Google\s+Drive/);
  assert.match(body, /<link rel="icon" type="image\/png" sizes="32x32" href="\/favicon-32\.png\?v=\d+">/);
});

test('home page tells search engines what the app is', async () => {
  const body = await (await get('/')).text();
  assert.match(body, /<link rel="canonical" href="https:\/\/yoru.kurodev.org\/">/);
  assert.match(body, /<title>Yoru — Free manga, manhwa &amp; manhua reader app<\/title>/);
  const ld = JSON.parse(
    body.match(/<script type="application\/ld\+json">(.*?)<\/script>/s)[1],
  );
  const app = ld['@graph'].find((n) => n['@type'] === 'SoftwareApplication');
  assert.equal(app.offers.price, '0');
  assert.match(app.operatingSystem, /Android.*Linux/);
  assert.ok(app.featureList.includes('Page translation'));
  assert.doesNotMatch(body, /noindex/);
});

test('robots.txt and the sitemap point at the canonical host', async () => {
  const robots = await get('/robots.txt');
  assert.equal(robots.headers.get('Content-Type'), 'text/plain; charset=utf-8');
  assert.match(await robots.text(), /Sitemap: https:\/\/yoru.kurodev.org\/sitemap.xml/);
  const sitemap = await (await get('/sitemap.xml')).text();
  assert.match(sitemap, /<loc>https:\/\/yoru.kurodev.org\/<\/loc>/);
  assert.match(sitemap, /<loc>https:\/\/yoru.kurodev.org\/privacy-policy<\/loc><lastmod>\d{4}-\d{2}-\d{2}<\/lastmod>/);
});

test('series pages are previews, not search results', async () => {
  const body = await (await get('/series/voratoon:some-comic')).text();
  assert.match(body, /<meta name="robots" content="noindex, follow">/);
});

test('favicons are the app icon as PNG', async () => {
  for (const path of ['/favicon.ico', '/favicon-32.png', '/favicon-64.png', '/favicon-64.png?v=2', '/apple-touch-icon.png']) {
    const res = await get(path);
    assert.equal(res.status, 200, path);
    assert.equal(res.headers.get('Content-Type'), 'image/png', path);
    const bytes = new Uint8Array(await res.arrayBuffer());
    // PNG signature.
    assert.deepEqual([...bytes.slice(0, 4)], [0x89, 0x50, 0x4e, 0x47], path);
  }
});

test('other paths', async () => {
  assert.equal((await get('/')).status, 200);
  assert.equal((await get('/series/a/b')).status, 404);
  assert.equal((await get('/series/%3Cx%3E')).status, 404);
  assert.equal((await get('/random')).status, 404);
  const post = await worker.fetch(
    new Request('https://yoru.kurodev.org/', { method: 'POST' }),
    {},
    ctx,
  );
  assert.equal(post.status, 405);
});

test('comics from other sources get a page without an API call', async () => {
  globalThis.fetch = async () => assert.fail('no API call expected');
  for (const path of [
    '/series/mangadex:solo-leveling',
    '/series/mangadex%3Asolo-leveling',
  ]) {
    const res = await get(path);
    assert.equal(res.status, 200);
    const body = await res.text();
    assert.match(body, /Solo Leveling/);
    assert.match(body, /mangadex/);
    assert.match(body, /series\/mangadex:solo-leveling/);
  }
});

test('VoraToon comics get the title, synopsis and cover of its page', async () => {
  const cover =
    'https://cvr.voratoon.id/prod/series/solo-leveling/cover/a.avif?X-Amz-Date=1&amp;X-Amz-Signature=2';
  globalThis.fetch = async (url) => {
    assert.equal(String(url), 'https://voratoon.co/series/solo-leveling');
    return new Response(
      `<meta property="og:title" content="Baca Solo &amp; Leveling | VoraToon"/>
      <meta property="og:description" content="Sung Jinwoo levels up."/>
      <img alt="" referrerPolicy="no-referrer" src="https://cvr.voratoon.id/other.avif"/>
      <img fetchPriority="high" alt="Cover Solo &amp; Leveling" referrerPolicy="no-referrer" src="${cover}"/>`,
      { status: 200 },
    );
  };
  for (const path of ['/series/voratoon:solo-leveling', '/series/voratoon%3Asolo-leveling']) {
    const res = await get(path);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('Cache-Control'), 'public, max-age=3600');
    const body = await res.text();
    assert.match(body, /<h1>Solo &amp; Leveling<\/h1>/);
    assert.match(body, /Sung Jinwoo levels up\./);
    assert.match(body, /VoraToon/);
    assert.ok(body.includes(`<img class="cover" src="${cover}"`));
    assert.ok(body.includes(`<meta property="og:image" content="${cover}">`));
    assert.match(body, /series\/voratoon:solo-leveling/);
  }
});

test('VoraToon failure still serves a page that opens the app', async () => {
  globalThis.fetch = async () => new Response('nope', { status: 503 });
  const res = await get('/series/voratoon:solo-leveling');
  const body = await res.text();
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('Cache-Control'), 'no-store');
  assert.match(body, /<h1>Solo Leveling<\/h1>/);
  assert.doesNotMatch(body, /class="cover"/);
  assert.match(body, /Open in the app/);
});

test('altstore.json lists the iOS IPA of each release, newest first', async () => {
  globalThis.fetch = async (url, init) => {
    assert.match(String(url), /api\.github\.com\/repos\/sofyan-rs\/yoru-comic-app\/releases/);
    assert.ok(init.headers['User-Agent']);
    return new Response(
      JSON.stringify([
        {
          tag_name: 'v2.22.0',
          published_at: '2026-11-20T10:00:00Z',
          body: 'Fixes.\n\n## Which APK?\n\n| File | For |',
          assets: [
            { name: 'Yoru-2.22.0-universal.apk', browser_download_url: 'https://x/apk', size: 9 },
            { name: 'Yoru-2.22.0-ios.ipa', browser_download_url: 'https://x/ipa', size: 15725511 },
          ],
        },
        { tag_name: 'v2.21.3-beta', prerelease: true, assets: [{ name: 'Yoru-2.21.3-ios.ipa' }] },
        { tag_name: 'v2.21.2', published_at: '2026-11-01T10:00:00Z', body: '', assets: [] },
      ]),
      { status: 200 },
    );
  };
  const res = await get('/altstore.json');
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('Content-Type'), 'application/json');
  const source = await res.json();
  assert.equal(source.sourceURL, 'https://yoru.kurodev.org/altstore.json');
  const [app] = source.apps;
  assert.equal(app.bundleIdentifier, 'org.kurodev.yoru');
  assert.deepEqual(app.versions, [
    {
      version: '2.22.0',
      date: '2026-11-20T10:00:00Z',
      localizedDescription: 'Fixes.',
      downloadURL: 'https://x/ipa',
      size: 15725511,
      minOSVersion: '16.0',
    },
  ]);
});

test('altstore.json is not cached when GitHub fails', async () => {
  globalThis.fetch = async () => new Response('rate limited', { status: 403 });
  const res = await get('/altstore.json');
  assert.equal(res.status, 502);
  assert.equal(res.headers.get('Cache-Control'), 'no-store');
});

test('home page badge shows the latest release', async () => {
  globalThis.fetch = async (url) => {
    assert.equal(
      String(url),
      'https://api.github.com/repos/sofyan-rs/yoru-comic-app/releases/latest',
    );
    return Response.json({
      tag_name: 'v2.26.8',
      html_url: 'https://github.com/sofyan-rs/yoru-comic-app/releases/tag/v2.26.8',
    });
  };
  const res = await get('/');
  const body = await res.text();
  assert.match(
    body,
    /<a class="kicker[^"]*" href="https:\/\/github.com\/sofyan-rs\/yoru-comic-app\/releases\/tag\/v2.26.8">.*Latest · v2.26.8/,
  );
  assert.match(res.headers.get('Cache-Control'), /max-age=900/);
});

test('home page badge falls back when GitHub fails', async () => {
  globalThis.fetch = async () => new Response('rate limited', { status: 403 });
  const res = await get('/');
  assert.equal(res.status, 200);
  assert.match(await res.text(), /Free · No ads · No trackers/);
  assert.equal(res.headers.get('Cache-Control'), 'no-store');
});
