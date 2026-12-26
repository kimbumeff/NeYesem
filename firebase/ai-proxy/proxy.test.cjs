'use strict';
const {test,before,after}=require('node:test');
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');
const {prepare,execute,premiumActive,usable,foodConflict}=require('./proxy');
assert.equal(process.env.GCLOUD_PROJECT,'demo-neyesem-qa');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:18108');
const {initializeApp,deleteApp}=require('firebase-admin/app');
const {getFirestore}=require('firebase-admin/firestore');
const app=initializeApp({projectId:'demo-neyesem-qa'});
const db=getFirestore();
const uid=randomUUID(), jpg=Buffer.from([255,216,255,224,1,2,3,4,5,6,7,8,255,217]).toString('base64');
const auth={uid,token:{adultVerified:true}};
const make=(feature='chefChat')=>({auth,app:{appId:'test'},data:{requestID:randomUUID(),expectedUID:uid,consent:'openai-v1',feature,language:'tr',text:'domates',images:['dishAnalysis','photoScan','receiptScan'].includes(feature)?[jpg]:[]}});
const getUser=async uid=>({uid,customClaims:{adultVerified:true}});
const opts={db,key:'unit-test',cap:1000,environment:'Sandbox',enabled:true,perMinute:100,perDay:200,budgetMicros:10000,perRequestMicros:2,getUser,send:async()=>{throw Error('offline')}};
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
  missingID:r=>delete r.data.requestID, anonymous:r=>delete r.auth, 'no app check':r=>delete r.app, minor:r=>r.auth={uid,token:{}},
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
 await assert.rejects(execute(make(),{...opts,cap:3}),{code:'unavailable'});
});

const response=body=>async()=>({ok:true,json:async()=>({choices:[{finish_reason:'stop',message:{content:JSON.stringify(body)}}]})});
const success=response({reply:'Karıştır.'});
function account(id=randomUUID(),feature='chefChat') {
 const r=make(feature);
 r.auth={uid:id,token:{adultVerified:true}};
 r.data.expectedUID=id;
 return r;
}
const month=()=>new Date().toISOString().slice(0,7);
const usage=id=>db.collection('users').doc(id).collection('usage').doc('server-'+month());
const total=()=>db.collection('serverUsage').doc(month());

test('a provider error, empty or malformed reply never uses a personal allowance',async()=>{
 const id=randomUUID();
 const before=(await total().get()).get('reservedMicros');
 for(const send of [opts.send,response({reply:'   '}),response({reply:4}),response({reply:'ok',unknown:true})]){
  await assert.rejects(execute(account(id),{...opts,send}),{code:'unavailable'});
 }
 const data=(await usage(id).get()).data();
 assert.equal(data.chefChat,undefined);
 assert.deepEqual(data.pending,{});
 assert.equal((await total().get()).get('reservedMicros'),before+8);
 assert.equal(data.daily,4);
});
test('one shared image use available to three simultaneous devices',async()=>{
 const id=randomUUID();
 await usage(id).set({photoScan:2,dishAnalysis:1,receiptScan:1});
 let sends=0;
 const scan={items:[{name:'Elma',normalizedName:'elma',quantity:1,unit:'adet',brand:null,category:'sebze_meyve',confidence:1}]};
 const dish={dishName:'Elma',portion:'1',estimatedGrams:110,kcal:50,protein:1,carbs:12,fat:0,fiber:1,confidence:1,tips:[],mainIngredients:['elma']};
 const jobs=['dishAnalysis','photoScan','receiptScan'].map(f=>execute(account(id,f),{...opts,send:async()=>{
   sends++;return response(f==='dishAnalysis'?dish:scan)();
 }}));
 const results=await Promise.allSettled(jobs);
 assert.equal(results.filter(x=>x.status==='fulfilled').length,1);
 assert.equal(results.filter(x=>x.reason?.code==='resource-exhausted').length,2);
 assert.equal(sends,1);
});
test('same logical request id can reach provider only once',async()=>{
 const req=account();
 let sends=0;
 const send=async()=>{sends++;return success()};
 const both=await Promise.allSettled([execute(req,{...opts,send}),execute(req,{...opts,send})]);
 assert.equal(both.filter(r=>r.status==='fulfilled').length,1);
 req.data.requestID=req.data.requestID.toUpperCase();
 await assert.rejects(execute(req,{...opts,send}),{code:'already-exists'});
 assert.equal(sends,1);
});
test('only fresh matching server-issued Premium grants count',()=>{
 const now=Date.now();
 const grant={bundle:'com.neyesem.app',uid,verifiedAt:now,validUntil:now+10000,product:'com.neyesem.premium.yearly',
   environment:'Sandbox',state:'active',revoked:false};
 const active=(delta,env='Sandbox')=>premiumActive({uid,customClaims:{appleSubscription:{...grant,...delta}}},env,now);
 assert(active({}));
 assert(active({product:'com.neyesem.premium.monthly',state:'grace'}));
 assert(!active({},'Production'));
 for(const patch of [{uid:'other'},{bundle:'other'},{product:'other'},{state:'refunded'},{revoked:true},{validUntil:now},
   {verifiedAt:now-300000},{verifiedAt:now+1},{validUntil:'tomorrow'}])assert(!active(patch));
});
test('client premium flag, legacy marker and stale token cannot override server denial',async()=>{
 const r=account();
 await usage(r.auth.uid).set({chefChat:10});
 r.auth.token.premium=true;r.data.premium=true;
 const getUser=async id=>({uid:id,customClaims:{adultVerified:true,premiumUntilMs:Date.now()+100000}});
 await assert.rejects(execute(r,{...opts,getUser,send:success}),{code:'resource-exhausted'});
 const trusted=async id=>({uid:id,customClaims:{adultVerified:true,appleSubscription:{uid:id,environment:'Sandbox',state:'active',revoked:false,
  bundle:'com.neyesem.app',product:'com.neyesem.premium.monthly',verifiedAt:Date.now(),validUntil:Date.now()+60000}}});
 assert.equal((await execute(r,{...opts,getUser:trusted,send:success})).result,'Karıştır.');
});
test('off, unpriced, missing or exhausted global limits block without provider traffic',async()=>{
 const spent=(await total().get()).get('reservedMicros');
 let sends=0;
 for(const patch of [{enabled:false},{environment:''},{budgetMicros:spent+1},{perRequestMicros:0},{perDay:NaN},{perMinute:0},{cap:-1}]){
  await assert.rejects(execute(account(),{...opts,...patch,send:async()=>{sends++;return success()}}),{code:'unavailable'});
 }
 assert.equal(sends,0);
});
test('rate and daily limits include failed attempts, with UTC rollover',async()=>{
 const id=randomUUID();
 await assert.rejects(execute(account(id),opts),{code:'unavailable'});
 for(const patch of [{perMinute:1},{perDay:1}]) await assert.rejects(execute(account(id),{...opts,...patch,send:success}),{code:'unavailable'});
 await usage(id).set({day:'2000-01-01',minute:'2000-01-01T00:01'},{merge:true});
 await execute(account(id),{...opts,perDay:1,perMinute:1,send:success});
});
test('expired reservation releases a slot and never restores a deleted counter',async()=>{
 const id=randomUUID();
 await usage(id).set({chefChat:9,pending:{abandoned:{feature:'chefChat',until:1}}});
 await execute(account(id),{...opts,send:success});
 assert.equal((await usage(id).get()).get('chefChat'),10);
 const other=randomUUID();
 const send=async()=>{await usage(other).delete();return success()};
 await assert.rejects(execute(account(other),{...opts,send}),{code:'unavailable'});
 assert(!(await usage(other).get()).exists);
});
test('all seven tasks reject an empty result object',()=>{
 for(const f of ['chef','chefChat','recipeImport','mealPlan','dishAnalysis','receiptScan','photoScan'])assert(!usable(f,{}));
});

test('all 14 restrictions checked against Turkish and English output',()=>{
 const pairs={sut:['süt','milk'],yumurta:['yumurta','egg'],gluten:['bugday','wheat'],kuruyemis:['badem','almonds'],
   balik:['somon','salmon'],kabuklu:['karides','shrimp'],soya:['soya','soy sauce'],susam:['tahinli sos','sesame'],
   yerfistigi:['yer fıstığı','peanuts'],kereviz:['kereviz','celery'],hardal:['hardal','mustard'],
   sulfit:['sirke','sulfites'],acibakla:['acı bakla','lupin'],yumusakca:['midye','mussels']};
 assert.equal(Object.keys(pairs).length,14);
 for(const [group,tokens] of Object.entries(pairs)) for(const token of tokens) {
   assert(foodConflict({steps:[{instruction:'Sos: '+token}]},[group]),group+' '+token);
 }
 assert(!foodConflict({reply:'Chop the eggplant.'},['yumurta']));
});
test('unsafe or conflicting answers never reach user and do not debit personal usage',async()=>{
 const id=randomUUID();
 for(const reply of ['Üzerine TAHİN ekle.','100% safe','Çiğ tavuk','Bozulmuş','eat raw chicken']){
  const req=account(id);req.data.allergens=['susam'];
  assert(!JSON.stringify(prepare(req).body).includes('susam'));
  await assert.rejects(execute(req,{...opts,send:response({reply})}),e=>e.code==='failed-precondition'&&e.details.reason==='food_safety');
 }
 const counter=(await usage(id).get()).data();
 assert(!counter.chefChat && !JSON.stringify(counter).includes('susam'));
 assert.deepEqual(counter.pending,{});
});
test('malformed restriction identifiers do not reach a provider',()=>{
 const req=account(); req.data.allergens=['unknown'];
 assert.throws(()=>prepare(req),{code:'invalid-argument'});
});

test('every catalog entry has aligned translations and respects tagged dietary restrictions',()=>{
 const recipes=require('../../Packages/NeYesemCore/Sources/NeYesemCore/Resources/recipes.json');
 const en=require('../../Packages/NeYesemCore/Sources/NeYesemCore/Resources/content_en.json').recipes;
 assert(recipes.length>=400);
 for(const item of recipes) {
   const translation=en[item.id];
   assert.equal(translation.source,item.title);
   assert.equal(translation.steps.length,item.steps.length);
   const avoid=item.dietaryTags.includes('vegan')?['sut','yumurta','balik','kabuklu']:
     item.dietaryTags.includes('vejetaryen')?['balik','kabuklu']:[];
   if(['mayali-pogaca','tuzlu-kurabiye'].includes(item.id)) avoid.push('susam');
   if(avoid.length) assert(!foodConflict([item.title,item.summary,item.steps,translation],avoid),item.id);
 }
 assert(foodConflict({reply:'Yumurtasız taban yap. Üzerine yumurta ekle.'},['yumurta']));
 assert(foodConflict({reply:'Sütsüz seçeneğe süt ekle.'},['sut']));
 assert(!foodConflict({reply:'Pirinç unlu süt ve rice flour'},['gluten']));
 assert(foodConflict({reply:'Rice flour, then add flour.'},['gluten']));
});
test('two different accounts cannot both spend the final global budget slot',async()=>{
 const spent=(await total().get()).get('reservedMicros');
 let calls=0;
 const config={...opts,budgetMicros:spent+opts.perRequestMicros,send:async()=>{calls++;return success()}};
 const result=await Promise.allSettled([execute(account(),config),execute(account(),config)]);
 assert.equal(calls,1);
 assert.equal(result.filter(x=>x.status==='fulfilled').length,1);
 assert.equal(result.filter(x=>x.reason?.code==='unavailable').length,1);
});

const food={name:'Pirinç',normalizedName:'pirinç',quantity:100,unit:'gram',source:'inventory'};
const step={order:1,instruction:'Pişir.',timerSeconds:60};
const sample={title:'Pilav',description:'Pilav',category:'ana_yemek',servings:2,cookingTimeMinutes:15,
  difficulty:'easy',ingredients:[food],steps:[step],missingIngredients:[],warnings:[]};
for(const feature of ['chef','recipeImport']){
 test(feature+' enforces client portion, time, quantity and collection bounds',()=>{
  for(const patch of [{},{servings:12,cookingTimeMinutes:300},{steps:[{...step,timerSeconds:14400}]},
    {ingredients:[{...food,quantity:null,unit:null}]}]) assert(usable(feature,{...sample,...patch}));
  for(const patch of [{servings:0},{servings:13},{cookingTimeMinutes:4},{cookingTimeMinutes:301},
    {steps:Array(21).fill(step)},{ingredients:Array(31).fill(food)},
    ...[0,-2,14401].map(timerSeconds=>({steps:[{...step,timerSeconds}]})),
    ...[0,-1,100001,0.1].map(quantity=>({ingredients:[{...food,quantity,unit:null}]}))])
    assert(!usable(feature,{...sample,...patch}));
 });
}
test('rejected amounts and durations do not spend chef credits',async()=>{
 const id=randomUUID();
 for(const patch of [{servings:13},{ingredients:[{...food,quantity:-1}]},{steps:[{...step,timerSeconds:14401}]}]){
  await assert.rejects(execute(account(id,'chef'),{...opts,send:response({...sample,...patch})}),{code:'unavailable'});
 }
 assert.equal((await usage(id).get()).get('chef'),undefined);
 await execute(account(id,'chef'),{...opts,send:response(sample)});
 assert.equal((await usage(id).get()).get('chef'),1);
});
for(const status of [429,500,503,'timeout']) test('one attempt and no personal debit on '+status,async()=>{
 const id=randomUUID(),r=account(id);
 let calls=0;
 const send=async(_,init)=>{
  calls++;
  if(!init.signal) throw Error('missing signal');
  if(status==='timeout') throw new DOMException('Timeout','TimeoutError');
  return {ok:false,status};
 };
 await assert.rejects(execute(r,{...opts,send}),{code:'unavailable'});
 await assert.rejects(execute(r,{...opts,send}),{code:'already-exists'});
 assert.equal(calls,1);
 const data=(await usage(id).get()).data();
 assert.equal(data.chefChat,undefined);
 assert.deepEqual(data.pending,{});
});
