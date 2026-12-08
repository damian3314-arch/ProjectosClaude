/** Saca la infografía a PNG.  node sacar.mjs */
import { chromium } from '../../tumbao-reservas/node_modules/playwright-core/index.mjs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
const AQUI = dirname(fileURLToPath(import.meta.url));
const nav = await chromium.launch({ executablePath: process.env.CHROMIUM || '/opt/pw-browsers/chromium-1194/chrome-linux/chrome', args: ['--no-sandbox'] });
const pg = await nav.newPage({ viewport: { width: 1080, height: 1400 }, deviceScaleFactor: 1.5 });
await pg.goto('file://' + join(AQUI, 'infografia.html'));
await pg.evaluate(() => document.fonts.ready);
await pg.waitForTimeout(300);
await pg.screenshot({ path: join(AQUI, 'infografia-diciembre.png'), fullPage: true });
console.log('✓ infografia-diciembre.png');
await nav.close();
