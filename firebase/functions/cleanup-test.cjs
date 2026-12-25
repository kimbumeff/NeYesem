'use strict';
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {setTimeout: wait} = require('node:timers/promises');
assert.equal(process.env.GCLOUD_PROJECT, 'demo-neyesem-qa');
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, '127.0.0.1:19109');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:18108');
const {eraseDeletedAccountUsage} = require('./index');
const {getFirestore} = require('firebase-admin/firestore');
const {getAuth} = require('firebase-admin/auth');
async function run() {
  const db = getFirestore();
  const auth = getAuth();
  const uid = randomUUID();
  await auth.createUser({uid});
  const own = db.collection('users').doc(uid);
  const other = db.collection('users').doc(randomUUID()).collection('usage').doc('2026-12');
  const prefs = own.collection('settings').doc('preferences');
  const usage = own.collection('usage');
  const batch = db.batch();
  batch.set(other,{chef:2});
  batch.set(prefs,{defaultServings:3});
  for (let i=0;i<401;i++) batch.set(usage.doc(String(1990+Math.floor(i/12))+'-'+String(1+i%12).padStart(2,'0')),{chef:1});
  await batch.commit();
  assert.equal((await usage.get()).size,401);
  await auth.deleteUser(uid);
  for(let i=0;i<50;i++) {
    if ((await usage.limit(1).get()).empty) break;
    await wait(500);
  }
  assert.equal((await usage.get()).size,0);
  console.log('PASS Auth delete event removed all 401 test counters');
  await eraseDeletedAccountUsage.run({uid},{});
  assert.equal((await other.get()).get('chef'),2);
  assert.equal((await prefs.get()).get('defaultServings'),3);
  console.log('PASS replay, other user and unrelated document preserved');
}
run().then(()=>process.exit(0)).catch(e=>{console.error('STOP',e.name,e.code,e.message.slice(0,140));process.exit(1)});
