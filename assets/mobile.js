'use strict';
const root=document.querySelector('#sb-mobile'), body=root.querySelector('.body'), nav=root.querySelector('nav');
const E=v=>String(v??'—').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const input=(label,id,placeholder,type='text',value='')=>'<label class="field" style="display:block"><small>'+label+'</small><input id="'+id+'" type="'+type+'" placeholder="'+placeholder+'" value="'+E(value)+'"></label>';
const title=t=>'<h2>'+E(t)+'</h2>',section=t=>'<h3>'+E(t)+'</h3>';
const dataList=(rows,fn)=>rows.length?list(...rows.map(fn)):list(['No records available','']);
const pending=new Map();let seq=0;
function call(op,args={}){const id=++seq;return new Promise((resolve,reject)=>{pending.set(id,{resolve,reject});Native.postMessage(JSON.stringify({id,op,args}));});}
window.reply=(id,ok,value)=>{const x=pending.get(id);if(x){pending.delete(id);ok?x.resolve(value):x.reject(Error(value));}};
let user=null,current='login',stack=[],cache={},machine={},alertRow={},feedback={},manual={},code='',busy=false,epoch=0,reportRows=[];
const get=path=>call('get',{path});
const date=v=>v?String(v).replace('T',' ').slice(0,16):'';
const name=r=>r.name||r.machine_name||r.machineName||r.machineId||'Machine';
const ro=()=>cache.ros?.find(r=>String(r.id)===String(user?.roId))||{};
const site=()=>ro().name||'My outlet';
const active=a=>String(a.status).toLowerCase()!=='resolved';
const fmt=(v,unit)=>v==null?'—':String(v)+(String(v).includes(unit)?'':unit);
const actions=(...items)=>'<div class="chips">'+items.map(([label,to])=>'<button data-go="'+to+'">'+label+'</button>').join('')+'</div>';
const safePairs=(r,keys)=>keys.filter(([k])=>r[k]!=null).map(([k,label])=>[E(label),E(r[k])]);
const sensorKeys=[['live_temp','Temperature'],['live_humidity','Humidity'],['live_water','Water level'],['live_odour','Odour'],['live_nh3','NH₃'],['live_h2s','H₂S'],['live_smoke','Smoke']];
const numeric=v=>v==null||String(v).trim()===''?NaN:parseFloat(v);
function plot(series,lineOnly=false){
 const points=series.filter(r=>Number.isFinite(numeric(r.v)));if(!points.length)return '<small>No readings yet</small>';
 const vv=points.map(r=>numeric(r.v)),lo=Math.min(...vv),hi=Math.max(...vv),coords=vv.map((v,i)=>[4+292*i/Math.max(1,vv.length-1),50-43*(v-lo)/(hi-lo||1)]),p=coords.map(r=>r.join(',')).join(' '),last=coords.at(-1);
 return '<svg viewBox="0 0 300 58" role="img" aria-label="Trend from '+E(vv[0])+' to '+E(vv.at(-1))+'">'+(lineOnly?'':'<polygon points="4,55 '+p+' '+last[0]+',55" fill="currentColor" opacity=".1"/>')+'<polyline points="'+p+'" fill="none" stroke="currentColor" stroke-width="2.8"/><circle cx="'+last[0]+'" cy="'+last[1]+'" r="3" fill="currentColor"/></svg><footer style="display:flex;justify-content:space-between;font-size:11px"><span>'+E(points[0].t)+' · '+E(vv[0])+'</span><span>'+E(points.at(-1).t)+' · '+E(vv.at(-1))+'</span></footer>';
}
const trend=(label,period,series)=>'<figure class="trend"><figcaption>'+label+'<small>'+period+'</small></figcaption><div class="graph">'+plot(series)+'</div></figure>';
const machineList=rs=>dataList(rs,r=>[E(name(r)),E((r.status||'Status unavailable')+' · View machine detail'),'m:'+cache.machines.indexOf(r)]);
const alertList=rs=>dataList(rs,r=>[E(r.message||r.type||'Outlet alert'),E(name(r)+' · '+date(r.timestamp)),'a:'+cache.alerts.indexOf(r)]);
const routes={readings:'analytics/readings',analysis:'analytics/history',report:'analytics/sensor-reports',usage:'analytics/usage-reports'};
const parents={machine:'machines',diagnosis:'machines',threshold:'machines',alert:'alerts',logs:'alerts',register:'scan',duplicate:'scan',assigned:'scan',comment:'more'};
let scoped=false, alertFilter='All events', reportFilter='', reportDate='', ratingFilter='All ratings';
const filterSelect=(id,label,items,value)=>'<label class="field" style="display:block"><small>'+label+'</small><select id="'+id+'" style="width:100%;border:0;background:transparent;color:inherit">'+items.map(([key,text])=>'<option value="'+E(key)+'" '+(key===value?'selected':'')+'>'+E(text)+'</option>').join('')+'</select></label>';
const exportsBar=()=>actions(['Export PDF','print']);
function filterReport(rows){return rows.filter(r=>(!reportFilter||name(r)===reportFilter)&&(!reportDate||String(r.date_ymd||r.timestamp||r.date||r.created_at||'').slice(0,10)===reportDate));}

// The sample uses the same detail renderer as the signed-in API flow.
function sampleMachineDetail() {
 const water=[64,61,58,50,47,40,32,25,18];
 const rows=water.map((value,index)=>({water:value,timestamp:new Date(2026,10,27,6,index*45).toISOString()}));
 return machineScreen(rows,{
   device:{name:'SBE20099',status:'Online',live_water:18},
   outlet:'Lake Road RO', alerts:[{machine_name:'SBE20099',status:'Active',message:'Low water level'}],preview:true
 });
}
const sampleEntry=()=>list(['Preview machine detail','SBE20099 · Sample data','sample-machine']);
async function content(id){
 if(id==='sample-machine')return sampleMachineDetail();
 if(id==='sample-readings')return title('Sensor readings')+hero('SBE20099 · Sample data','18%','Latest water level')+list(['Temperature','28 °C'],['Humidity','54%']);
 if(id==='sample-diagnosis')return title('Hardware diagnosis')+hero('SBE20099 · Sample data','Online','Updated at 12:00')+list(['Water sensor','Reporting · Low water']);
 if(id==='sample-threshold')return title('Alert thresholds')+fields(['Machine','SBE20099 · Sample data'],['Water level alert trigger','Low water']);
 if(id==='login')return '<div class="auth"><img class="authLogo" src="aarya-logo.png" alt="Aarya Innovtech">'+title('Welcome')+'<p class="intro">Please enter your credentials to access your portal</p>'+input('Mobile Number','mobile','Registered mobile','tel')+input('Password','password','••••••••','password')+btn('Sign In','signin')+sampleEntry()+list(['Policies & contact','Platform information','policy'])+'</div>';
 if(id==='policy')return title('Policies & contact')+list(['Terms & conditions','Platform usage and account security'],['Privacy policy','Data collection and telemetry storage'],['Refund policy','Hardware warranty and service cancellations'],['Contact us','Contact your outlet administrator'])+btn('Return',user?'profile':'login');
 if(id==='more')return more();
 if(id==='profile')return title('Manager profile')+hero('RO Manager',E(site()),'Assigned retail outlet')+list(['Organisation',E(ro().omc_name||user.omcId)],['Access','Outlet machines, monitoring and QR registration'],['Policies & contact','Account and service information','policy'])+btn('Sign out','logout');
 if(id==='home'){
 const [stats,ms,as,fs,rs]=await Promise.all(['analytics/dashboard-stats','machines','alerts','feedback','ro'].map(get));Object.assign(cache,{machines:ms,alerts:as,feedback:fs,ros:rs});
 return homeScreen(stats,ms,as,fs);
 }
 if(id==='machines'){cache.machines=await get('machines');return title('Machines')+input('Search machines','search','Machine ID or outlet')+hero(E(site()),cache.machines.length+' machines','Assigned to your outlet')+'<div id="matches">'+machineList(cache.machines)+'</div>'+(!cache.machines.length?sampleEntry():'');}
 if(id==='machine'){
 const start=new Date();start.setHours(0,0,0,0);
 const rows=(await get(routes.readings)).filter(r=>name(r)===name(machine)&&Date.parse(r.timestamp)>=start.getTime()).sort((a,b)=>Date.parse(a.timestamp)-Date.parse(b.timestamp));
 return machineScreen(rows);}
 if(id==='threshold'||id==='diagnosis')return title(id==='threshold'?'Alert thresholds':'Machine diagnosis')+hero(E(site()),E(name(machine)),E(machine.status))+list(...(id==='threshold'?safePairs(machine,Object.keys(machine).filter(k=>/limit|trigger/i.test(k)).map(k=>[k,k.replaceAll('_',' ')])):safePairs(machine,sensorKeys)))+btn('Return to machine','machine');
 if(['alerts','logs','hygiene'].includes(id)){const rs=cache.alerts=await get('alerts');const events=(id==='hygiene'?filterReport(rs):rs).filter(r=>id==='alerts'?active(r):id==='logs'&&alertFilter==='Resolved'?!active(r):id==='logs'&&alertFilter!=='All events'?String(r.severity||r.type||'').toLowerCase().includes(alertFilter.toLowerCase()):true);reportRows=events;return title(id==='alerts'?'Alerts':id==='logs'?'Alert history':'Hygiene & alerts')+(id==='logs'?filterSelect('alertFilter','Event filter',['All events','Warning','Critical','Resolved'].map(v=>[v,v]),alertFilter):'')+hero(E(site()),rs.filter(active).length+' active',rs.length+' recorded events')+section(id==='alerts'?'Active alerts':'Events')+alertList(events)+(id==='alerts'?btn('View alert history','logs'):actions(['Export PDF','print']));}
 if(id==='alert'){
 const ms=cache.machines||await get('machines');const m=ms.find(x=>name(x)===name(alertRow));
 const water=/water/i.test(String(alertRow.message||alertRow.type||''));
 const readings=water&&m?(await get(routes.readings)).filter(r=>name(r)===name(m)&&Date.parse(r.timestamp)>=Date.now()-21600000).sort((a,b)=>Date.parse(a.timestamp)-Date.parse(b.timestamp)):[];
 return title(alertRow.message||'Alert detail')+hero(E(name(alertRow)),E(water&&m?m.live_water??alertRow.status:alertRow.status||'Active'),E(alertRow.type||'Sensor alert'))+(water?trend('Water level','Last 6 hours',readings.map(r=>({v:r.water,t:date(r.timestamp).slice(-5)}))):'')+list(['Outlet',E(site())],['Detected',E(date(alertRow.timestamp))],['Machine details','Inspect current readings','alertmachine']);
 }
 if(id==='feedback'){cache.feedback=await get('feedback');const rs=cache.feedback.filter(r=>ratingFilter==='All ratings'||Number(r.rating)===Number(ratingFilter));reportRows=rs;const ratings=rs.map(r=>numeric(r.rating)).filter(Number.isFinite);return title('Outlet feedback')+filterSelect('ratingFilter','Rating',['All ratings','1','2','3','4','5'].map(v=>[v,v]),ratingFilter)+hero(E(site()),ratings.length?(ratings.reduce((a,b)=>a+b,0)/ratings.length).toFixed(1)+' / 5':'—',rs.length+' responses')+section('Recent responses')+dataList(rs,r=>[E(r.rating)+' / 5',E(r.comment||date(r.created_at)),'f:'+cache.feedback.indexOf(r)])+actions(['Export PDF','print']);}
 if(id==='comment')return title('Feedback detail')+hero(E(site()),E(feedback.rating)+' / 5',E(date(feedback.created_at)))+list(...safePairs(feedback,[['comment','Visitor comment'],['machine_name','Machine'],['issue','Issue']]));
 if(id==='reports')return title('Reports')+fields(['Assigned outlet',E(site())])+filterSelect('reportMachine','Machine',[['','All outlet machines'],...(cache.machines||[]).map(r=>[name(r),name(r)])],reportFilter)+input('Date · optional','reportDate','','date',reportDate)+section('Choose report')+list(['Usage analytics','Visitor counts by machine','usage'],['Hygiene & alerts','Active and resolved events','hygiene'],['Sensor telemetry','Time-stamped measurements','report']);
 if(routes[id]){
 let rs=await get(routes[id]);if(id==='usage'||id==='report')rs=filterReport(rs);if(scoped&&id==='readings')rs=rs.filter(r=>name(r)===name(machine));reportRows=rs;
 const r=rs[0]||{},titles={analysis:'Sensor trends',usage:'Usage analytics',report:'Telemetry report',readings:'Sensor readings'};
 const keys={analysis:[['date','Date'],['avg_temp','Temperature'],['avg_water','Water level']],usage:[['date','Date'],['visits','Visits']],report:[['date','Date'],['tempAvg','Temperature'],['waterAvg','Water level']],readings:[['temp','Temperature'],['humidity','Humidity'],['water','Water level'],['vocGas','Odour'],['nh3','NH₃'],['h2s','H₂S'],['smoke','Smoke']]};
 if(id==='readings'){
 const sensorRows=safePairs(r,[['humidity','Humidity'],['water','Water level'],['vocGas','Odour'],['nh3','NH₃'],['h2s','H₂S'],['smoke','Smoke']]);
 return title(titles[id])+chips('Latest',E(r.machineId||site()))+hero(E(r.machineId||site()),E(fmt(r.temp,' °C')),'Temperature · '+E(date(r.timestamp)))+(sensorRows.length?list(...sensorRows):list(['No readings yet','']))+btn('View trends','analysis')+exportsBar()+(rs.length>1?section('Earlier readings')+dataList(rs.slice(1),x=>[E(x.machineId),E(date(x.timestamp))+' · '+E(fmt(x.temp,' °C'))]):'');
 }
 return title(titles[id])+hero(E(scoped&&id==='readings'?name(machine):site()),id==='readings'?E(fmt(r.temp,' °C')):id==='usage'?rs.reduce((a,b)=>a+(Number(b.visits)||0),0)+' visits':rs.length+' samples',id==='readings'?'Latest temperature':'Outlet records')+(id==='analysis'?trend('Water level','Reporting period',rs.map(x=>({v:x.avg_water,t:x.date}))):'')+dataList(rs,r=>[E(r.machineId||r.date||date(r.timestamp)||'Reading'),safePairs(r,keys[id]).map(([k,v])=>k+' '+v).join(' · ')])+actions(['Export PDF','print']);
 }
 if(id==='scan')return title('Scan machine')+'<button class="camera" style="width:100%" aria-label="Open camera" data-go="camera"><span class="target"><i></i><i></i><i></i><i></i></span><small>Align the QR code inside the frame</small></button>'+actions(['Camera','camera'],['QR image','gallery'],['Take photo','photo'])+'<div class="entry">'+input('Or enter machine ID','code','SBE20102','text',code)+btn('Continue to registration','verify')+'</div>';
 if(id==='register')return title('Register machine')+fields(['Verified machine ID',E(manual.machineId)],['Assigned outlet',E(site())],['OMC',E(ro().omc_name||user.omcId)])+input('Installation date','installed','','date',new Date().toLocaleDateString('en-CA'))+input('Wi-Fi name · optional','ssid','Outlet network')+input('Wi-Fi password · optional','wifi','••••••••','password')+btn('Confirm assignment','assign');
 if(id==='duplicate')return title('Already registered')+hero('Existing QR','Already assigned','This QR has already been registered.')+btn('Scan another machine','scan');
 return title('Machine assigned')+hero('Registration complete',E(manual.machineId),E(site()))+btn('Scan another machine','scan');
}
function back(){if(stack.length){show(stack.pop());return true;}if(user&&current!=='home'){show('home');return true;}return false;}window.mobileBack=back;
async function show(id){current=id;root.dataset.page=id==='sample-machine'?'machine':id;root.classList.remove('dark');root.querySelector('.openMenu').innerHTML=icons.ChevronLeft;root.querySelector('.wordmark').innerHTML=root.dataset.page==='machine'?'Machine detail':'<span class="mark">S</span>SmartBuddy';const stamp=++epoch,guest=!user;
 root.querySelector('.openMenu').hidden=tabs.some(t=>t[0]===id)||id==='login';root.querySelector('.role').hidden=guest;root.querySelector('.theme').innerHTML=root.classList.contains('dark')?icons.Sun:icons.Moon;
 const sample=id.startsWith('sample-');const activeTab=sample?'machines':parents[id]||id;
 nav.style.display=guest&&!sample?'none':'flex';root.querySelector('.role').hidden=guest&&!sample;nav.innerHTML=tabs.map(([key,ic,label])=>'<button data-go="'+key+'" class="'+(key==='scan'?'scanTab':'')+'" '+((tabs.some(t=>t[0]===activeTab)?activeTab:'more')===key?'aria-current="page"':'')+'><i>'+icons[ic]+'</i>'+label+'</button>').join('');
 body.innerHTML=id==='machine'?machineScreen([],{historyMessage:'Loading today’s readings…'}):'<small>Loading…</small>';body.scrollTop=0;
 try{const html=await content(id);if(stamp===epoch)body.innerHTML=html;}catch(e){if(stamp===epoch)body.innerHTML=(id==='machine'?machineScreen([],{historyMessage:'Today’s readings are unavailable.'}):'')+'<p class="error">'+E(e.message)+'</p>'+btn('Retry','retry');}}
function navTo(id){stack.push(current);show(id);}
function warning(e){body.querySelector('.error')?.remove();const p=document.createElement('p');p.className='error';p.textContent=e.message;body.append(p);p.scrollIntoView({block:'nearest'});}
window.sessionEnded=()=>{user=null;stack=[];cache={};machine={};alertRow={};feedback={};manual={};code='';reportRows=[];reportFilter='';reportDate='';ratingFilter='All ratings';alertFilter='All events';show('login');};
root.addEventListener('change',e=>{switch(e.target.id){case 'reportMachine':reportFilter=e.target.value;break;case 'reportDate':reportDate=e.target.value;break;case 'ratingFilter':ratingFilter=e.target.value;show('feedback');break;case 'alertFilter':alertFilter=e.target.value;show('logs');break;}});
root.addEventListener('input',e=>{if(e.target.id==='search'){const q=e.target.value.toLowerCase();document.querySelector('#matches').innerHTML=machineList(cache.machines.filter(r=>(name(r)+' '+site()).toLowerCase().includes(q)));}});
root.addEventListener('click',async e=>{
 if(busy)return;if(e.target.closest('.theme')){root.classList.toggle('dark');root.querySelector('.theme').innerHTML=root.classList.contains('dark')?icons.Sun:icons.Moon;return;}
 if(e.target.closest('.openMenu')){back();return;}
 let id=e.target.closest('[data-go]')?.dataset.go;if(!id)return;busy=true;
 try{
 if(!user&&current.startsWith('sample-')&&!id.startsWith('sample-')){stack=[];show('login');return;}
 if(id==='signin'){const u=await call('login',{mobile:document.querySelector('#mobile').value,password:document.querySelector('#password').value});user=u;stack=[];await show('home');return;}
 if(id==='logout'){await call('logout');window.sessionEnded();return;}
 if(id==='retry'){await show(current);return;}
 if(id==='print'){await call('print',{title:body.querySelector('h2').textContent,rows:reportRows});return;}
 if(['camera','photo','gallery','verify'].includes(id)){code=id==='verify'?document.querySelector('#code').value.trim():await call(id);if(!code){if(id==='verify')throw Error('Enter a machine ID to continue.');return;}try{manual=await call('verify',{code});}catch(e){if(/Existing QR/i.test(e.message)){navTo('duplicate');return;}throw e;}navTo('register');return;}
 if(id==='assign'){await call('assign',{installed:document.querySelector('#installed').value,ssid:document.querySelector('#ssid').value,wifi:document.querySelector('#wifi').value});code='';navTo('assigned');return;}
 if(id.startsWith('m:')){machine=cache.machines[Number(id.slice(2))];id='machine';}
 if(id.startsWith('a:')){alertRow=cache.alerts[Number(id.slice(2))];id='alert';}
 if(id.startsWith('f:')){feedback=cache.feedback[Number(id.slice(2))];id='comment';}
 if(id==='alertmachine'){cache.machines=await get('machines');machine=cache.machines.find(r=>name(r)===name(alertRow));if(!machine)throw Error('Machine unavailable');id='machine';}
 scoped=id==='readings'&&current==='machine';
 if(nav.contains(e.target)){stack=[];show(id);}else navTo(id);
 }catch(e){warning(e);}finally{busy=false;}
});
let startY=null;
body.addEventListener('touchstart',e=>{startY=body.scrollTop===0?e.touches[0].clientY:null;},{passive:true});
body.addEventListener('touchend',e=>{if(user&&!busy&&startY!==null&&e.changedTouches[0].clientY-startY>85&&!['register','scan'].includes(current))show(current);startY=null;},{passive:true});
document.addEventListener('keydown',e=>{if(e.key==='Enter'&&current==='login')body.querySelector('.cta')?.click();});
async function startPortal(){
 if(!window.Native){await show('login');return;}
 try{user=await call('restore');await show(user?'home':'login');}
 catch(e){await show('login');warning(e);}
}
startPortal();
