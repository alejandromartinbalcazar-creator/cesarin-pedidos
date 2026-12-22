const fs = require('node:fs');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { doc, setDoc, updateDoc, getDoc, runTransaction } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({ projectId: 'demo-cesarin-split', firestore: { rules: fs.readFileSync('firebase/firestore.rules', 'utf8') } });
  const items = [{name:'Tamal', unitPrice:6, quantity:2, subtotal:12}];
  const signature = JSON.stringify([['0:0','Tamal',600],['0:1','Tamal',600]]);
  const split = (revision, groups, paidCents, pendingCents, hasPaid, completed) => ({version:1, signature, revision, groups, paidCents, pendingCents, hasPaid, completed});
  const order = {status:'open', items, total:12};
  const group = (id, units, paid=false) => ({id, units, paid});
  const seed = async (id, data=order) => env.withSecurityRulesDisabled(async ctx => setDoc(doc(ctx.firestore(), 'orders', id), data));
  try {
    await env.withSecurityRulesDisabled(async ctx => setDoc(doc(ctx.firestore(), 'users', 'waiter'), {status:'approved', role:'waiter'}));
    const db = env.authenticatedContext('waiter').firestore();
    const ref = id => doc(db, 'orders', id);
    await seed('legitimate');
    await assertSucceeds(updateDoc(ref('legitimate'), {splitPayment:split(1,[group(1,['0:0']),group(2,[])],0,600,false,false)}));
    await assertSucceeds(updateDoc(ref('legitimate'), {splitPayment:split(2,[group(1,['0:0'],true),group(2,[])],600,600,true,false)}));
    await assertFails(updateDoc(ref('legitimate'), {status:'closed', paymentMethod:'Efectivo'}));
    await assertFails(updateDoc(ref('legitimate'), {items:[],total:0}));
    await assertFails(updateDoc(ref('legitimate'), {splitPayment:split(3,[group(1,[],false),group(2,[])],0,1200,false,false)}));
    await assertSucceeds(updateDoc(ref('legitimate'), {splitPayment:split(3,[group(1,['0:0'],true),group(2,['0:1'])],600,0,true,false)}));
    await assertSucceeds(updateDoc(ref('legitimate'), {splitPayment:split(4,[group(1,['0:0'],true),group(2,['0:1'],true)],1200,0,true,true)}));
    await assertSucceeds(updateDoc(ref('legitimate'), {status:'closed',paymentMethod:'Por grupos'}));
    console.log('PASS: cobro parcial, asignación, bloqueo y cierre.');
    await seed('race');
    let firstRead; const readBarrier = new Promise(resolve => { firstRead = resolve; });
    let release; const continueFirst = new Promise(resolve => { release = resolve; });
    let attempts = 0;
    const first = runTransaction(db, async tx => { const snap = await tx.get(ref('race')); attempts++; if(attempts===1){firstRead(); await continueFirst;} if(snap.data().splitPayment) throw Error('Cambió la división'); tx.update(ref('race'), {splitPayment:split(1,[group(1,['0:0']),group(2,[])],0,600,false,false)}); });
    await readBarrier;
    await assertSucceeds(updateDoc(ref('race'), {splitPayment:split(1,[group(1,['0:1']),group(2,[])],0,600,false,false)}));
    release();
    let conflictDetected = false;
    try { await first; } catch (e) { if (e.message.includes('Cambió la división') || e.code === 'permission-denied') conflictDetected = true; else throw e; }
    if (!conflictDetected) throw Error('No se detectó el conflicto entre dispositivos');
    const current = (await getDoc(ref('race'))).data();
    if(current.splitPayment.revision !== 1 || current.splitPayment.groups[0].units.length !== 1 || current.splitPayment.groups[0].units[0] !== '0:1') throw Error('La concurrencia sobrescribió la asignación');
    console.log('PASS: conflicto de transacciones no sobrescribe otro cobro.');
    const invalidCases = [
      ['empty_paid', split(1,[group(1,[],true)],1200,0,true,true)],
      ['duplicate_unit', split(1,[group(1,['0:0']),group(2,['0:0'])],0,0,false,false)],
      ['unknown_unit', split(1,[group(1,['9:9'])],0,600,false,false)],
      ['forged_amount', split(1,[group(1,['0:0'],true)],1200,0,true,true)],
    ];
    const failures = [];
    for (const [id, payload] of invalidCases) {
      await seed(id);
      try {
        await updateDoc(ref(id), {splitPayment: payload});
        failures.push(id);
        console.error('FAIL: reglas aceptaron ' + id);
      } catch (e) {
        if (e.code !== 'permission-denied') throw e;
        console.log('PASS: reglas rechazaron ' + id);
      }
    }
    if (failures.length) throw Error('Registros inválidos aceptados: ' + failures.join(', '));
  } finally { await env.cleanup(); }
}
main().catch(e => { console.error(e); process.exitCode=1; });
