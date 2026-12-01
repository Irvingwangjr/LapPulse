// Renders each mockup board in mockups.html to a PNG next to it.
// Usage: node docs/design/2026-12-01-swim-review-and-plan/render.js
const path = require('path');
const { chromium } = require('playwright');

const names = {
  m01: '01-review-card.png',
  m02: '02-score-explainer.png',
  m03: '03-plan-tab-diagnosis-goals.png',
  m04: '04-plan-tab-week-recent.png',
  m05: '05-session-detail-checkoff.png',
  m06: '06-states.png',
};

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1400, height: 1000 }, deviceScaleFactor: 2 });
  await page.goto('file://' + path.join(__dirname, 'mockups.html'));
  await page.evaluate(() => document.fonts.ready);
  for (const [id, file] of Object.entries(names)) {
    await page.locator('#' + id).screenshot({ path: path.join(__dirname, file) });
    console.log('wrote', file);
  }
  await browser.close();
})();
