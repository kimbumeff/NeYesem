'use strict';
const {test,before,after}=require('node:test');
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');
const {prepare,execute}=require('./proxy');
assert.equal(process.env.GCLOUD_PROJECT,'demo-neyesem-qa');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:18108');
const {initializeApp,deleteApp}=require('firebase-admin/app');
const {getFirestore}=require('firebase-admin/firestore');
const app=initializeApp({projectId:'demo-neyesem-qa'});
const db=getFirestore();
const uid=randomUUID(), jpg=Buffer.from([255,216,255,224,1,2,3,4,5,6,7,8,255,217]).toString('base64');
const auth={uid,token:{adultVerified:true}};
const make=(feature='chefChat')=>({auth,app:{appId:'test'},data:{expectedUID:uid,consent:'openai-v1',feature,language:'tr',text:'domates',images:['dishAnalysis','photoScan','receiptScan'].includes(feature)?[jpg]:[]}});
const getUser=async uid=>({uid,customClaims:{adultVerified:true}});
const opts={db,key:'unit-test',cap:100,getUser,send:async()=>{throw Error('offline')}};
after(async()=>{await deleteApp(app)});
for(const f of ['dishAnalysis','photoScan','receiptScan','chef','mealPlan','recipeImport','chefChat']){
 test(f+' schema and identity isolation',()=>{
  const payload=prepare(make(f)).body;
  assert.equal(payload.store,false);
  assert.equal(payload.response_format.json_schema.strict,true);
  assert.equal(payload.response_format.json_schema.name,f);
  assert(!JSON.stringify(payload).includes(uid));
 });
}
for(const [title,change] of Object.entries({
  anonymous:r=>delete r.auth, 'no app check':r=>delete r.app, minor:r=>r.auth={uid,token:{}},
  'changed account':r=>r.data.expectedUID=randomUUID(),
  'old consent':r=>r.data.consent='gemini', 'unknown feature':r=>r.data.feature='toString',
  'oversized input':r=>r.data.text='a'.repeat(32001), 'remote url':r=>r.data.images=['https://example.org/'],
  'invalid data':r=>{r.data.feature='photoScan';r.data.images=['not a jpeg']}
}))test(title,()=>{const r=make();change(r);assert.throws(()=>prepare(r))});
test('disabled, revoked age status and no global budget reject before any spend',async()=>{
 for(const overrides of [{getUser:async()=>getUser(randomUUID())},{getUser:async()=>({uid,disabled:true})},{getUser:async()=>({uid,customClaims:{}})},{cap:0},{key:''}]){
  await assert.rejects(execute(make(),{...opts,...overrides}));
 }
 assert((await db.collection('serverUsage').get()).empty);
});
test('provider response and error isolation',async()=>{
 const send=async()=>({ok:true,json:async()=>({choices:[{finish_reason:'stop',message:{content:'{"reply":"Tuz ekle."}'}}]})});
 assert.equal((await execute(make(),{...opts,send})).result,'Tuz ekle.');
 await assert.rejects(execute(make(),opts),e=>e.code==='unavailable'&&!e.message.includes('offline'));
 await assert.rejects(execute(make(),{...opts,send:async()=>({ok:false})}),{code:'unavailable'});
 await assert.rejects(execute(make(),{...opts,cap:3}),{code:'resource-exhausted'});
});
test('concurrent reservations share the five-image-feature allowance',async()=>{
 const p=await Promise.allSettled(Array.from({length:7},(_,i)=>execute(make(['photoScan','dishAnalysis','receiptScan'][i%3]),opts)));
 assert.equal(p.filter(x=>x.reason?.code==='unavailable').length,5);
 assert.equal(p.filter(x=>x.reason?.code==='resource-exhausted').length,2);
});
