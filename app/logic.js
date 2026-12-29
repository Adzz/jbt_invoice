// Sums, numbering and page layout. No page access here, so it can be tested alone.
(function(root){
// "£1,200.50" -> 120050 pence. Blank -> null. Anything unclear -> NaN.
function pence(s){
  s=String(s??'').trim().replace(/−/g,'-');
  if(!s)return null;
  const m=/^(-?)\s*£?\s*(-?)(\d+|\d{1,3}(?:,\d{3})+)?(?:\.(\d{0,2}))?$/.exec(s);
  if(!m||(!m[3]&&!m[4])||(m[1]&&m[2])||(m[3]||'').length>12)return NaN;
  const p=Number((m[3]||'0').replace(/,/g,''))*100+Number((m[4]||'').padEnd(2,'0'));
  return p&&(m[1]||m[2])?-p:p;
}
// "17.5" -> 1750 hundredths of a percent
function rate(s){const m=/^\s*(\d{1,3})(?:\.(\d{0,2}))?\s*%?\s*$/.exec(String(s??''));if(!m)return NaN;const r=Number(m[1])*100+Number((m[2]||'').padEnd(2,'0'));return r>10000?NaN:r}
function totals(inv){
  let sub=0,bad=false;
  for(const i of inv.items){const p=pence(i.price);if(Number.isNaN(p))bad=true;else sub+=p||0}
  const r=inv.vatOn?rate(inv.vatRate):0;if(Number.isNaN(r))bad=true;
  const x=sub*(r||0),vat=Math.sign(x)*Math.floor((Math.abs(x)+5000)/10000)||0; // half a penny rounds up
  return {sub,vat,total:sub+vat,bad};
}
function money(p,dec){const a=Math.abs(p),w=String(Math.floor(a/100)).replace(/\B(?=(\d{3})+$)/g,',');return (p<0?'-':'')+'£'+w+(dec?'.'+String(a%100).padStart(2,'0'):'')}
// One more than the highest number in use, keeping any prefix and leading zeros
function nextNumber(list){
  let best=null;
  for(const n of list){const m=/^(.*?)(\d{1,15})$/.exec(String(n).trim());if(m&&(!best||+m[2]>+best[2]))best=m}
  return best?best[1]+String(+best[2]+1).padStart(best[2].length,'0'):'1';
}
const ukDate=s=>/^\d{4}-\d\d-\d\d$/.test(s||'')?s.split('-').reverse().join('/'):'';
const W=595.276,H=841.89,DK='dk',OR='or',WH='wh';
// Lays the invoice out as drawing steps shared by the preview and the PDF.
// width(text, font, size) measures text.
function layout(inv,biz,width){
  const wrap=(s,f,z,w)=>{const out=[];for(const para of String(s||'').split('\n')){let l='';for(let word of para.split(/\s+/)){if(l&&width(l+' '+word,f,z)>w){out.push(l);l=''}
    while(width(word,f,z)>w&&word.length>1){let n=word.length-1;while(n>1&&width(word.slice(0,n),f,z)>w)n--;out.push(word.slice(0,n));word=word.slice(n)}
    l=l?l+' '+word:word}out.push(l)}return out};
  const fit=(s,f,z,w)=>{const k=width(s,f,z);return k>w?z*w/k:z};
  const rows=[];
  for(const i of inv.items){const p=pence(i.price);if(!i.desc.trim()&&!i.date&&p===null)continue;rows.push({d:ukDate(i.date),l:wrap(i.desc.trim(),'OS',8,170),p})}
  const T=totals(inv),dec=[...rows.map(r=>r.p||0),T.vat].some(p=>p%100);
  const pages=[];let cur=null,y;
  const BOT=462;
  const open=()=>{cur=[];pages.push(cur);y=253.5;frame(cur)};
  const text=(o,s,x,y,f,z,c,al,max)=>{s=String(s??'');if(!s)return;if(max)z=fit(s,f,z,max);const w=al?width(s,f,z):0;o.push({k:'t',s,x:al==='R'?x-w:al==='C'?x-w/2:x,y,f,z,c})};
  function frame(o){
    o.push({k:'r',x:0,y:0,w:210.1,h:H,c:DK});
    for(const[a,b,yy,c]of[[34,421.7,59.5,OR],[236.2,562.1,230.6,DK],[236.2,562.1,732.3,OR]])o.push({k:'l',x1:a,x2:b,y:yy,c});
    o.push({k:'logo'});
    text(o,'INVOICE',31.5,111.6,'LG',54,WH);
    text(o,'Invoice for:',391.2,78.7,'LI',18,DK,'C');
    text(o,inv.client,391.2,116.6,'LG',32,OR,'C',320);
    const ad=String(inv.address||'').split('\n').map(s=>s.trim()).filter(Boolean),az=ad.length>4?Math.max(6,14.5*4/ad.length):14.5;
    ad.forEach((s,i)=>text(o,s,391.2,137+i*az*1.14,'LG',az,DK,'C',320));
    const side=(l,yy,v,y2)=>{text(o,l,32.7,yy,'OS',11.7,WH);if(v)text(o,v,32.7,y2,'OB',11,WH,null,168)};
    side('INVOICE NO.',216,inv.number,232);side('DATE',272,ukDate(inv.date),288);side('PAYABLE TO',327.5);
    side('ACCOUNT NAME',350.3,biz.account,367);side('ACCOUNT NO',394.5,biz.accountNo,409.6);side('SORT CODE',434,biz.sort,450.5);
    if(biz.vatNo)side('VAT NO',475,biz.vatNo,491.5);
    text(o,'DATE',236.2,220.2,'LG',20,DK);text(o,'DESCRIPTION',310.5,220.2,'LG',20,DK);text(o,'PRICE',551.8,220.2,'LG',20,DK,'R');
    text(o,'THANK YOU FOR YOUR BUSINESS',236.2,698.9,'LG',20,OR);text(o,biz.signoff,236.2,717.4,'LG',14.5,DK,null,320);
    text(o,biz.company,236.2,765.4,'LG',12,OR,null,115);text(o,biz.addr1,236.2,779.7,'LG',12,DK,null,117);text(o,biz.addr2,236.2,794,'LG',12,DK,null,117);
    text(o,biz.phone,359.7,779.7,'LG',12,DK,null,102);text(o,biz.email,359.7,794,'LG',12,DK,null,102);text(o,biz.web,468,794,'LG',12,DK,null,98);
  }
  open();
  for(const r of rows){
    let first=true,rest=r.l.slice();
    if(y>253.5&&y+(Math.min(rest.length,18)-1)*11>BOT)open();
    while(rest.length){
      const n=Math.max(1,Math.floor((BOT-y)/11)+1),part=rest.splice(0,n);
      if(first){text(cur,r.d,236.2,y,'OS',8,DK);if(r.p!==null)text(cur,Number.isNaN(r.p)?'?':money(r.p,dec),551.8,y,'OS',8,DK,'R',68);first=false}
      part.forEach((s,i)=>text(cur,s,310.5,y+i*11,'OS',8,DK));
      y+=part.length*11+8;
      if(rest.length)open();
    }
  }
  const last=cur;last.push({k:'l',x1:236.2,x2:562.1,y:471.7,c:OR});
  if(inv.vatOn){
    text(last,'Sub total',382.5,491.7,'OI',8,DK);text(last,money(T.sub,dec),551.8,491.7,'OI',8,DK,'R');
    text(last,'Vat '+String(inv.vatRate).replace(/[%\s]/g,'')+'%',382.5,506.5,'OI',8,DK);text(last,money(T.vat,dec),551.8,506.5,'OI',8,DK,'R');
  }
  last.push({k:'l',x1:363.8,x2:562.1,y:520.3,c:OR});
  text(last,'TOTAL',382.5,547.3,'LG',20,DK);text(last,money(T.total,dec),551.8,547.3,'LG',20,DK,'R',110);
  if(pages.length>1)pages.forEach((p,i)=>text(p,'Page '+(i+1)+' of '+pages.length+(i<pages.length-1?', continued on the next page':''),562.1,i<pages.length-1?491.7:570,'OI',8,DK,'R'));
  return pages;
}
root.Invoice={pence,rate,totals,money,nextNumber,ukDate,layout,W,H};
})(typeof window==='undefined'?globalThis:window);
