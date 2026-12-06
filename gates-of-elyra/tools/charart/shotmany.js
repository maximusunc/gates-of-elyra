// node shotmany.js list.txt   (each line: in.svg out.png scale), transparent background
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const lines = fs.readFileSync(process.argv[2], 'utf8').trim().split('\n');
  const b = await chromium.launch();
  const pages = {};
  for (const ln of lines) {
    const [inp, out, sc] = ln.split(' ');
    const svg = fs.readFileSync(inp, 'utf8');
    const m = svg.match(/width="(\d+)" height="(\d+)"/);
    const w = +m[1], h = +m[2];
    const key = sc || '1';
    if (!pages[key]) pages[key] = await b.newPage({ deviceScaleFactor: +key });
    const p = pages[key];
    await p.setViewportSize({ width: w, height: h });
    await p.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`);
    await p.screenshot({ path: out, omitBackground: true, clip: { x: 0, y: 0, width: w, height: h } });
  }
  await b.close();
})();
