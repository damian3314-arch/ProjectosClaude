// OUT=carpeta node render.mjs piezas            → las 10 historias en PNG
// OUT=carpeta node render.mjs desde hasta [paso] → cuadros del video (30 por segundo)
import fs from 'fs';import path from 'path';import{fileURLToPath}from'url';import{createRequire}from'module';
const D=path.dirname(fileURLToPath(import.meta.url)),{chromium}=createRequire(D+'/../../tumbao-reservas/')('playwright-core'),OUT=process.env.OUT;fs.mkdirSync(OUT,{recursive:true});
const b=await chromium.launch({executablePath:'/opt/pw-browsers/chromium',args:['--no-sandbox','--allow-file-access-from-files']}),p=await b.newPage({viewport:{width:1080,height:1920}});
p.on('pageerror',e=>console.log('ERR',e.message));await p.goto('file://'+D+'/escena.html');console.log('dura',await p.evaluate(()=>listo));
const saca=async(js,f,tipo)=>fs.writeFileSync(f,Buffer.from((await p.evaluate(`${js};c.toDataURL('image/${tipo}',.95)`)).split(',')[1],'base64'));
if(process.argv[2]==='piezas'){const n=['cada-luz','estadio','piscinas','27-dias','llegaron-solas','en-combo','siempre-vino','amigos','gracias','para-brillar'];for(let i=0;i<10;i++)await saca(`pieza(${i})`,`${OUT}/historia-${String(i+1).padStart(2,'0')}-${n[i]}.png`,'png')}
else{const[a,z,s=1]=process.argv.slice(2).map(Number);for(let f=a;f<z;f+=s)await saca(`seek(${f/30})`,`${OUT}/${String(f).padStart(5,'0')}.jpg`,'jpeg')}
await b.close();
