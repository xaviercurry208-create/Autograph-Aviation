(() => {
'use strict';
const $=id=>document.getElementById(id), app=$('app'), note=$('note'), pk=window.phone;
const paths={
 flight:'M22 3c-1-1-2-1-4 1l-5 5-9-2-2 2 8 4-4 5-3-.3L2 20l3 1 1 2 2-1-.2-3 5-4 4 7 2-2-2-9 5-5q1-2 0-3Z',
 buy:'M3 7h18v13H3z M8 7V5q0-2 2-2h4q2 0 2 2v2 M3 12q9 5 18 0 M12 12v4',
 hangar:'M2 21V9l10-6 10 6v12H2ZM6 21V11h12v10M6 15h12M6 18h12',
 log:'M5 3h15v18H5zM3 7h4m-4 5h4m-4 5h4m4-9h6m-6 4h6m-6 4h4',
 map:'M12 22s8-8 8-13a8 8 0 1 0-16 0c0 5 8 13 8 13ZM9 9a3 3 0 1 0 6 0 3 3 0 1 0-6 0',
 tick:'M4 12l5 5L20 6',arrow:'M9 5l7 7-7 7',left:'M15 5l-7 7 7 7',
 update:'M3 16v5h5L21 8l-5-5ZM13 6l5 5',undo:'M9 5 3 11l6 6M3 11h12a6 6 0 0 1 6 6v3',
 clock:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0ZM12 6v6l4 2',
 close:'M5 5l14 14M5 19 19 5'
};
const icon=(k,w=21)=>`<svg viewBox="0 0 24 24" width="${w}" height="${w}" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linejoin="round" stroke-linecap="round"><path d="${paths[k]}"/></svg>`;
const brand='<div class="brand"><svg width="34" height="32" viewBox="0 0 170 150"><path fill="currentColor" fill-rule="evenodd" d="M2 146 85 4 169 146H140L85 48 28 146ZM57 111 176 72 101 112 68 147 73 121 22 115Z"/></svg><div class="word">AUTOGRAPH<small>AVIATION</small></div></div>';
const tabs=['Rent','Buy','Hangar','Log'], ids=['shamal','nimbus'], names={shamal:'Shamal',nimbus:'Nimbus'};
const kinds=['flight','buy','hangar','log'];
const types={reserved:'Reserved',rented:'Rental paid',bought:'Purchased',pickup:'Collected',closed:'Closed',returned:'Returned',stored:'Stored',released:'Released',cancelled:'Cancelled',expired:'Time ended',updated:'Updated'};
const durations=[15,30,60,120,0], length=m=>m?m+' min':'Open', pay=m=>m===1?'BuckMe':'Cash';
const dollars=v=>v<0?'Unavailable':'$'+Number(v).toLocaleString('en-US');
const time=s=>s<0?'Open':Math.floor(s/60)+':'+String(s%60).padStart(2,'0');
const esc=x=>String(x).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const amount=(idx,mode)=>dollars(state[mode+idx]);
let state, view='home',tab=0, cursor=0,rows=[], form,token,items=[],record, wait=false,notifyTimer,active=true,lastRequest=0,epoch=0;
const header=(hero=false)=>`<header class="${hero?'hero':''}">${brand}${state?`<div class="pilot"><i></i>${esc(state.actor)}</div>`:''}</header>`;
const hint=msg=>`<div class="pager">${msg}</div>`;
const nav=()=>`<nav>${tabs.map((x,i)=>`<div data-tab="${i}" class="${i===tab?'on':''}">${icon(kinds[i],22)}<span>${x}</span></div>`).join('')}</nav>`;
const back=()=>'<div class="exit"><span class="code">B</span> or Backspace to go back</div>';
const title=(a,b='')=>`<div class="head"><h1>${a}</h1><span>${b}</span></div>`;
const line=(a,b,cls='')=>`<div class="line ${cls}"><span>${a}</span><b>${b}</b></div>`;
const cut='<div class="cut"></div>';
function button(cls,body,run,adjust){
  const i=rows.length;rows.push({run,adjust});
  return `<div role="button" data-i="${i}" class="${cls}${cursor===i?' chosen':''}">${body}</div>`;
}
const cta=(label,run)=>button('cta',label,run);
const small=(label,path,run)=>button('row slim',icon(path,19)+label,run);
const item=(sym,label,detail,price,run,cls='')=>button('row '+cls,`<div class="symbol">${sym}</div><div class="copy"><b>${label}</b>${detail?`<small>${detail}</small>`:''}</div>${price?`<span class="amt">${price}</span>`:''}<span class="edge">${icon('arrow',14)}</span>`,run);
function field(label,desc,value,change){
 return button('row field',`<div class="copy"><b>${label}</b><small>${desc}</small></div><span class="stepper">${icon('left',14)}${value}${icon('arrow',14)}</span>`,()=>change(1),change);
}
function toast(str,bad=false){
 clearTimeout(notifyTimer);note.textContent=str;note.className=bad?'show bad':'show';
 notifyTimer=setTimeout(()=>note.className='',3000);
}
function go(next,at=0){view=next;cursor=at;note.className='';draw()}
function main(i=tab){tab=i;go('home')}
const rpc=(name,...fields)=>pk.call('av.'+name,...fields);
async function run(cb){
 if(wait)return;
 wait=true;epoch++;
 try{await cb()}
 catch(e){if(view==='confirm')go('form');toast(e?.message||'Check flight status',true)}
 finally{wait=false}
}
async function refresh(){
 const s=await rpc('state');
 if(state&&state.actor!==s.actor){items=[];tab=cursor=0;view='home';form=null}
 state=s;
 if(tab===3)items=parse(await rpc('history',state.actor));
}
async function sync(){
 if(wait||!active||!pk||view!=='home')return;
 const seq=++lastRequest,ver=epoch;
 try{
  const s=await rpc('state');
  if(seq!==lastRequest||epoch!==ver||view!=='home'||!active)return;
  if(!state||state.actor!==s.actor||s.status!==state.status){cursor=0;items=[];if(state&&state.actor!==s.actor)tab=0}
  state=s;
  if(tab===3){const raw=await rpc('history',s.actor);if(epoch!==ver||seq!==lastRequest||view!=='home'||tab!==3)return;items=parse(raw)}
  draw();
 }catch(e){if(!state)drawError();else if(epoch===ver)toast('Waiting for Autograph',true)}
}
function switchTab(i){if(wait)return;epoch++;tab=(i+4)%4;go('home');sync()}
function route(dest){return run(async()=>toast(await rpc('route',state.actor,dest)))}
const terminal=()=>small('Route to terminal','map',()=>route('terminal'));
const offsite=()=>!state.near?'Visit the terminal to check in':!state.ready?'Go on foot and put weapons away':'On site';
function begin(op,idx=1,model=state.jet){
 if(state.desk)return toast('Finish at the desk first',true);
 if(!['update','manage'].includes(op)){
   if(state.status!=='idle'){main(0);return toast('Finish your current flight first',true)}
   if(!state.ready)return toast(offsite(),true);
 }
 const existing=op==='update'||op==='manage';
 form={op,idx,model,minutes:existing?state.minutes:30,guests:existing?state.guests:0,method:existing?state.method:1,prev:cursor,status:state.status};
 go('form');
}
function fleet(){
 const rent=tab===0,hangar=tab===2;
 const heading=rent?'Rent a jet':hangar?'My hangar':'Buy a jet';
 let html=title(heading,rent?(state.near?'A1  /  A2':'Off site'):hangar?ids.filter((_,i)=>state['title'+(i+1)]==='owned').length+' owned':'Storage included');
 for(const i of [1,2]){
   const title=state['title'+i],id=rent?state['jet'+i]:ids[i-1],n=ids.indexOf(id)+1;
   if(rent){
     const block=state['block'+i];
     if(!state.near)html+=item(icon('flight'),names[ids[i-1]],'Check in at terminal',amount(i,'hire'),()=>route('terminal'));
     else html+=item('A'+i,names[id]||('Stand A'+i),block||'Pay on boarding',id&&!block?amount(n,'hire'):'',()=>block?toast(block,true):begin('rent',i,id));
   }else{
     if(hangar&&title!=='owned')continue;
     const owns=title==='owned';
     html+=item(icon(hangar?'hangar':'flight'),names[id],title==='check'?'Check receipt':owns?(hangar?'Free pickup':'In your hangar'):'One-time purchase',owns||title==='check'?'':amount(i,'price'),()=>title==='check'?toast('Check receipt at the desk',true):owns&&!hangar?switchTab(2):begin(hangar?'collect':'buy',i,id));
   }
 }
 if(hangar&&!rows.length)html+='<p class="empty">Your hangar is empty.<br>Purchase a jet for free pickups.</p>'+cta('Browse jets',()=>switchTab(1));
 html+=terminal();
 return html;
}
function ticket(){
 const s=state;
 if(s.status==='busy')return title('In use')+'<p class="empty">Another pilot has a flight in progress.</p>'+terminal();
 const hold=s.status==='boarding',lease=s.status==='rented',working=s.status==='dispatch'||s.status==='storing';
 const label={boarding:'Board within',rented:s.due?'Return due':'Rental remaining',owned:'Ready to fly',dispatch:'Preparing jet',storing:'Storing aircraft'}[s.status];
 const details=hold?'Pilot seat starts the rental':lease?(s.due?'Park and exit to end your rental':'One flat fare · '+pay(s.method)):working?'Stay at the terminal':'Hangar storage included';
 const action=hold?'Cancel reservation':lease?'Return rental':'Store aircraft';
 let html=title('My flight',s.stand?'Stand '+s.stand:'')+`<div class="ticket compact"><div class="eyebrow">${label}</div><div class="cost"><h1>${names[s.jet]}</h1><b>${hold||lease?time(s.seconds):icon('flight',25)}</b></div><p>${details}</p>${cut}${hold||lease?line(length(s.minutes)+' · '+s.guests+(s.guests===1?' guest':' guests'),dollars(s.cost)):line('Aircraft','Private')}</div>`;
 if(!working){
   if(hold||lease)html+=item(icon('update'),'Edit booking','',null,()=>begin('update'),'half');
   html+=item(icon('map'),'Locate aircraft','',null,()=>route('jet'),'half')+item(icon('undo'),action,'',null,()=>begin('manage'),'half');
 }
 return html+terminal();
}
function description(f){
 return {buy:'Buy aircraft',collect:'Hangar pickup',update:'Edit booking',rent:'Reserve jet',manage:f.status==='boarding'?'Cancel reservation':f.status==='owned'?'Store aircraft':'Return rental'}[f.op];
}
function price(f){return f.op==='rent'?state['hire'+(ids.indexOf(f.model)+1)]:f.op==='buy'?state['price'+f.idx]:0}
function condition(f){
 switch(f.op){
 case 'buy':return 'Stay at the terminal. Payment is taken after the jet arrives and passes inspection.';
 case 'rent':return 'Board within 3 minutes. Your rental begins when you take the pilot seat.';
 case 'update':return 'Total time runs from boarding. Changing the length or guest list is free.';
 case 'collect':return 'Stay here until dispatch confirms a clear pickup stand. Your title includes storage.';
 default:return f.status==='boarding'?'Cancel before boarding at no charge.':'Park at Autograph, then exit and leave the aircraft empty.';
 }
}
function stepValue(k,list,dir){
 form[k]=list[(list.indexOf(form[k])+dir+list.length)%list.length];draw()
}
function edit(){
 const f=form, rental=['rent','update'].includes(f.op), cost=price(f);
 let html=`<div class="banner"><div class="eyebrow">${description(f)}${f.op==='rent'?' · A'+f.idx:''}</div><div class="cost"><h1>${names[f.model]}</h1><b>${cost?dollars(cost):'No fee'}</b></div><p>${rental?'Flat fare for every duration':'Autograph Aviation · Vice City'}</p></div>`;
 if(rental){
  html+=field('Rental length','From boarding',length(f.minutes),d=>stepValue('minutes',durations,d));
  html+=field('Passengers','Manifest only · excludes pilot',f.guests,d=>stepValue('guests',[0,1,2,3,4,5,6,7,8],d));
 }
 if(cost)html+=field('Payment',dollars(f.method===1?state.bank:state.cash)+' available',pay(f.method),d=>stepValue('method',[1,2],d));
 html+=`<div class="fine">${condition(f)}</div>`+cta(f.op==='manage'?'Review request':'Review details',review);
 return html;
}
function review(){
 return run(async()=>{
  const f=form;
  const res=await rpc('review',state.actor,f.op,f.idx,f.model,f.method,f.minutes,f.guests);
  if(res.model!==f.model||res.price!==price(f))throw Error('Price changed. Reopen flight.');
  token=res.token;go('confirm');
 });
}
function confirm(){
 const f=form;
 let body=line('Pilot',esc(state.actor));
 if(['rent','update'].includes(f.op))body+=line('Duration',length(f.minutes))+line('Passengers',f.guests);
 if(price(f))body+=line('Payment',pay(f.method));
 body+=cut+line(f.op==='rent'?'On boarding':f.op==='buy'?'On delivery':'Amount due',dollars(price(f)),'primary');
 return `<div class="review"><div class="ticket"><div class="eyebrow">${description(f)}</div><h1>${names[f.model]}</h1>${cut}${body}</div><p class="minor">${condition(f)}</p><div class="twin">${cta('Back',()=>go('form'))}${cta(f.op==='buy'?'Buy jet':f.op==='rent'?'Reserve':'Confirm',send)}</div></div>`;
}
function send(){
 return run(async()=>{
  const msg=await rpc('confirm',state.actor,token);
  token=null;tab=0;view='home';cursor=0;
  await refresh();draw();toast(msg)
 });
}

function parse(raw){
 return String(raw||'').split(';').map(s=>s.split(',')).filter(a=>a.length===9&&Object.hasOwn(names,a[2])&&Object.hasOwn(types,a[1])).map(([stamp,event,jet,stand,mins,guests,cost,method,secs])=>({stamp:esc(stamp),event,jet,stand:esc(stand),mins:+mins,guests:+guests,cost:+cost,method:+method,secs:+secs}));
}
function history(){
 let html=title('Flight log',items.length?'Latest '+items.length:'');
 if(!items.length)return html+`<div class="center">${icon('log',40)}<p class="minor">Your bookings, payments and returns will appear here.</p>${cta('Explore rentals',()=>switchTab(0))}</div>`;
 const first=Math.min(Math.max(0,cursor-2),Math.max(0,items.length-5));
 for(const [i,x] of items.entries()){
  const visible=i>=first&&i<first+5;
  const label=names[x.jet]+' · '+types[x.event];
  const owned=['pickup','stored','bought'].includes(x.event);
  const details=x.stamp+'  /  '+(owned?'Hangar · '+x.stand:length(x.mins)+' · '+x.guests+(x.guests===1?' guest':' guests'));
  const row=item(icon(x.cost?'buy':owned?'hangar':'flight',18),label,details,x.cost?dollars(x.cost):'',()=>{record=x;go('detail',i)},'record');
  if(visible)html+=row;
 }
 return html+`<div class="fine">${cursor+1} / ${items.length} &nbsp; · &nbsp; Select an entry for details</div>`;
}
function detail(){
 const f=record;
 let body=line('Pilot',esc(state.actor))+line('Stand',f.stand)+line('Local time',f.stamp);
 if(!['pickup','stored','bought'].includes(f.event))body+=line('Duration',length(f.mins))+line('Passengers',f.guests);
 if(f.secs)body+=line('Time used',time(f.secs));
 if(f.cost)body+=line('Paid via',pay(f.method));
 return `<div class="ticket"><div class="eyebrow">${types[f.event]}</div><h1>${names[f.jet]}</h1>${cut}${body}${cut}${line('Charged',dollars(f.cost),'primary')}</div>`+cta('Flight log',()=>go('home',items.indexOf(f)));
}
function drawError(){
 rows=[];cursor=0;view='error';
 app.innerHTML=header(true)+'<section><div class="center"><h1>Check in</h1><p class="minor">Open Autograph in free roam with the aviation service running.</p>'+cta('Try again',()=>{view='home';sync()})+'</div></section>'+back();
}
function draw(){
 rows=[];
 const home=view==='home',flight=tab===0&&state?.status!=='idle';
 if(!state){app.innerHTML=header(true)+'<section><div class="center"><h1>Autograph</h1><p class="minor">Checking the terminal…</p></div></section>';return}
 let html=header(home&&tab<3&&!flight)+'<section>';
 if(home){
  html+=flight?ticket():tab===3?history():fleet();
  html+='</section>'+hint(icon('left',12)+' Change tab '+icon('arrow',12)+' &nbsp; · &nbsp; A / Enter to select')+nav();
 }else{
  html+=view==='form'?edit():view==='confirm'?confirm():detail();
  html+='</section>'+hint(view==='confirm'?'← → Choose an action   ·   A / Enter to select':view==='form'?'↑ ↓ Choose a row &nbsp; · &nbsp; ← → Adjust':'')+back();
 }
 if(cursor>=rows.length&&rows.length){cursor=0;return draw()}
 app.innerHTML=html;
}
function input(b,repeat=false){
 if(!active||wait||repeat&&['a','b','x','y'].includes(b))return;
 if(b==='b'){
   if(view==='confirm')return go('form');
   if(view==='detail')return go('home',items.indexOf(record));
   if(view==='form'){go('home',form.prev);sync();return}
   active=false;pk?.close();return
 }
 if(!rows.length)return;
 const hor=b==='right'?1:b==='left'?-1:0;
 if(hor&&view==='home')return switchTab(tab+hor);
 if(hor&&view==='form')return rows[cursor].adjust?.(hor);
 if(b==='up'||b==='down'||hor&&view==='confirm'){
  cursor=(cursor+(hor||(b==='up'?-1:1))+rows.length)%rows.length;draw();return;
 }
 if(b==='a')return rows[cursor]?.run();
 if(b==='y'&&view==='home')route('terminal');
}
app.addEventListener('click',e=>{
 if(wait)return;
 const tabEl=e.target.closest('[data-tab]'),el=e.target.closest('[data-i]');
 if(tabEl)return switchTab(+tabEl.dataset.tab);
 if(el){cursor=+el.dataset.i;rows[cursor]?.run()}
});
// The installed SDK handles its own focusable controls. These rows use a
// single explicit cursor so the controller cannot submit twice on one press.
window.addEventListener('phone-back',e=>e.preventDefault());
const key=vk=>input(({37:'left',38:'up',39:'right',40:'down',13:'a',8:'b',27:'b'})[vk]);
if(window.chrome?.webview){
 window.chrome.webview.addEventListener('message',e=>{if(e.data?.t==='key')key(e.data.vk)});
}else window.addEventListener('keydown',e=>{if(!e.repeat||e.keyCode>=37&&e.keyCode<=40)key(e.keyCode)});
function open(){
 active=true;epoch++;state=null;form=null;token=null;items=[];main(0);sync();
}
if(pk){pk.on('pad',input);pk.on('open',open);open()}else drawError();
setInterval(()=>{if(active&&view==='home'&&state)sync()},1350);
function scale(){document.body.style.zoom=String(Math.min(window.innerWidth/345,window.innerHeight/603))}
window.addEventListener('resize',scale);scale();
})();
