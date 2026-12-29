require('../app/logic.js');const I=globalThis.Invoice,a=require('assert');
for(const[s,v]of[['400',40000],['£1,250.50',125050],['1,50',NaN],['0.1',10],['.5',50],['-£50',-5000],['£-50',-5000],['',null],['abc',NaN],['1.234',NaN],['12,345,678.9',1234567890],['-',NaN],['.',NaN],['0',0],['1,2345',NaN]])a(Object.is(I.pence(s),v),s+' '+I.pence(s));
const t=(ps,on=true,r='20')=>I.totals({vatOn:on,vatRate:r,items:ps.map(price=>({price}))});
a.deepEqual(t(['1300','780']),{sub:208000,vat:41600,total:249600,bad:false});a.equal(t(['400']).total,48000);
a.equal(t(['0.10','0.20']).sub,30);a.equal(t(['0.13']).vat,3);a.equal(t(['1.10'],true,'17.5').vat,19);a.equal(t(['100','-25.5']).total,8940);a.equal(t(['99'],false).total,9900);a(t(['x']).bad);
// against integer arithmetic
for(let i=0;i<2e4;i++){const p=[...Array(1+i%9)].map(()=>Math.floor(Math.random()*5e6));const s=p.reduce((x,y)=>x+y,0),v=Number((BigInt(s)*2000n+5000n)/10000n);const r=t(p.map(x=>I.money(x,true)));a.equal(r.sub,s);a.equal(r.vat,v);a.equal(r.total,s+v)}
a.equal(I.nextNumber(['359','360','12']),'361');a.equal(I.nextNumber(['INV-009']),'INV-010');a.equal(I.nextNumber([]),'1');a.equal(I.nextNumber(['999','x']),'1000');
console.log('unit ok');
