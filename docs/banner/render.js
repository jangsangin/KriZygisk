// Renders banner.svg to a truecolor PNG with Chromium (the system Inter Display font).
// usage: node render.js <banner.svg> <out.png>
const { chromium } = require('playwright'); const fs = require('fs');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1200, height: 800 }, deviceScaleFactor: 1 });
  await p.setContent('<html><body style="margin:0">' + fs.readFileSync(process.argv[2], 'utf8') + '</body></html>');
  await p.evaluate(() => document.fonts.ready);
  await p.screenshot({ path: process.argv[3], clip: { x: 0, y: 0, width: 1200, height: 800 } }); await b.close();
})();
