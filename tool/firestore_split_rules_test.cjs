const fs = require('node:fs');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { doc, setDoc, updateDoc, getDoc, runTransaction, deleteField } = require('firebase/firestore');
const items = [{name:'Tamal', unitPrice:6, quantity:2, subtotal:12}];
const signature = JSON.stringify([['0:0','Tamal',600],['0:1','Tamal',600]]);
const initial = () => ({version:2, signature, revision:0, groups:{'1':{id:1,units:[],paid:false,cents:0},'2':{id:2,units:[],paid:false,cents:0}}, assignments:{},action:{},paidCents:0,pendingCents:1200,hasPaid:false,completed:false});
function finalize(s, action) {
  s.action = action;
  s.revision++;
  s.completed = s.pendingCents === 0 && s.paidCents === 1200 && s.hasPaid;
  return s;
}
function move(b, id, to) {
  const s = structuredClone(b), from = s.assignments[id] || 0;
  if(from) {s.groups[from].units = s.groups[from].units.filter(u => u!==id);s.groups[from].cents -= 600;}
  else s.pendingCents -= 600;
  if(to) {s.groups[to].units.push(id);s.groups[to].cents += 600;s.assignments[id]=to;}
  else {delete s.assignments[id];s.pendingCents += 600;}
  const [line, unit]=id.split(':').map(Number);
  return finalize(s,{type:'move',id,line,unit,from,to});
}
function add(b) {
  const s=structuredClone(b), group=Object.keys(s.groups).length+1;
  s.groups[group]={id:group,units:[],paid:false,cents:0};
  return finalize(s,{type:'add',group});
}
function pay(b, group) {
  const s=structuredClone(b), g=s.groups[group];
  g.paid=true;g.paidBy='Mesero';g.paidAt='2026-12-22T22:00:00Z';
  s.paidCents+=g.cents;s.hasPaid=true;
  return finalize(s,{type:'pay',group});
}
async function main() {
  const env=await initializeTestEnvironment({projectId:'demo-cesarin-split',firestore:{rules:fs.readFileSync('firebase/firestore.rules','utf8')}});
  const seed=async(id,data={status:'open',items,total:12})=>env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'orders',id),data));
  try {
    await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'users','waiter'),{status:'approved',role:'waiter'}));
    const db=env.authenticatedContext('waiter').firestore(), ref=id=>doc(db,'orders',id);
    const write=(id,s)=>{console.log('Write '+id+' revision '+s.revision+' '+s.action.type);return updateDoc(ref(id),{splitPayment:s});};
    await seed('legitimate');
    let a=initial(); a=add(a); await assertSucceeds(write('legitimate',a));
    a=move(a,'0:0',1); await assertSucceeds(write('legitimate',a));
    a=move(a,'0:0',2); await assertSucceeds(write('legitimate',a));
    a=move(a,'0:0',0); await assertSucceeds(write('legitimate',a));
    a=move(a,'0:0',1); await assertSucceeds(write('legitimate',a));
    a=pay(a,1); await assertSucceeds(write('legitimate',a));
    await assertFails(updateDoc(ref('legitimate'),{status:'closed',paymentMethod:'Efectivo'}));
    await assertFails(updateDoc(ref('legitimate'),{items:[],total:0}));
    await assertFails(write('legitimate',move(a,'0:0',2)));
    await assertFails(write('legitimate',pay(a,1)));
    await assertFails(updateDoc(ref('legitimate'),{splitPayment:deleteField()}));
    a=move(a,'0:1',2); await assertSucceeds(write('legitimate',a));
    a=pay(a,2); await assertSucceeds(write('legitimate',a));
    await assertSucceeds(updateDoc(ref('legitimate'),{status:'closed',paymentMethod:'Por grupos'}));
    console.log('PASS: añadir grupos, mover, devolver, cobrar parcialmente, bloquear y cerrar.');
    await seed('discard');await assertSucceeds(write('discard',move(initial(),'0:0',1)));
    await assertSucceeds(updateDoc(ref('discard'),{splitPayment:deleteField()}));
    console.log('PASS: descartar división sin pagos.');
    await seed('race');
    let firstRead; const readBarrier=new Promise(resolve=>{firstRead=resolve;});
    let release;const continueFirst=new Promise(resolve=>{release=resolve;});
    let attempts=0;
    const first=runTransaction(db,async tx=>{const snap=await tx.get(ref('race'));attempts++;if(attempts===1){firstRead();await continueFirst;}if(snap.data().splitPayment)throw Error('Cambió la división');tx.update(ref('race'),{splitPayment:move(initial(),'0:0',1)});});
    await readBarrier;await assertSucceeds(write('race',move(initial(),'0:1',1)));release();
    let conflictDetected=false;
    try{await first;}catch(e){if(e.message.includes('Cambió la división')||e.code==='permission-denied') conflictDetected=true;else throw e;}
    if(!conflictDetected)throw Error('No se detectó conflicto');
    const current=(await getDoc(ref('race'))).data().splitPayment;
    if(current.revision!==1||current.groups['1'].units.join(',')!=='0:1')throw Error('Se sobrescribió asignación');
    console.log('PASS: concurrencia.');
    const forgedAmount=move(initial(),'0:0',1);forgedAmount.groups['1'].cents=1200;
    const duplicate=move(initial(),'0:0',1);duplicate.groups['2'].units=['0:0'];duplicate.groups['2'].cents=600;
    const unknown=move(initial(),'9:9',1);
    const inflated=pay(initial(),1);inflated.paidCents=1200;inflated.pendingCents=0;inflated.completed=true;
    const invalidCases=[['empty_paid',pay(initial(),1)],['duplicate_unit',duplicate],['unknown_unit',unknown],['forged_amount',forgedAmount],['fabricated_total',inflated]];
    for(const [id,payload] of invalidCases){await seed(id);await assertFails(write(id,payload));console.log('PASS: rechazado '+id);}
    await seed('later');const one=move(initial(),'0:0',1);await assertSucceeds(write('later',one));
    const manipulated=pay(one,1);manipulated.paidCents=1200;manipulated.pendingCents=0;manipulated.completed=true;
    await assertFails(write('later',manipulated));
    const wrong=move(one,'0:0',2);wrong.assignments['0:0']=1;await assertFails(write('later',wrong));
    await assertFails(updateDoc(ref('later'),{status:'closed',paymentMethod:'Por grupos'}));
    const unauthorized=env.authenticatedContext('unapproved').firestore();await seed('unauthorized');
    await assertFails(updateDoc(doc(unauthorized,'orders','unauthorized'),{splitPayment:move(initial(),'0:0',1)}));
    console.log('PASS: importes alterados posteriores, cierre anticipado y usuario sin permiso.');
  } finally {await env.cleanup();}
}
main().catch(e=>{console.error(e);process.exitCode=1;});
