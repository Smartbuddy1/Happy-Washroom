const clockTime = value => {
  if (!value) return '';
  const d = new Date(value);
  return Number.isFinite(d.getTime()) ? d.toLocaleTimeString('en-GB',{hour:'2-digit',minute:'2-digit'}) : '';
};
const shortDay = value => {
  if (!value) return '';
  const d = new Date(value);
  return Number.isFinite(d.getTime()) ? d.toLocaleDateString('en-GB',{day:'numeric',month:'short'}) : String(value);
};
function visitCard(stats) {
 const points=(stats.dailyFootfall||[]).slice(-7);
 const today=Number(stats.todayUsers)||0,first=points[0],delta=today-(Number(first?.users)||0);
 const label=shortDay(first?.fullDay)||first?.day||'';
 const max=Math.max(1,...points.map(r=>Number(r.users)||0));
 const bars=points.map(r=>'<i style="height:'+Math.max(3,Math.round(100*(Number(r.users)||0)/max))+'%" aria-label="'+E(r.day)+': '+E(r.users)+' visits"></i>').join('');
 return '<button class="visit" data-go="usage"><span class="visitLabel">Visits today'+(first?'<em>'+(delta>0?'+':'')+delta+' vs '+E(label)+'</em>':'')+'</span><strong>'+today+'</strong><span class="bars">'+bars+'</span><footer><span>'+(first?E(label)+' · '+E(first.users):'No history yet')+'</span><span>Today · '+today+'</span></footer></button>';
}
function homeScreen(stats,ms,as,fs) {
 const a=as.find(active),recent=ms.slice().sort((x,y)=>String(y.updated_at||'').localeCompare(String(x.updated_at||'')))[0];
 const t=numeric(recent?.live_temp);
 const activity=recent?'<button class="recent" data-go="m:'+ms.indexOf(recent)+'"><span class="bubble">'+(Number.isFinite(t)?Math.round(t)+'°':icons.Radio)+'</span><span><strong>'+E(name(recent))+' reported</strong><small>'+E([clockTime(recent.updated_at),Number.isFinite(t)?'Temperature '+t+' °C':recent.status].filter(Boolean).join(' · '))+'</small></span><span class="end">›</span></button>':list(['No recent activity','']);
 return '<div class="date">'+E(new Date().toLocaleDateString('en-GB',{weekday:'long'})+', '+new Date().toLocaleDateString('en-GB',{day:'numeric',month:'long'}))+'</div>'+title(site())+visitCard(stats)+'<div class="pair"><button data-go="machines"><strong>'+ms.length+'</strong><small>Outlet machines</small></button><button data-go="feedback"><strong>'+fs.length+'</strong><small>Visitor responses</small></button></div>'+section('Needs attention')+'<button class="warning" data-go="'+(a?'a:'+as.indexOf(a):'alerts')+'"><span class="warningIcon">'+icons.Bell+'</span><span><strong>'+E(a?.message||'No active alerts')+'</strong><small>'+E(a?[name(a),clockTime(a.timestamp)].filter(Boolean).join(' · '):site())+'</small></span><span class="review">Review</span></button>'+section('Recent activity')+activity;
}
function waterChart(rows) {
 const points=rows.filter(r=>Number.isFinite(numeric(r.water)));
 if(!points.length)return '<small>No readings today</small>';
 const xy=points.map((r,i)=>[(i/Math.max(1,points.length-1))*316,92-(Math.min(100,Math.max(0,numeric(r.water)))*.92)]);
 const path=xy.map(p=>p.join(',')).join(' '),end=xy.at(-1);
 const caption=r=>E(clockTime(r.timestamp))+' · '+E(fmt(r.water,'%'));
 return '<svg class="waterChart" viewBox="0 0 316 96" preserveAspectRatio="none" aria-label="Water level today"><polygon points="0,94 '+path+' '+end[0]+',94" fill="#e2efee"/><polyline points="'+path+'" fill="none" stroke="#087e88" stroke-width="2.8" stroke-linejoin="round"/><circle cx="'+end[0]+'" cy="'+end[1]+'" r="5" fill="#e76824"/></svg><div class="chartEnds"><span>'+caption(points[0])+'</span><span>'+caption(points.at(-1))+'</span></div>';
}
function machineScreen(rows, options={}) {
 const device=options.device??machine, outlet=options.outlet??site();
 const alerts=options.alerts??cache.alerts??[];
 const historyMessage=options.historyMessage;

 const latest=rows.at(-1),water=numeric(latest?.water??device.live_water),known=Number.isFinite(water);
 const percent=known?Math.min(100,Math.max(0,water)):0;
 const warning=alerts.some(a=>active(a)&&name(a)===name(device)&&/water/i.test(a.message||a.type||''))||String(device.live_water||'').toLowerCase()==='low';
 const stamp=clockTime(latest?.timestamp||device.updated_at);
 const tools=[['readings','Activity','Sensor readings','Temperature, humidity and gases'],['diagnosis','CheckCircle2','Hardware diagnosis','Inspect sensor status'],['threshold','SlidersHorizontal','Alert thresholds','Review configured limits']];
 return '<section class="summary"><div class="gauge"><svg viewBox="0 0 132 132" aria-hidden="true"><circle cx="66" cy="66" r="59" fill="none" stroke="#e3edeb" stroke-width="14"/><circle cx="66" cy="66" r="59" fill="none" stroke="'+(warning||percent<=20?'#e76824':'#0e7c86')+'" stroke-width="14" pathLength="100" stroke-dasharray="'+percent+' 100" stroke-linecap="'+(percent?'round':'butt')+'" transform="rotate(-90 66 66)"/></svg><strong>'+(known?E(water)+'%':'—')+'</strong><small>water</small></div><div><small>'+E(outlet)+'</small><b class="deviceID">'+E(name(device))+'</b><div class="states"><span>● '+E(device.status||'Unknown')+'</span>'+(warning?'<span class="low">Low water</span>':'')+'</div><small>'+(stamp?'Updated at '+E(stamp):'Update time unavailable')+(options.preview?' · Sample':'')+'</small></div></section><figure class="trend"><figcaption>Water level<small>Today</small></figcaption><div class="graph">'+(historyMessage?'<small>'+E(historyMessage)+'</small>':waterChart(rows))+'</div></figure><div class="toolGrid">'+tools.map(([id,ic,label,desc])=>'<button data-go="'+(options.preview?'sample-'+id:id)+'"><i class="bubble">'+icons[ic]+'</i><span><strong>'+label+'</strong><small>'+desc+'</small></span></button>').join('')+'</div>';
}
function fitOutletLayout(){
 const width=document.documentElement.clientWidth;
 const height=window.innerHeight;
 const landscape=width>height && height<540 && width>=500;
 const scale=landscape?1:width<=540?Math.min(width/390,Math.max(.88,height/830)):1;
 const doc=document.documentElement;
 doc.style.setProperty('--screen-scale',String(scale));
 const available=height/scale;
 doc.dataset.density=landscape?'wide':available<650?'short':available<820?'compact':'regular';
}
fitOutletLayout();
window.addEventListener('resize',fitOutletLayout);
