{
const I=window.Invoice,$=i=>document.getElementById(i),SVG='http://www.w3.org/2000/svg';
const HEX={dk:'#3f3f3f',or:'#cb6220',wh:'#ffffff'},CMYK={dk:[.65,.56,.53,.56],or:[.16,.67,.94,.05],wh:[0,0,0,0]};
const today=()=>{const d=new Date();return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0')};
const BIZ=[['company','Company name'],['signoff','Sign-off line'],['addr1','Address line 1'],['addr2','Address line 2'],['phone','Phone'],['email','Email'],['web','Website'],['account','Bank account name'],['accountNo','Bank account number'],['sort','Sort code'],['vatNo','VAT registration number']];
let db=null,dl=null,list=new Map(),biz={},bizReady=false,cur=null,fresh=true,ready=false;
const queued=new Map(),running=new Set();
$('mark').setAttribute('d',LOGO.join(''));

// ---- fonts and measuring
const ctx=document.createElement('canvas').getContext('2d');
const width=(s,f,z)=>{ctx.font='100px '+f;return ctx.measureText(s).width*z/100};
const fontsReady=Promise.all(Object.entries(FONTS).map(([n,b])=>{const f=new FontFace(n,Uint8Array.from(atob(b),c=>c.charCodeAt(0)));document.fonts.add(f);return f.load()}));

// ---- messages
function say(t,bad){$('msg').textContent=t;$('msg').className=bad?'bad':''}
let undo=null,tt;
function toast(t,fn){undo=fn;$('toast').firstChild.textContent=t;$('toast').hidden=false;clearTimeout(tt);tt=setTimeout(()=>$('toast').hidden=true,9000)}
$('toast').lastChild.onclick=()=>{$('toast').hidden=true;undo?.()};

// ---- saving: one write at a time for each document
const clone=o=>JSON.parse(JSON.stringify(o));
async function drain(path){
  if(running.has(path)||!db)return;running.add(path);
  while(queued.has(path)){
    const v=queued.get(path);
    try{
      try{await(v?db.doc(path).set(v):db.doc(path).delete())}
      catch(e){if(e?.code!=='unavailable')throw e;await new Promise(r=>setTimeout(r,800+Math.random()*800));await(v?db.doc(path).set(v):db.doc(path).delete())}
      if(queued.get(path)===v)queued.delete(path);
      if(!queued.size)say('All changes saved');
    }catch(e){say('Your last change could not be saved. Keep this page open; it will try again when you next edit.',true);break}
  }
  running.delete(path);
}
const timers={};
function store(path,v,wait){queued.set(path,v);if(db)say('Saving…');clearTimeout(timers[path]);timers[path]=setTimeout(()=>drain(path),wait||0)}
const bodyOf=c=>{const b=clone(c);delete b.id;return b};
function changed(){
  if(!ready)return;
  fresh=false;const b=bodyOf(cur);list.set(cur.id,b);
  if(db)store('invoices/'+cur.id,b,600);
  refresh();drawList();
}
addEventListener('visibilitychange',()=>{
  if(document.visibilityState==='hidden'){for(const p of queued.keys())drain(p)}
  else if(cur&&fresh&&cur.date!==today()){cur.date=today();$('date').value=cur.date;refresh()}
});

// ---- the open invoice
const newId=()=>'i'+Date.now().toString(36)+Math.random().toString(36).slice(2,8);
const blank=()=>({id:newId(),number:I.nextNumber([...list.values()].map(v=>v.number)),date:today(),client:'',address:'',vatOn:true,vatRate:'20',items:[{date:'',desc:'',price:''}]});
const str=v=>v==null?'':String(v);
const tidy=(id,d)=>({id,number:str(d.number),date:str(d.date),client:str(d.client),address:str(d.address),vatOn:d.vatOn!==false,vatRate:str(d.vatRate??'20'),items:(Array.isArray(d.items)?d.items:[]).map(i=>({date:str(i.date),desc:str(i.desc),price:str(i.price)}))});
function show(inv,isNew){cur=inv;fresh=!!isNew;for(const k of['number','date','client','address','vatRate'])$(k).value=cur[k];$('vatOn').checked=cur.vatOn;drawItems();refresh();drawList()}
function drawItems(focus){
  $('items').replaceChildren(...cur.items.map((it,n)=>{
    const r=document.createElement('div');r.className='row';
    r.innerHTML='<textarea rows="1" placeholder="Description of work"></textarea><input class="price" inputmode="decimal" autocomplete="off" placeholder="£0"><button class="del" type="button">×</button><label class="day">Date of work (optional)<input type="date"></label><p class="err" hidden>Enter a price such as 400 or 1,250.50.</p>';
    const[d,p,x,l,e]=r.children,day=l.querySelector('input');
    d.id='desc'+n;p.id='price'+n;day.id='day'+n;
    d.setAttribute('aria-label','Description, item '+(n+1));p.setAttribute('aria-label','Price, item '+(n+1));x.setAttribute('aria-label','Remove item '+(n+1));
    d.value=it.desc;p.value=it.price;day.value=it.date;
    const grow=()=>{d.style.height='auto';d.style.height=d.scrollHeight+2+'px'};requestAnimationFrame(grow);
    const check=()=>{const bad=Number.isNaN(I.pence(p.value));p.setAttribute('aria-invalid',bad);e.hidden=!bad};
    d.oninput=()=>{it.desc=d.value;grow();changed()};day.oninput=()=>{it.date=day.value;changed()};
    p.oninput=()=>{it.price=p.value;if(p.getAttribute('aria-invalid')==='true')check();changed()};p.onblur=check;check();
    p.onkeydown=k=>{if(k.key==='Enter'){k.preventDefault();addItem()}};
    x.onclick=()=>{const inv=cur,at=inv.items.indexOf(it);inv.items.splice(at,1);drawItems();changed();toast('Line item removed',()=>{if(cur!==inv)return;inv.items.splice(at,0,it);drawItems();changed()})};
    return r}));
  if(focus!=null)$('desc'+focus)?.focus();
}
function addItem(){cur.items.push({date:'',desc:'',price:''});drawItems(cur.items.length-1);changed()}
$('add').onclick=addItem;
for(const k of['number','date','client','address','vatRate'])$(k).addEventListener('input',()=>{cur[k]=$(k).value;changed()});
$('vatOn').onchange=()=>{cur.vatOn=$('vatOn').checked;changed()};

function refresh(){
  const t=I.totals(cur);
  $('sub').textContent=I.money(t.sub,true);$('vat').textContent=I.money(t.vat,true);$('total').textContent=I.money(t.total,true);
  for(const e of document.querySelectorAll('dl .v'))e.hidden=!cur.vatOn;
  const vb=cur.vatOn&&Number.isNaN(I.rate(cur.vatRate));$('vatErr').hidden=!vb;$('vatRate').setAttribute('aria-invalid',vb);$('vatRate').disabled=!cur.vatOn;
  const n=cur.number.trim(),same=n&&[...list].some(([id,v])=>id!==cur.id&&str(v.number).trim()===n);
  $('dup').hidden=!same&&!!n;$('dup').textContent=n?'Another saved invoice already uses number '+n+'.':'Give this invoice a number.';
  $('pages').replaceChildren(...I.layout(cur,biz,width).map(toSvg));
}
function toSvg(ops){
  const s=document.createElementNS(SVG,'svg');s.setAttribute('viewBox','0 0 '+I.W+' '+I.H);
  const add=(n,a,t)=>{const e=document.createElementNS(SVG,n);for(const k in a)e.setAttribute(k,a[k]);if(t!=null)e.textContent=t;s.append(e)};
  for(const o of ops){
    if(o.k==='r')add('rect',{x:o.x,y:o.y,width:o.w,height:o.h,fill:HEX[o.c]});
    if(o.k==='l')add('line',{x1:o.x1,x2:o.x2,y1:o.y,y2:o.y,stroke:HEX[o.c],'stroke-width':.75});
    if(o.k==='logo')add('path',{d:LOGO.join(''),fill:HEX.or,'fill-rule':'evenodd'});
    if(o.k==='t')add('text',{x:o.x,y:o.y,'font-family':o.f,'font-size':o.z,fill:HEX[o.c],style:'white-space:pre'},o.s);
  }
  return s;
}

// ---- PDF
function makePdf(){
  const d=new jspdf.jsPDF({unit:'pt',format:'a4',compress:true});
  for(const n in FONTS){d.addFileToVFS(n+'.ttf',FONTS[n].replace(/\s/g,''));d.addFont(n+'.ttf',n,'normal')}
  d.setProperties({title:'Invoice '+cur.number});
  I.layout(cur,biz,width).forEach((ops,i)=>{
    if(i)d.addPage();
    for(const o of ops){
      if(o.k==='l'){d.setDrawColor(...CMYK[o.c]);d.setLineWidth(.75);d.line(o.x1,o.y,o.x2,o.y);continue}
      if(o.k==='t'){d.setTextColor(...CMYK[o.c]);d.setFont(o.f,'normal');d.setFontSize(o.z);d.text(o.s,o.x,o.y);continue}
      d.setFillColor(...CMYK[o.c||'or']);
      if(o.k==='r')d.rect(o.x,o.y,o.w,o.h,'F');
      else for(const shape of LOGO){
        for(const[,c,a]of shape.matchAll(/([MCZ])([^MCZ]*)/g)){const v=a.trim().split(/\s+/).map(Number);if(c==='M')d.moveTo(...v);else if(c==='C')d.curveTo(...v);else d.close()}
        d.fillEvenOdd();
      }
    }
  });
  return d.output('blob');
}
$('pdf').onclick=async()=>{
  if(I.totals(cur).bad){say('Fix the amount marked in red before saving the PDF.',true);document.querySelector('[aria-invalid=true]')?.focus();return}
  if(!cur.number.trim()){say('Give this invoice a number before saving the PDF.',true);$('number').focus();return}
  if(!cur.client.trim()){say('Add who the invoice is for before saving the PDF.',true);$('client').focus();return}
  if(!dl){say(location.protocol==='file:'?'PDFs can’t be saved when this file is opened directly. Run “node server.js” in the project folder instead.':'PDFs can’t be saved from this view. Open the page in claude.ai on a computer.',true);return}
  const name=('JBT invoice '+cur.number+' - '+cur.client).replace(/[\\/:*?"<>|\x00-\x1f]+/g,' ').trim().slice(0,120)+'.pdf';
  try{const r=await dl.save({filename:name,data:makePdf()});say('PDF saved: '+(r?.path||name))}
  catch(e){if(e?.code==='declined')say('The PDF was not saved.');else if(e?.code==='rate_limited')say('A save is already waiting for your answer. Try again in a moment.',true);else say('The PDF could not be saved. Please try again.',true)}
};

// ---- saved invoices
const val=v=>{const m=/(\d{1,15})$/.exec(str(v.number).trim());return m?+m[1]:-1};
function drawList(){
  const q=$('q').value.trim().toLowerCase();
  const all=[...list].sort((a,b)=>val(b[1])-val(a[1])||str(b[1].date).localeCompare(str(a[1].date)));
  const hit=all.filter(([,v])=>!q||[v.number,v.client,I.ukDate(v.date),...(v.items||[]).map(i=>i.desc)].join(' ').toLowerCase().includes(q));
  $('saved').hidden=!all.length;$('count').textContent=q?hit.length+' of '+all.length:all.length+(all.length===1?' invoice':' invoices');
  $('list').replaceChildren(...hit.slice(0,200).map(([id,v])=>{
    const b=document.createElement('button'),h=document.createElement('b'),n=document.createElement('span'),t=document.createElement('span'),c=document.createElement('span'),inv=tidy(id,v);
    b.type='button';n.textContent=inv.number||'No number';t.textContent=I.money(I.totals(inv).total,true);c.textContent=inv.client||'No client yet';
    h.append(n,t);b.append(h,c);b.setAttribute('aria-current',id===cur?.id);b.onclick=()=>show(inv);return b}));
}
$('q').oninput=drawList;
$('new').onclick=()=>{show(blank(),true);say('');$('client').focus()};
$('copy').onclick=()=>{const c=clone(cur),b=blank();show({...c,id:b.id,number:b.number,date:b.date});changed();say('Copied to new invoice '+cur.number)};
$('remove').onclick=()=>{
  const inv=cur,was=list.get(inv.id);
  list.delete(inv.id);
  if(was)store('invoices/'+inv.id,null);
  openLatest();
  if(was)toast('Invoice '+inv.number+' deleted',()=>{list.set(inv.id,was);store('invoices/'+inv.id,was);show(tidy(inv.id,was))});
};
function openLatest(){const top=[...list].sort((a,b)=>val(b[1])-val(a[1]))[0];top?show(tidy(...top)):show(blank(),true)}

// ---- business details
$('bizf').replaceChildren(...BIZ.map(([k,l])=>{const e=document.createElement('label'),s=document.createElement('span'),i=document.createElement('input');s.textContent=l;i.id='biz-'+k;i.autocomplete='off';i.disabled=true;e.style.marginBottom='12px';e.append(s,i);
  i.oninput=()=>{biz={...biz,[k]:i.value};if(db&&bizReady)store('settings/business',biz,600);refresh()};return e}));
function drawBiz(){for(const[k]of BIZ){const i=$('biz-'+k);if(document.activeElement!==i)i.value=str(biz[k]);i.disabled=!bizReady}}

// ---- start
let kept=null;
function begin(){
  if(ready)return;ready=true;$('load').hidden=true;document.querySelector('main').hidden=false;$('new').disabled=false;
  if(kept?.cur){show(tidy(kept.cur.id,kept.cur),kept.fresh);if(!kept.fresh&&kept.dirty)changed()}else openLatest();
}
async function start(k){
  kept=k||null;
  await fontsReady.catch(()=>{});
  claude_('downloads').then(v=>dl=v);
  db=await claude_('db');
  if(!db){bizReady=true;drawBiz();begin();say(location.protocol==='file:'?'Invoices can’t be saved when this file is opened directly. Run “node server.js” in the project folder instead.':'Invoices can’t be saved in this view. Open the page in claude.ai while signed in.',true);return}
  const slow=setTimeout(()=>{if(!ready)$('load').textContent='Your saved invoices are taking a while to load. Check your internet connection and keep this page open.'},10000);
  const lost=()=>{clearTimeout(slow);if(ready)say('The connection to your saved invoices was lost. Reopen the page to carry on.',true);else $('load').textContent='Your saved invoices could not be loaded. Reopen the page to try again.'};
  db.doc('settings/business').onSnapshot(s=>{
    if(!queued.has('settings/business'))biz={...(s.data()||{})};
    if(!s.metadata.fromCache)bizReady=true;
    drawBiz();if(ready)refresh();
  },lost);
  db.collection('invoices').onSnapshot(s=>{
    if(s.metadata.fromCache&&!ready)return;
    const now=new Map(s.docs.map(d=>[d.id,d.data()]));
    for(const[p,v]of queued)if(p.startsWith('invoices/')){const id=p.slice(9);v?now.set(id,v):now.delete(id)}
    list=now;clearTimeout(slow);
    if(!ready)return begin();
    const v=list.get(cur.id);
    if(v&&!queued.has('invoices/'+cur.id)&&JSON.stringify(tidy(cur.id,v))!==JSON.stringify(cur)){const f=document.activeElement?.id;show(tidy(cur.id,v));if(f)$(f)?.focus()}
    else{if(fresh&&!v&&!cur.client&&cur.items.every(i=>!i.desc&&!i.price)){const n=I.nextNumber([...list.values()].map(x=>x.number));if(n!==cur.number){cur.number=n;$('number').value=n}}drawList();refresh()}
  },lost);
}
const claude_=async n=>{try{return await window.claude?.use(n)??null}catch{return null}};
const hot=window.claude?.hot;
hot?.snapshot?.(()=>({cur,fresh,dirty:!!cur&&queued.has('invoices/'+cur.id)}));
hot?.ready?hot.ready(start):start(hot?.data);
}
