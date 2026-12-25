// v8: sounds, modes, maps, crates, quests, skins
const MODES=['Виживання','Кристали 3×3','Футбол 3×3','Бос'];
save.mode=save.mode||0;save.q=save.q||{play:0,win:0,dmg:0,done:{}};save.skin=save.skin||[];save.own=save.own||{};
// sound
let AC;
function beep(f,t=.1,type='square',v=.08,to){if(save.mute)return;try{AC=AC||new AudioContext();
 const o=AC.createOscillator(),g=AC.createGain(),n=AC.currentTime;o.type=type;o.frequency.setValueAtTime(f,n);if(to)o.frequency.exponentialRampToValueAtTime(to,n+t);
 g.gain.setValueAtTime(v,n);g.gain.exponentialRampToValueAtTime(.001,n+t);o.connect(g).connect(AC.destination);o.start();o.stop(n+t)}catch(e){}}
const buzz=ms=>!save.mute&&navigator.vibrate&&navigator.vibrate(ms);
let note=0;setInterval(()=>{if(document.hidden)return;const m=[262,330,392,330,294,370,440,370];beep(m[note++%8]/(run?2:1),.22,'triangle',.035)},280);
const _fire=fire;fire=(u,a)=>{const n=u&&u.ammo;_fire(u,a);if(u===me&&u.ammo<n)beep(520,.09,'square',.07,160)};
const _ult=ult;ult=(u,a,r)=>{const c=u.sup;_ult(u,a,r);if(c>=1&&u.sup<1){beep(150,.5,'sawtooth',.12,900);if(u===me)buzz(60)}};
const _dmg=damage;damage=(u,d,by,n)=>{if(run&&!u.jump&&d>=50){if(by===me){save.q.dmg+=d|0;beep(900,.05,'square',.05)}if(u===me){beep(110,.12,'sawtooth',.1);buzz(35)}}_dmg(u,d,by,n)};

// match state
let M=0,things=[],crates=[],dead=[],score=[0,0],timer=0,fb,hold=10,mapAdd=[],mapWalls=walls.length;
const obj=(g,c,x,y,z)=>{const m=mesh(g,c,x,y,z);things.push(m);return m};
const floorMesh=scene.children.find(o=>o.material&&o.material.map===grass);
const MAPS=[{c:0xffffff,w:[]},{c:0xbfe4ff,w:[[-6,8,4,1],[6,-8,4,1]]},{c:0x9ddc7a,w:[[-13,6,1,4],[13,-6,1,4],[0,9,3,1]]}];
function buildMap(){mapAdd.forEach(o=>scene.remove(o));walls.length=mapWalls;
 const m=MAPS[random()*3|0],n=scene.children.length;floorMesh.material.color.set(m.c);m.w.forEach(w=>wall(...w));mapAdd=scene.children.slice(n)}
function team(u,t){u.team=t;u.key=null;label(u)}
const _start=start;start=()=>{
 things.forEach(o=>scene.remove(o));things=[];crates=[];dead=[];score=[0,0];timer=0;hold=10;fb=null;
 buildMap();M=save.mode;_start();save.q.play++;
 if(M===0){units.forEach((u,i)=>team(u,i))}
 else{units.forEach(u=>scene.remove(u.g));units=[];
  const mk=(x,z,t,i,bot)=>{const u=spawn(i,x,z,bot,bot?1:power(i));team(u,t);u.home=[x,z];return u};
  me=mk(0,16,0,save.sel,false);me.team=0;me.key=null;label(me);
  mk(-6,16,0,random()*8|0,true);mk(6,16,0,random()*8|0,true);
  if(M===3){const b=mk(0,-14,1,1,true);b.g.scale.setScalar(2.2);b.full=b.hp=30000;b.k=1.2;b.key=null;label(b)}
  else for(const x of[-6,0,6])mk(x,-16,1,random()*8|0,true)}
 if(M!==2)for(const[x,z]of[[-11,3],[11,-3],[-5,-11],[5,11],[-17,-6],[17,6]]){const m=obj(box(1.1,1.1,1.1),0xb7791f,x,.55,z);crates.push({m,hp:2000})}
 if(M===2){fb=obj(ball(.7),0xffffff,0,.7,6);fb.v=[0,0];for(const z of[-19.6,19.6])obj(box(10,.1,.8),z<0?0xff4444:0x3388ff,0,.06,z)}};
$('play').onclick=()=>start();$('ragain').onclick=()=>{$('res').style.display='none';start()};
onDeath=u=>{
 if(M===0){if(u===me)end(units.length+1);else if(units.length===1&&units[0]===me)end(1);return}
 for(let i=0;i<(u.gems||0);i++)gem(u.p.x+random()*2-1,u.p.z+random()*2-1);u.gems=0;
 if(M===3){if(u.team===1)end(1);else if(u===me)end(5);return}
 u.ice=99;dead.push({u,t:3})};
const _end=end;end=place=>{if(place===1)save.q.win++;_end(place);beep(place===1?523:200,.6,'triangle',.15,place===1?1046:90)};
function gem(x,z){const m=obj(new T.OctahedronGeometry(.45),0xc44dff,x,.6,z);m.gem=true}
function hud(t){$('hud').textContent=t}
function tick(dt){
 for(const d of[...dead])if((d.t-=dt)<=0){dead.splice(dead.indexOf(d),1);const u=d.u;u.hp=u.full;u.ice=0;u.jump=null;u.p.set(u.home[0],0,u.home[1]);scene.add(u.g);units.push(u)}
 for(let i=shots.length-1;i>=0;i--){const s=shots[i],p=s.m.position;
  const c=crates.find(c=>dist(c.m.position,p)<.9);
  if(fb&&dist(fb.position,p)<1){fb.v=[s.vx*.6,s.vz*.6];s.left=0}
  if(!c)continue;c.hp-=s.dmg;burst(p.x,1,p.z,0xb7791f,6,4);scene.remove(s.m);shots.splice(i,1);
  if(c.hp<=0){scene.remove(c.m);crates.splice(crates.indexOf(c),1);const q=obj(box(.5,.5,.5),0x39ff6a,c.m.position.x,.5,c.m.position.z);q.cube=true}}
 for(const o of[...things]){if(!o.gem&&!o.cube)continue;o.rotation.y+=dt*3;
  const u=units.find(u=>dist(u.p,o.position)<1);if(!u)continue;
  scene.remove(o);things.splice(things.indexOf(o),1);beep(700,.15,'sine',.1,1400);
  if(o.gem)u.gems=(u.gems||0)+1;else{u.k*=1.1;u.hp+=u.full*.1;u.full*=1.1}}
 let goal=null;
 if(M===1){timer+=dt;if(timer>3){timer=0;gem(random()*6-3,random()<.5?3:-3)}
  const n=[0,1].map(t=>units.filter(u=>u.team===t).reduce((a,u)=>a+(u.gems||0),0));
  const lead=n[0]>=10&&n[0]>n[1]?0:n[1]>=10&&n[1]>n[0]?1:-1;hold=lead<0?10:hold-dt;if(hold<=0)end(lead?5:1);
  hud(`💎 Ми ${n[0]} : ${n[1]} Вони${lead<0?'':' · '+ceil(hold)+'с'}`);
  goal=u=>things.filter(o=>o.gem).map(o=>o.position).sort((a,b)=>dist(u.p,a)-dist(u.p,b))[0]||{x:0,z:u.team?-4:4}}
 if(M===2&&fb){const p=fb.position;
  for(const u of units)if(dist(u.p,p)<1.3){const a=ang(u.p,p);fb.v=[sin(a)*9,cos(a)*9]}
  const x=p.x+fb.v[0]*dt,z=p.z+fb.v[1]*dt;
  if(blocked(x,p.z,.7)&&!(Math.abs(p.z)>18&&Math.abs(x)<5))fb.v[0]*=-.8;else p.x=x;
  if(blocked(p.x,z,.7)&&!(Math.abs(p.x)<5&&Math.abs(z)>18))fb.v[1]*=-.8;else p.z=z;
  fb.v=fb.v.map(v=>v*(1-dt*.8));
  if(Math.abs(p.z)>19){const t=p.z<0?0:1;score[t]++;burst(p.x,1,p.z,0xffee33,60,12);beep(400,.5,'square',.15,800);p.set(0,.7,6);fb.v=[0,0];if(score[t]>=2)end(t?5:1)}
  hud(`⚽ Ми ${score[0]} : ${score[1]} Вони`);
  goal=u=>({x:p.x,z:p.z+(u.team?-1:1)})}
 if(M===3){const b=units.find(u=>u.team===1);hud('Бос: '+(b?ceil(b.hp):0))}
 if(goal)for(const u of units)if(u.bot&&(M===2||!nearest(u,6))){const g=goal(u),a=ang(u.p,g);u.dx=sin(a);u.dz=cos(a);u.think=.2}}

// skins
const SKINS=[['Звичайний',0,null],['Золотий',200,0xffcc22],['Неоновий',400,0x39ffd0]];
const _model=model;model=i=>{const g=_model(i),col=SKINS[save.skin[i]||0][2];
 if(col)g.traverse(o=>{const m=o.material;if(m&&m!==INK&&(m.map||m.color.getHex()===HEROES[i].c)){m.map=null;m.color.set(col)}});return g};
// menu screens
$('side').insertAdjacentHTML('beforeend','<button id="bmode"></button><button id="bq">📜 Квести</button><button id="bs">👕 Скіни</button><button id="bm"></button>');
$('bmode').onclick=()=>{save.mode=(save.mode+1)%4;store();menu()};
$('bq').onclick=()=>{tab='Q';menu()};$('bs').onclick=()=>{tab='S';menu()};$('bm').onclick=()=>{save.mute=!save.mute;store();menu()};
const _menu=menu;menu=()=>{_menu();$('bmode').textContent='🗺 '+MODES[save.mode];$('bm').textContent=save.mute?'🔇 Звук':'🔊 Звук';
 if(tab==='Q')for(const[k,name,need,prize]of[['play','Зіграй 3 бої',3,80],['win','Виграй 2 бої',2,150],['dmg','Нанеси 10000 шкоди',10000,120]]){
  const done=save.q.done[k],d=el(`<b>${name}</b><br>${min(save.q[k],need)}/${need}<br>${prize}🪙 + 50 XP<br>`);
  btn(d,done?'✅':'Забрати',done||save.q[k]<need,()=>{save.q.done[k]=1;save.coins+=prize;save.xp+=50})}
 if(tab==='S'){const i=save.sel;SKINS.forEach(([name,cost],s)=>{const has=!s||save.own[i+'_'+s],on=(save.skin[i]||0)===s,d=el(`<b>${name}</b><br>${HEROES[i].n}<br>`);
  btn(d,on?'Обрано':has?'Одягнути':cost+'🪙',on||(!has&&save.coins<cost),()=>{if(!has){save.coins-=cost;save.own[i+'_'+s]=1}save.skin[i]=s;pics[i]=null})})}};
menu();
