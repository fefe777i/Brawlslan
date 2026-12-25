// v9: clean layout, hero cards + details, melee Brila, arc aim
document.head.insertAdjacentHTML('beforeend',`<style>
#menu.home #side,#menu.home #side2{display:flex;flex-direction:column;justify-content:center;gap:10px}
#side2{display:none}#menu #side button,#menu #side2 button{width:112px;height:50px;font-size:13px;color:#fff;border:3px solid #000;position:relative;background-color:#27376f}
#menu #gift{background:linear-gradient(#6dff8a,#15994a)}
#logo{top:14px}#menu:not(.home) #bmode{display:none}
#menu #bmode{height:58px;min-width:200px;margin-left:auto;background:#27376f;color:#fff;border:3px solid #000}
#menu.detail{background:none}#menu.detail #body{display:flex;justify-content:space-between;align-items:center;overflow:visible}
.panel{width:210px;background:#0b1030dd;border:3px solid #000;border-radius:14px;padding:10px;font-size:13px}
.panel h2{margin:0 0 2px;font-size:24px}.panel button{width:100%;margin-top:8px}
.stat{background:#27376f;border-radius:8px;padding:6px 8px;margin-top:5px}.stat i{color:#6dff8a;font-style:normal}
.hcard{padding:4px;font-size:16px;font-weight:bold;height:max-content}
</style>`);
$('mid').insertAdjacentHTML('beforeend','<div id="side2"></div>');
['gift','bs','bm'].forEach(id=>$('side2').append($(id)));
$('side').append($('bq'));$('play').before($('bmode'));
const INFO=[['Стрілець','Швидкі черги на середній відстані.'],['Танк','Б’є кулаками зблизька та стрибає на ворогів.'],['Снайпер','Один дуже сильний постріл здалеку.'],['Підтримка','Створює зону, що лікує.'],['Убивця','Швидка, вміє ставати невидимою.'],['Контроль','Залишає вогняні калюжі.'],['Контроль','Заморожує всіх поруч.'],['Артилерія','Викликає бомби з неба.']];
let view=0;
const __menu=menu;menu=()=>{__menu();
 if(tab==='H'){$('body').innerHTML='';HEROES.forEach((h,i)=>{const open=save.cups>=h.need,d=el(`<img src="${portrait(i)}" style="background:#${h.c.toString(16).padStart(6,'0')}66">${open?'':'🔒 '}${h.n}`);
  d.classList.add('hcard');if(save.sel===i)d.classList.add('on');d.onclick=()=>{view=i;tab='D';menu()}})}
 if(tab==='D'){$('menu').className='detail';const i=view,h=HEROES[i],open=save.cups>=h.need,k=power(i),L=lvl(i),cost=L*50;
  if(shown)home.remove(shown);shown=model(i);home.add(shown);
  $('body').innerHTML=`<div class="panel" id="pl"><h2>${h.n}</h2><b>${INFO[i][0]}</b><p>${INFO[i][1]}</p></div>
  <div class="panel" id="pr"><b>Сила ${L}/10</b><div class="stat">❤ Здоров’я ${h.hp*k|0} ${L<10?`<i>+${h.hp*.08|0}</i>`:''}</div>
  <div class="stat">⚔ Атака ${h.dmg*k|0}${h.num>1?'×'+h.num:''} ${L<10?`<i>+${h.dmg*.08|0}</i>`:''}</div><div class="stat">💥 ${h.ult}</div></div>`;
  btn($('pl'),!open?`🔒 Треба ${h.need}🏆`:save.sel===i?'Обрано':'ВИБРАТИ',!open||save.sel===i,()=>{save.sel=i;tab='M'});
  btn($('pl'),'👕 Скіни',!open,()=>{save.sel=i;tab='S'});
  btn($('pr'),L<10?`Покращити ${cost}🪙`:'Максимум',!open||L>=10||save.coins<cost,()=>{save.coins-=cost;save.lv[i]=L+1});
  $('info').textContent=''}};
$('back').onclick=()=>{tab=tab==='D'?'H':'M';menu()};

// Brila punches instead of shooting
Object.assign(HEROES[1],{range:3.2,num:1,spread:1.3,dmg:1300,speed:6.6,ult:'Стрибок з ударом'});
const __model=model;model=i=>{const g=__model(i);if(i===1)g.userData.hands=g.children.filter(o=>o.geometry&&o.geometry.parameters&&o.geometry.parameters.radius===.34);return g};
const __fire=fire;fire=(u,a)=>{
 if(!u||u.h!==HEROES[1])return __fire(u,a);
 if(u.ammo<1||u.cd>0||u.ice>0||u.jump)return;
 u.ammo--;u.cd=.4;u.seen=1;u.ghost=0;u.g.rotation.y=a;u.punch=.25;u.left=!u.left;
 const hit=new Set();
 for(const off of[-.6,0,.6]){shot(u,a+off,u.h.dmg*u.k,u.h.range,{hit});shots[shots.length-1].m.visible=false}
 burst(u.p.x+sin(a)*1.8,1,u.p.z+cos(a)*1.8,0xffffff,14,6);
 if(u===me){beep(120,.15,'sawtooth',.1,60);buzz(25)}};
let before=0;(function anim(now){const dt=min((now-before)/1000||0,.05);before=now;
 for(const u of units)if(u.punch>0){u.punch-=dt;const h=u.g.userData.hands;if(!h)continue;const q=Math.sin((1-max(0,u.punch)/.25)*Math.PI),n=u.left?0:1;
  h[n].position.z=.15+q*1.5;h[n].scale.setScalar(1+q*.6)}
 requestAnimationFrame(anim)})(0);

// jump aim: arc from above down to the landing circle
const __aim=showAim;showAim=(a,ult,mag)=>{
 if(a===null||!ult||me.h.type!=='slam')return __aim(a,ult,mag);
 __aim(null);const d=me.h.range<4?max(2,9*mag):me.h.range*mag;
 aim=new T.Group();scene.add(aim);aim.position.set(me.p.x,.12,me.p.z);aim.rotation.y=a;
 const g=new T.CircleGeometry(3.5,40);g.rotateX(-Math.PI/2);const c=flat(g,0xffd000,.4);c.position.z=d;aim.add(c);
 for(let i=1;i<16;i++){const q=i/16,m=flat(ball(.16),0xffee55,1);m.position.set(0,sin(q*Math.PI)*6,d*q);aim.add(m)}};
// the leap has its own range, now that the punch range is short
const __ult=ult;ult=(u,a,reach)=>{if(u.h!==HEROES[1])return __ult(u,a,reach);
 const r=u.h.range;u.h.range=9;__ult(u,a,reach===undefined?undefined:max(2,reach/r*9));u.h.range=r};
menu();
