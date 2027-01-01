// node render.mjs desde hasta [paso]  → cuadros PNG en $OUT
import { createRequire } from 'module'; import fs from 'fs'; import { fileURLToPath } from 'url'; import path from 'path';
const D=path.dirname(fileURLToPath(import.meta.url)); const { chromium } = createRequire(D+'/../../tumbao-reservas/')('playwright-core');
const [a,b,s=1]=process.argv.slice(2).map(Number); const OUT=process.env.OUT; fs.mkdirSync(OUT,{recursive:true});
const br=await chromium.launch({executablePath:'/opt/pw-browsers/chromium',args:['--no-sandbox','--allow-file-access-from-files']}); const p=await br.newPage({viewport:{width:1080,height:1920}});
p.on('pageerror',e=>console.log('ERR',e.message)); await p.goto('file://'+D+'/escena.html'); await p.evaluate(()=>window.listo);
if(a===0) fs.writeFileSync(OUT+'/letras.json',JSON.stringify(await p.evaluate(()=>({letras:LETRAS,cierre:CIERRE}))));
for(let f=a;f<b;f+=s){const u=await p.evaluate(f=>{draw(f);return c.toDataURL('image/jpeg',.96)},f);fs.writeFileSync(`${OUT}/${String(f).padStart(4,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64'))}
await br.close();
