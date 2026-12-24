const fs=require('node:fs'),path=require('node:path');
process.chdir(__dirname);
const src=require("esbuild").buildSync({entryPoints:["app.js"],write:false,bundle:true,minify:true,legalComments:'inline'}).outputFiles[0].text;
const html=`<!DOCTYPE html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>WORLDRIFT · Шахта</title>
<style>*{box-sizing:border-box}body{margin:0;color:#eadac0;background:#080b0f;font:14px system-ui}canvas{display:block;width:100vw;height:100dvh;touch-action:none}nav,aside{display:flex;position:fixed;left:5vw;right:5vw;justify-content:space-between;align-items:center;text-shadow:0 2px 6px black}nav{top:5vh}b{letter-spacing:.24em;font:600 clamp(14px,2.1vw,30px) Georgia;letter-spacing:.21em}aside{bottom:4vh;color:#d4c8b3;font-size:13px;pointer-events:none}button{border:1px solid #c7985644;background:#0d0e10cd;color:#cab798;border-radius:20px;padding:10px 18px;font:inherit;cursor:pointer}button[aria-pressed=true]{color:#fff3dc;border-color:#e5b678;box-shadow:inset 0 0 12px #d2974836}button:hover{color:white}body.proof nav,body.proof aside{display:none}@media(max-width:620px){nav{flex-direction:column;gap:12px}aside{flex-direction:column;gap:6px}}</style>
<canvas aria-label="Шахта. Нажмите на жилу, чтобы ударить киркой."></canvas><nav><b>WORLDRIFT</b><div><button data-view="Mine" aria-pressed="true">Шахта</button> <button data-view="Vein" aria-pressed="false">Руда вблизи</button></div></nav><aside><span>Нажмите на жилу, чтобы ударить киркой</span><span>Проверка модели · Three.js</span></aside>
<script>${src.replaceAll("</script","<\\/script")}</script></html>`;
fs.writeFileSync('Underforge.html',html);
(async()=>{
 const browser=await require('playwright-core').chromium.launch({executablePath:'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true,args:['--enable-unsafe-swiftshader','--use-angle=swiftshader','--disable-background-networking']});
 try{
 const p=await browser.newPage({viewport:{width:1024,height:576}}),log=[];
 p.on('pageerror',e=>log.push(e.message));p.on('console',e=>{if(e.type()==='error')log.push(e.text())});
 const base=require('node:url').pathToFileURL(path.resolve('Underforge.html')).href
 for(const view of ['Mine','Vein']){
  await p.goto(base+'#proof-'+view);await p.reload();
  if(log.length)throw Error(log.join('').slice(0,600));
  await p.waitForFunction(()=>window.ready,{},{timeout:20000});
  console.log(view,await p.evaluate(()=>window.ready));
  await p.screenshot({path:'Three-'+view+'.png'});
 }
 await p.goto(base);await p.reload();await p.mouse.move(504,271);await p.mouse.click(504,271);
 await p.locator('[data-view=Vein]').click();await p.locator('[data-view=Mine]').click();
 if(log.length)throw Error(log.join('').slice(0,600));
 console.log("WebGL both views + click PASS");
 }finally{await browser.close()}
})().catch(err=>{console.error(err.message.slice(0,700));process.exitCode=1});
