const $=id=>document.getElementById(id);
const KEY='worktime-v1';
let data=JSON.parse(localStorage.getItem(KEY)||'{"events":[]}'),editSegmentStartId=null;
let selectedDay=localDate(new Date());
function localDate(d){return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`}
const now=()=>new Date().toISOString();
const dateKey=d=>localDate(new Date(d));
const time=d=>{const x=new Date(d);return `${x.getHours()}:${String(x.getMinutes()).padStart(2,'0')}`};
const fmt=ms=>{let s=Math.max(0,Math.floor(ms/1000));return [Math.floor(s/3600),Math.floor(s%3600/60),s%60].map(n=>String(n).padStart(2,'0')).join(':')};
const save=()=>localStorage.setItem(KEY,JSON.stringify(data));
function dayEvents(day){return data.events.filter(e=>dateKey(e.at)===day).slice().sort((a,b)=>a.at.localeCompare(b.at))}
function intervals(day){const ev=dayEvents(day);let w=0,b=0,state='off',last=null;for(const e of ev){const t=new Date(e.at).getTime();if(last!==null){if(state==='work')w+=t-last;if(state==='break')b+=t-last}state=e.type;last=t}if(last!==null){if(state==='work')w+=Date.now()-last;if(state==='break')b+=Date.now()-last}return {w,b,state,ev}}

function durationText(ms){const total=Math.floor(Math.max(0,ms)/60000),hours=Math.floor(total/60),minutes=total%60;return hours?`共 ${hours} 小時 ${minutes} 分鐘`:`共 ${minutes} 分鐘`}
function recordSegments(day){
  const ev=dayEvents(day),out=[];let state='off',start=null,startEvent=null;
  for(const e of ev){
    const at=new Date(e.at).getTime();
    if((state==='work'||state==='break')&&start!==null)out.push({type:state,start,end:at,startEvent,endEvent:e});
    state=e.type;
    if(state==='work'||state==='break'){start=at;startEvent=e}else{start=null;startEvent=null}
  }
  if((state==='work'||state==='break')&&start!==null){
    const end=day===localDate(new Date())?Date.now():new Date(day+'T23:59:59').getTime();
    out.push({type:state,start,end,startEvent,endEvent:null});
  }
  return out;
}
function inputTime(ms){
  const d=new Date(ms);
  return `${String(d.getHours()).padStart(2,'0')}:${String(d.getMinutes()).padStart(2,'0')}`;
}
function atDayTime(day,value){
  const [year,month,date]=day.split('-').map(Number);
  const [hour,minute]=value.split(':').map(Number);
  return new Date(year,month-1,date,hour,minute,0,0);
}
function normalizeDayEvents(day){
  const events=dayEvents(day),keep=new Set();
  let state='off';
  for(const event of events){
    if(event.type===state)continue;
    keep.add(event.id);
    state=event.type;
  }
  data.events=data.events.filter(event=>dateKey(event.at)!==day||keep.has(event.id));
}
function segmentHtml(seg,editable=false){
  const ms=Math.max(0,seg.end-seg.start),over=seg.type==='work'&&ms>4*60*60*1000;
  const label=seg.type==='work'?'上班':'休息';
  const tools=editable?`<div class="tools"><button data-edit-segment="${seg.startEvent.id}">編輯</button><button data-del-segment="${seg.startEvent.id}">刪除</button></div>`:'';
  const active=!seg.endEvent?'data-active-segment="true"':'';
  return `<div class="record ${over?'over-limit':''}" data-segment-id="${seg.startEvent.id}" ${active}><div class="record-main"><strong>${label}</strong><span class="record-range" data-live-range>${time(seg.start)} - ${time(seg.end)}</span><span class="record-duration" data-live-duration>${durationText(ms)}</span></div>${tools}</div>`;
}

function reloadStoredData(){
  try{
    const raw=localStorage.getItem(KEY);
    if(!raw)return;
    const saved=JSON.parse(raw);
    if(saved&&Array.isArray(saved.events))data=saved;
  }catch(error){
    console.error('讀取工時紀錄失敗：',error);
  }
}
function refreshPageData(){
  reloadStoredData();
  render();
  updateLiveUI();
}
function updateLiveUI(){
  const today=localDate(new Date());
  const v=intervals(today);
  $('workTotal').textContent=fmt(v.w);
  $('stateText').textContent=v.state==='work'?'上班中':v.state==='break'?'休息中':'尚未開始';
  $('status').textContent=$('stateText').textContent;
  $('status').className='pill '+(v.state==='work'?'work':v.state==='break'?'break':'');
  $('startWork').disabled=v.state==='work';
  $('startBreak').disabled=v.state!=='work';
  $('endWork').disabled=v.state==='off';

  const active=recordSegments(today).find(segment=>!segment.endEvent);
  if(!active)return;
  const end=Date.now();
  const elapsed=Math.max(0,end-active.start);
  document.querySelectorAll('[data-segment-id]').forEach(row=>{
    if(row.dataset.segmentId!==active.startEvent.id)return;
    const range=row.querySelector('[data-live-range]');
    const duration=row.querySelector('[data-live-duration]');
    if(range)range.textContent=`${time(active.start)} - ${time(end)}`;
    if(duration)duration.textContent=durationText(elapsed);
  });
}
function add(type,label){data.events.push({id:crypto.randomUUID(),type,label,at:now()});save();render()}
function renderCalendar(month){const [yy,mm]=month.split('-').map(Number),first=new Date(yy,mm-1,1),count=new Date(yy,mm,0).getDate(),offset=(first.getDay()+6)%7;let out=['一','二','三','四','五','六','日'].map(x=>`<div class="cal-head">${x}</div>`).join('');for(let i=0;i<offset;i++)out+='<div class="cal-day empty"></div>';for(let n=1;n<=count;n++){const d=`${yy}-${String(mm).padStart(2,'0')}-${String(n).padStart(2,'0')}`,v=intervals(d),has=v.ev.length>0;out+=`<button class="cal-day ${d===localDate(new Date())?'today':''} ${d===selectedDay?'selected':''}" data-day="${d}"><span>${n}</span><span class="dot">${has?'●':' '}</span><span class="mini">${has?fmt(v.w).slice(0,5):' '}</span></button>`}$('calendar').innerHTML=out}
function render(){const today=localDate(new Date()),v=intervals(today);$('today').textContent=new Date().toLocaleDateString('zh-TW',{year:'numeric',month:'long',day:'numeric',weekday:'long'});$('workTotal').textContent=fmt(v.w);$('stateText').textContent=v.state==='work'?'上班中':v.state==='break'?'休息中':'尚未開始';$('status').textContent=$('stateText').textContent;$('status').className='pill '+(v.state==='work'?'work':v.state==='break'?'break':'');$('startWork').disabled=v.state==='work';$('startBreak').disabled=v.state!=='work';$('endWork').disabled=v.state==='off';$('count').textContent=recordSegments(today).length+' 段';$('records').innerHTML=recordSegments(today).length?recordSegments(today).slice().reverse().map(s=>segmentHtml(s)).join(''):'<p class="empty">還沒有時間紀錄</p>';const month=$('month').value||today.slice(0,7);if(!selectedDay.startsWith(month))selectedDay=today.startsWith(month)?today:month+'-01';renderCalendar(month);const sel=intervals(selectedDay);$('selectedDay').textContent=`${selectedDay} · 上班 ${fmt(sel.w)} · 休息 ${fmt(sel.b)}`;$('history').innerHTML=recordSegments(selectedDay).length?recordSegments(selectedDay).slice().reverse().map(s=>segmentHtml(s,true)).join(''):'<p class="empty">這一天沒有時間紀錄</p>'}
$('startWork').onclick=()=>add('work','上班');$('startBreak').onclick=()=>{const state=intervals(localDate(new Date())).state;add(state==='break'?'work':'break',state==='break'?'結束休息':'開始休息')};$('endWork').onclick=()=>add('off','下班');
$('month').value=localDate(new Date()).slice(0,7);$('month').onchange=()=>{selectedDay=$('month').value+'-01';render()};
$('calendar').onclick=e=>{const b=e.target.closest('[data-day]');if(b){selectedDay=b.dataset.day;render()}};
$('history').onclick=e=>{
  const editButton=e.target.closest('[data-edit-segment]');
  const deleteButton=e.target.closest('[data-del-segment]');
  if(!editButton&&!deleteButton)return;
  const id=editButton?editButton.dataset.editSegment:deleteButton.dataset.delSegment;
  const segment=recordSegments(selectedDay).find(s=>s.startEvent?.id===id);
  if(!segment)return;
  if(deleteButton){
    const label=segment.type==='work'?'上班':'休息';
    if(confirm(`確定刪除這段${label}紀錄？\n刪除後會自動合併因此連續的相同狀態紀錄。`)){
      data.events=data.events.filter(x=>x.id!==id);
      normalizeDayEvents(selectedDay);
      save();render();
    }
    return;
  }
  editSegmentStartId=id;
  $('editStartTime').value=inputTime(segment.start);
  $('editEndTime').value=inputTime(segment.end);
  $('editNote').textContent=segment.endEvent
    ?'可直接調整這段紀錄的開始與結束時間。'
    :'這段紀錄仍在進行中；設定結束時間並儲存即可補上結束紀錄。';
  $('editDialog').showModal();
};
$('editForm').onsubmit=e=>{
  if(e.submitter?.value==='cancel')return;
  e.preventDefault();
  const events=dayEvents(selectedDay);
  const segment=recordSegments(selectedDay).find(s=>s.startEvent?.id===editSegmentStartId);
  if(!segment){alert('找不到這段紀錄，請重新開啟編輯。');return;}
  const startAt=atDayTime(selectedDay,$('editStartTime').value);
  const endAt=atDayTime(selectedDay,$('editEndTime').value);
  if(Number.isNaN(startAt.getTime())||Number.isNaN(endAt.getTime())){alert('請輸入有效的開始與結束時間。');return;}
  if(startAt.getTime()>=endAt.getTime()){alert('結束時間必須晚於開始時間。');return;}
  const dayStart=new Date(selectedDay+'T00:00:00').getTime();
  const dayEnd=dayStart+24*60*60*1000;
  const startIndex=events.findIndex(x=>x.id===segment.startEvent.id);
  const endIndex=segment.endEvent?events.findIndex(x=>x.id===segment.endEvent.id):-1;
  const previousEvent=startIndex>0?events[startIndex-1]:null;
  const nextEvent=endIndex>=0&&endIndex<events.length-1?events[endIndex+1]:null;
  if(previousEvent&&startAt.getTime()<=new Date(previousEvent.at).getTime()){alert('開始時間不能早於或等於前一筆紀錄。');return;}
  if(endAt.getTime()>=dayEnd){alert('結束時間必須在當日 23:59 以前。');return;}
  if(nextEvent&&endAt.getTime()>=new Date(nextEvent.at).getTime()){alert('結束時間不能晚於或等於下一筆紀錄。');return;}
  if(selectedDay===localDate(new Date())&&endAt.getTime()>Date.now()){alert('今天的結束時間不能設定在未來。');return;}
  segment.startEvent.at=startAt.toISOString();
  if(segment.endEvent){
    segment.endEvent.at=endAt.toISOString();
  }else{
    const endType=segment.type==='work'?'off':'work';
    const endLabel=segment.type==='work'?'下班':'結束休息';
    data.events.push({id:crypto.randomUUID(),type:endType,label:endLabel,at:endAt.toISOString()});
  }
  save();
  $('editDialog').close();
  editSegmentStartId=null;
  render();
};
reloadStoredData();
render();
updateLiveUI();
setInterval(updateLiveUI,1000);
window.addEventListener('pageshow',refreshPageData);
window.addEventListener('focus',refreshPageData);
document.addEventListener('visibilitychange',()=>{if(!document.hidden)refreshPageData()});
window.addEventListener('storage',event=>{if(event.key===KEY||event.key===null)refreshPageData()});
if('serviceWorker'in navigator)window.addEventListener('load',()=>navigator.serviceWorker.register('./sw.js'));