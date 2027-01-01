// Plays the REAL web build in a browser with no server: a small pretend one lets it into the Vale, a portal by your feet leads to another world,
// and it says how much graphics memory the page holds in each. (A phone closes a page that holds too much. A test page's own settings aren't the game's.)
//
//     npm i ws                          (anywhere NODE_PATH sees, with playwright)
//     python3 gates-of-elyra/tools/packs/build_packs.py --out <web dir>
//     node play_build.js <web dir> <server/priv/world_seeds, in full> <port> <world's slug> <seconds there> [dots to a point: 3] [pictures' path so far]
//
// HOME_NEAR=1 also walks back out again, to see the memory given back. Drawn in software it's slow: a few pictures a second.
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path'),WS=require('ws');
const [,,DIR,SEEDS,PORT,TO,SEC,DPR='3',OUT='']=process.argv;const VALE='11111111-1111-1111-1111-111111111111';
const IDS={};const seeds=fs.readFileSync(SEEDS+'/../../lib/server/seeds.ex','utf8');for(const m of seeds.matchAll(/world_id: "([^"]+)", slug: "([^"]+)", name: "([^"]+)", file: "([^"]+)"/g))IDS[m[1]]={slug:m[2],name:m[3],file:m[4]};
const target=Object.keys(IDS).find(k=>IDS[k].slug===TO);const man=JSON.parse(fs.readFileSync(DIR+'/packs/manifest.json'));
const spec=id=>{const s=JSON.parse(fs.readFileSync(SEEDS+'/'+IDS[id].file));const core=s.core||s;if(process.env.HOME_NEAR&&id===target)core.portals=[{...core.portals[0],position:[core.player_spawn[0]+130,core.player_spawn[1]]}];if(id===VALE&&target)core.portals=[{id:'t',type:'portal',position:[core.player_spawn[0]+65,core.player_spawn[1]+65],color:[1,1,1],label:'x',target_world:target}];return{core,display:s.display||{}}};
const log=(...a)=>console.log(...a);let joined=[];
const srv=http.createServer((q,r)=>{let u=decodeURIComponent(q.url.split('?')[0]);if(u==='/session'){r.writeHead(200,{'Content-Type':'application/json'});return r.end('{"ticket":"t","expires_in":60}')}
let m=u.match(/^\/worlds\/([^/]+)\/packs/);if(m){const w=IDS[m[1]];const packs=(man.worlds[w.slug]||[]).map(i=>({id:i,...man.packs[i]}));r.writeHead(200,{'Content-Type':'application/json'});return r.end(JSON.stringify({world_id:m[1],name:w.name,packs}))}
if(u==='/')u='/index.html';const f=path.join(DIR,u);if(!fs.existsSync(f)){r.writeHead(404);return r.end()}const b=fs.readFileSync(f);r.writeHead(200,{'Content-Length':b.length,'Content-Type':f.endsWith('.js')?'text/javascript':f.endsWith('html')?'text/html':f.endsWith('.wasm')?'application/wasm':'application/octet-stream'});r.end(b)});
new WS.Server({server:srv}).on('connection',ws=>ws.on('message',d=>{const [jr,ref,topic,ev,p]=JSON.parse(d);ws.send(JSON.stringify([jr,ref,topic,'phx_reply',{status:'ok',response:{}}]));if(ev!=='phx_join')return;const id=topic.slice(6),w=IDS[id];joined.push(w.slug);const push=(e,x)=>ws.send(JSON.stringify([jr,null,topic,e,x]));
push('discoveries',{ids:[]});push('clock',{ms:Date.now()});const s=spec(id);push('world_spec',{world_id:id,slug:w.slug,name:w.name,version:1,etag:'e'+w.slug,spec:s});push('welcome',{id:'me',peers:[]});
push('load',{companion:{met:true,bond:.6,traits:{},identity:{}},look:JSON.parse(fs.readFileSync(__dirname+'/../antart/demo/you.json'))});push('economy',{balance:20});push('inventory',{items:[]});push('hotbar',{slots:[null,null,null,null,null]});push('harvest',{down:[],chop_ms:3000})}));
srv.listen(+PORT);
const hook=()=>{const P=WebGL2RenderingContext.prototype;const H=window.__m={buf:new Map(),tex:new Map(),rb:new Map(),peak:0};let bound={},unit=0,tb={},rb=null;
const w=(n,f)=>{const o=P[n];if(!o)return;P[n]=function(...a){const r=o.apply(this,a);try{f.call(this,a,r)}catch(e){}return r}};
const bpp=f=>({0x8C43:4,0x8058:4,0x8051:3,0x881A:8,0x8814:16,0x8C3A:4,0x8059:4,0x81A6:4,0x88F0:4,0x8CAC:4,0x81A5:2,0x8229:1,0x822B:2,0x822D:2,0x822E:4,0x8230:8,0x1908:4,0x1907:3,0x1909:1,0x1902:4,0x84F9:4,0x8D62:2,0x8235:4,0x8236:4,0x823B:8,0x823C:8}[f]||4);
w('bindBuffer',a=>{bound[a[0]]=a[1]});w('bindBufferBase',a=>{bound[a[0]]=a[2]});w('bindBufferRange',a=>{bound[a[0]]=a[2]});
w('bufferData',a=>{const n=typeof a[1]==='number'?a[1]:(a[4]||a[1]?.byteLength||0);H.buf.set(bound[a[0]],n)});w('deleteBuffer',a=>H.buf.delete(a[0]));
w('activeTexture',a=>unit=a[0]);w('bindTexture',a=>{tb[unit+'_'+a[0]]=a[1]});const T=t=>tb[unit+'_'+((t>=0x8515&&t<=0x851A)?0x8513:t)];
const put=(t,k,n,l)=>{const x=T(t);if(!x)return;let m=H.tex.get(x);if(!m)H.tex.set(x,m={});m[k]=n;m.l=(l||m.l)};
w('texImage2D',a=>{if(a.length>=9)put(a[0],a[0]+'_'+a[1],a[3]*a[4]*bpp(a[2]),a[1]==0?a[3]+'x'+a[4]+' '+a[2].toString(16):0)});w('compressedTexImage2D',a=>put(a[0],a[0]+'_'+a[1],a[6]?.byteLength||a[6]||0,a[1]==0?a[3]+'x'+a[4]+' c'+a[2].toString(16):0));
w('texImage3D',a=>put(a[0],a[0]+'_'+a[1],a[3]*a[4]*a[5]*bpp(a[2]),a[1]==0?a[3]+'x'+a[4]+'x'+a[5]+' '+a[2].toString(16):0));w('texStorage2D',a=>put(a[0],'s',a[3]*a[4]*bpp(a[2])*(a[1]>1?1.33:1),a[3]+'x'+a[4]+' s'+a[2].toString(16)));w('deleteTexture',a=>H.tex.delete(a[0]));
w('bindRenderbuffer',a=>rb=a[1]);w('renderbufferStorage',a=>H.rb.set(rb,[a[2]*a[3]*bpp(a[1]),a[2]+'x'+a[3]]));w('renderbufferStorageMultisample',a=>H.rb.set(rb,[a[3]*a[4]*bpp(a[2])*Math.max(a[1],1),a[3]+'x'+a[4]+' ms'+a[1]]));w('deleteRenderbuffer',a=>H.rb.delete(a[0]));
window.__sum=()=>{let b=0,t=0,r=0;for(const v of H.buf.values())b+=v;const L=[];for(const m of H.tex.values()){let n=0;for(const k in m)if(k!='l')n+=m[k];t+=n;L.push([n,m.l])}for(const v of H.rb.values()){r+=v[0];L.push([v[0],'rb '+v[1]])}const G={};for(const v of H.buf.values())if(v>500000)G[v]=(G[v]||0)+1;L.sort((x,y)=>y[0]-x[0]);H.peak=Math.max(H.peak,b+t+r);return{MB:Math.round((b+t+r)/1e6),peak:Math.round(H.peak/1e6),buf:Math.round(b/1e6),tex:Math.round(t/1e6),rb:Math.round(r/1e6),heap:Math.round((window.__heap?.buffer.byteLength||0)/1e6),bigbuf:G,top:L.slice(0,16).map(x=>x[1]+'='+(x[0]/1e6).toFixed(1))}};setInterval(window.__sum,250);
const I=WebAssembly.instantiate;const cap=r=>{const e=(r.instance||r).exports;for(const k in e)if(e[k] instanceof WebAssembly.Memory)window.__heap=e[k];return r};WebAssembly.instantiate=(...a)=>I(...a).then(cap);const IS=WebAssembly.instantiateStreaming;WebAssembly.instantiateStreaming=(...a)=>IS(...a).then(cap)};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const p=await b.newPage({viewport:{width:844,height:390},deviceScaleFactor:+DPR});await p.addInitScript(hook);
const seen=new Set();p.on('console',m=>{const t=m.text().slice(0,220);if(['error','warning'].includes(m.type())&&!seen.has(t)){seen.add(t);log('  !',t)}});p.on('pageerror',e=>log('PAGEERROR',e.message.slice(0,400)));p.on('crash',()=>log('PAGE CRASHED'));
await p.goto('http://localhost:'+PORT+'/');const t0=Date.now();const until=async(w,s)=>{while(!joined.includes(w)&&Date.now()-t0<s*1000)await p.waitForTimeout(500);return joined.includes(w)};
const sum=async k=>{const s=await p.evaluate(()=>window.__sum());log(k,Math.round((Date.now()-t0)/1000)+'s',JSON.stringify({...s,top:s.top.slice(0,12)}));if(OUT)await p.screenshot({path:OUT+k+'.png'})};
await until('vale',60);await p.waitForTimeout(12000);await sum('vale');
if(target&&TO!=='vale'){await p.mouse.click(422,60);for(const k of ['ArrowRight','ArrowDown'])await p.keyboard.down(k);const ok=await until(TO,140);for(const k of ['ArrowRight','ArrowDown'])await p.keyboard.up(k);log('joined',joined.join(','));if(ok){await p.waitForTimeout(+SEC*1000);await sum(TO);if(process.env.HOME_NEAR){const cv=()=>p.evaluate(()=>document.getElementById('canvas').width+' dpr '+devicePixelRatio);log('there',await cv());const n=joined.length;await p.keyboard.down('ArrowRight');for(let i=0;i<50&&joined.length===n;i++)await p.waitForTimeout(500);await p.keyboard.up('ArrowRight');await p.waitForTimeout(4000);log('back',joined.join(','),await cv());await sum('home')}}}
await b.close();srv.close();process.exit()})();
