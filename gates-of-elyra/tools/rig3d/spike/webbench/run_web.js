const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 640, height: 360 } });
  let done;
  const finished = new Promise(r => done = r);
  p.on('console', m => { const t = m.text(); if (t.startsWith('BENCH') || /error/i.test(t)) console.log(t); if (t.startsWith('BENCH')) done(); });
  await p.goto('http://localhost:8765/index.html');
  await Promise.race([finished, new Promise(r => setTimeout(r, 240000))]);
  await b.close();
})();
