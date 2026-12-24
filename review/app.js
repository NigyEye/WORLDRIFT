import * as T from "three";
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import world from './scene.json';
const canvas=document.querySelector('canvas'), screenShot=location.hash.includes("proof")
const renderer=new T.WebGLRenderer({canvas,antialias:true,preserveDrawingBuffer:screenShot});
renderer.outputColorSpace=T.SRGBColorSpace;
renderer.toneMapping=T.AgXToneMapping;
renderer.toneMappingExposure=.74;
renderer.shadowMap.enabled=true;
renderer.shadowMap.type=T.PCFShadowMap;
const scene=new T.Scene(),camera=new T.PerspectiveCamera(44,16/9,.05,60);
scene.background=new T.Color(0x080d14);scene.fog=new T.FogExp2(0x030a14,.039);
const pmrem=new T.PMREMGenerator(renderer), env=new RoomEnvironment();
scene.environment=pmrem.fromScene(env,.04).texture; scene.environmentIntensity=.085;
pmrem.dispose(); env.dispose();
const hand=new T.Group(); scene.add(hand);
const lodes=[], keys=new Map(), tint={Ore1:[.6,.81,1],Ore2:[1,.54,.129],Ore3:[.26,.9,.98]};
const vector=(...v)=>new T.Vector3(...v);
function read(s,T){const bytes=Uint8Array.from(atob(s),x=>x.charCodeAt(0));return new T(bytes.buffer)}
function material(name){
    let metal=/Ore|Pick|Fittings|Wet/.test(name),stone=/Body|Gneiss|Bed/.test(name);
    let params={vertexColors:true,metalness:name.startsWith("Ore")?.76:metal?.59:.04,roughness:name==='Wet'?.16:name.startsWith('Ore')?.29:metal?.34:.72};
    if(tint[name])params.color=new T.Color(...tint[name]);
    if(name==="Wick")params.emissive=new T.Color(2.4,1.21,.22);
    let m=new T.MeshStandardMaterial(params);
    m.customProgramCacheKey=()=>stone?'strata':metal?'forged':'wood';
    m.onBeforeCompile=shader=>{
        shader.vertexShader='varying vec3 localPos;\n'+shader.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nlocalPos=position;');
        shader.fragmentShader='varying vec3 localPos;\n'+shader.fragmentShader;
        shader.fragmentShader=shader.fragmentShader.replace('#include <common>',`#include <common>
float hash3(vec3 p){
 p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);
}
float noise3(vec3 x){
 vec3 p=floor(x);vec3 f=fract(x); f=f*f*(3.-2.*f);
 vec2 a=vec2(1.,0.);
 return mix(mix(mix(hash3(p),hash3(p+a.xyy),f.x),mix(hash3(p+a.yxy),hash3(p+a.xxy),f.x),f.y),
 mix(mix(hash3(p+a.yyx),hash3(p+a.xyx),f.x),mix(hash3(p+a.yxx),hash3(p+a.xxx),f.x),f.y),f.z);
}`);
        shader.fragmentShader=shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
vec3 q=localPos*${stone?'vec3(13.,21.,17.)':metal?'vec3(9.,98.,49.)':'vec3(57.,7.,35.)'};
float d=noise3(q)*.55+noise3(q*2.7)*.30+noise3(q*6.2)*.15;
diffuseColor.rgb*=mix(vec3(.57,.53,.49),vec3(1.22,1.27,1.32),smoothstep(.22,.75,d));`);
        shader.fragmentShader=shader.fragmentShader.replace('#include <normal_fragment_maps>',`#include <normal_fragment_maps>
vec3 dp1=dFdx(-vViewPosition), dp2=dFdy(-vViewPosition);
vec3 r1=cross(dp2,normal),r2=cross(normal,dp1);
float det=dot(dp1,r1);
vec3 slope=(dFdx(d)*r1+dFdy(d)*r2)*sign(det);
normal=normalize(max(abs(det),1e-10)*normal-slope*${stone?'.0065':'.0017'});`);
        if(metal)shader.fragmentShader=shader.fragmentShader.replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\ntotalEmissiveRadiance+=diffuseColor.rgb*0.135;');
    };return m;
}
for(const [name,[v,c,f]] of Object.entries(world.batches)){
 const geo=new T.BufferGeometry(),color=read(c,Uint8Array),linear=new Float32Array(color.length);
 for(let i=0;i<color.length;i++)linear[i]=color[i]<=10?color[i]/3294.6:Math.pow((color[i]/255+.055)/1.055,2.4);
 geo.setAttribute("position",new T.BufferAttribute(read(v,Float32Array),3));geo.setAttribute("color",new T.BufferAttribute(linear,3));
 geo.setIndex(new T.BufferAttribute(read(f,Uint32Array),1));geo.computeVertexNormals();
 const m=material(name), mesh=new T.Mesh(geo,m); mesh.name=name; keys.set(name,mesh);
 mesh.castShadow=!['Pick','Haft','Wick','Wet','Ember'].includes(name);mesh.receiveShadow=true;
 if(name.startsWith('Ore')||name.startsWith('Body'))lodes.push(mesh);
 (['Pick','Haft'].includes(name)?hand:scene).add(mesh);
}
scene.add(new T.HemisphereLight(0x71879f,0x3c2c26,.07));
for(const [pos,rgb,brightness,range] of world.lights){
 const l=new T.PointLight(new T.Color().setRGB(...rgb.map(i=>i/255),T.SRGBColorSpace),brightness*range*range*.205,range,2);
 l.position.set(...pos);l.castShadow=pos[1]>4;l.shadow.mapSize.set(1024,1024);l.shadow.bias=-.0002;l.shadow.normalBias=.018;
 l.shadow.camera.near=.1;l.shadow.radius=3;scene.add(l);
}
const ray=new T.Raycaster(), mouse=new T.Vector2(), rest=vector(1.22,2.44,1.58), reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
const home=rest.clone(), aim=rest.clone(), desired=rest.clone(), contact=rest.clone();
let pick=0,mode='Mine',at=-2,held=false, begin=performance.now();
function frame(){
 const w=innerWidth,h=innerHeight;renderer.setPixelRatio(screenShot?1:Math.min(devicePixelRatio,1.75));renderer.setSize(w,h,false);
 const [_,eye,focus,fov]=world.views.find(([id])=>id===mode);
 camera.position.set(...eye);camera.lookAt(...focus);camera.aspect=w/h;
 camera.fov=Math.atan(Math.tan(Math.PI*fov/360)*Math.max(1,(mode==='Mine'?1.5:1.32)/camera.aspect))*360/Math.PI;
 camera.updateProjectionMatrix();camera.updateMatrixWorld();hand.visible=mode==='Mine';
}
function cursor(e){
 mouse.set(e.clientX/innerWidth*2-1,1-e.clientY/innerHeight*2);
 ray.setFromCamera(mouse,camera);const hit=ray.intersectObjects(lodes,false)[0];
 if(hit){desired.copy(hit.point).add(vector(.09,.26,.61));contact.copy(hit.point);pick=+hit.object.name.slice(-1)}
 else{desired.copy(home);pick=0}
 canvas.style.cursor=pick?'crosshair':'default'
}
function swing(e){cursor(e);let now=performance.now()/1000;if(pick&&now-at>.79){at=now;held=contact.clone()}}
canvas.addEventListener('pointermove',cursor); canvas.addEventListener('pointerdown',swing);
canvas.addEventListener('pointerleave',()=>{desired.copy(home);pick=0});
window.onresize=frame;
for(let b of document.querySelectorAll('button'))b.onclick=()=>{mode=b.dataset.view;frame();for(let x of document.querySelectorAll('button'))x.ariaPressed=x===b;};
function tick(now){
 let sec=now*.001;let k=T.MathUtils.clamp((sec-at)/.78,0,1);
 aim.lerp(desired,reduced?1:.155);
 const t=k<.43?Math.pow(k/.43,3):Math.pow(1-T.MathUtils.smoothstep(k,.43,1),2);
 const lift=!screenShot&&held&&!reduced?.46*Math.sin(Math.PI*Math.min(1,k/.43)):0;
 hand.position.copy(aim);if(held)hand.position.lerp(held,t);
 hand.position.y+=lift;hand.position.z+=lift;
 hand.rotation.set(0,-.045-.64*t,.24+t*.55-lift*.91);
 renderer.render(scene,camera);renderer.shadowMap.autoUpdate=false;
}
if(screenShot){document.body.classList.add('proof');mode=location.hash.includes('Vein')?'Vein':'Mine'}
frame();tick(0);if(!screenShot)renderer.setAnimationLoop(tick);
window.ready={views:world.views.length,triangles:renderer.info.render.triangles,draws:renderer.info.render.calls,batches:keys.size,api:renderer.getContext().getParameter(renderer.getContext().VERSION)};
