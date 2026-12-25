import {readFileSync} from 'node:fs';
import {createPrivateKey, sign, createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const app='6800510968', request=JSON.parse(readFileSync('request.json'));
const report=(...parts)=>console.log('CHECK',...parts);
const b64=x=>Buffer.from(JSON.stringify(x)).toString('base64url');
const attr=x=>x.attributes, sha=x=>createHash('sha256').update(x).digest('hex');
let stage='configuration', key;
function auth(){
  const {ASC_KEY_ID:kid,ASC_ISSUER_ID:iss,P8}=process.env;
  if (!key) {
    key=createPrivateKey(P8.includes('BEGIN PRIVATE KEY')?P8:Buffer.from(P8,'base64'));
    delete process.env.P8;
  }
  const iat=Math.floor(Date.now()/1000)-5;
  const data=b64({alg:'ES256',kid,typ:'JWT'})+'.'+b64({iss,iat,exp:iat+180,aud:'appstoreconnect-v1'});
  return data+'.'+sign('sha256',Buffer.from(data),{key,dsaEncoding:'ieee-p1363'}).toString('base64url');
}
async function api(path,method='GET',data){
  assert(method==='GET'||(method==='POST'&&['appScreenshotSets','appScreenshots'].includes(path))||
    (['PATCH','DELETE'].includes(method)&&/^appScreenshots\/[a-zA-Z0-9-]+$/.test(path))||
    (method==='PATCH'&&/^appScreenshotSets\/[a-zA-Z0-9-]+\/relationships\/appScreenshots$/.test(path)));
  const u=new URL('https://api.appstoreconnect.apple.com/v1/'+path);
  assert.equal(u.origin,'https://api.appstoreconnect.apple.com');
  const response=await fetch(u,{method,redirect:'error',signal:AbortSignal.timeout(30000),
    headers:{Authorization:'Bearer '+auth(),'Content-Type':'application/json'},body:data?JSON.stringify({data}):undefined});
  if(response.status===204)return;
  const body=await response.json();
  if(!response.ok){
    report('HTTP',response.status,body.errors?.map(e=>e.code?.match(/^[A-Z_0-9.]+$/)?.[0]).join(','));
    throw Error();
  }
  assert(!body.links?.next);
  return body.data;
}
const one=xs=>{assert.equal(xs.length,1);return xs[0]};
async function main(){
  assert.equal(request.operation,'screenshots');
  stage='version';
  const v=one(await api('apps/'+app+'/appStoreVersions?filter[platform]=IOS&filter[versionString]=1.0'));
  const ver='appStoreVersions/'+v.id;
  report('editable', ['REJECTED','PREPARE_FOR_SUBMISSION','DEVELOPER_REJECTED','METADATA_REJECTED'].includes(attr(v).appStoreState),'copyright',!!attr(v).copyright);
  assert(['REJECTED','PREPARE_FOR_SUBMISSION','DEVELOPER_REJECTED','METADATA_REJECTED'].includes(attr(v).appStoreState));
  stage='build';
  const b=await api(ver+'/build?fields[builds]=version');
  const target=one(await api('builds?filter[app]='+app+'&filter[version]=130&filter[processingState]=VALID&filter[expired]=false'));
  report('build',attr(b||{})?.version||'empty', 'target',attr(target).version,'compliance-set',attr(target).usesNonExemptEncryption!=null);
  stage='locales';
  const locales=await api(ver+'/appStoreVersionLocalizations');
  report('locales',locales.map(l=>attr(l).locale).join(','));
  const loc=one(locales.filter(l=>attr(l).locale==='tr'));
  report('listing',...['description','promotionalText','keywords','supportUrl','marketingUrl'].map(k=>k+'='+(attr(loc)[k]?.length||0)));
  stage='sets';
  const sets=await api('appStoreVersionLocalizations/'+loc.id+'/appScreenshotSets');
  const media=[];
  for(const set of sets){
    const type=attr(set).screenshotDisplayType;
    const shots=await api('appScreenshotSets/'+set.id+'/appScreenshots');
    const first=shots[0]?.attributes;
    report(type,shots.length,first?.imageAsset?.width,first?.imageAsset?.height,first?.sourceFileChecksum?.length,first?.imageAsset?.templateUrl?.match(/^https:\/\/[a-z0-9.-]+\.mzstatic\.com\//)?.[0]?'cdn':'other');
    media.push({type,set,shots});
  }
  stage='info';
  const info=one(await api('apps/'+app+'/appInfos'));
  const iloc=one((await api('appInfos/'+info.id+'/appInfoLocalizations')).filter(x=>attr(x).locale==='tr'));
  report('info',...['name','subtitle','privacyPolicyUrl'].map(k=>k+'='+(attr(iloc)[k]?.length||0)));
  stage='notes';
  const detail=await api(ver+'/appStoreReviewDetail?fields[appStoreReviewDetails]=notes,demoAccountRequired,contactEmail,contactFirstName,contactLastName,contactPhone');
  report('notes',attr(detail).notes?.length,'contact', ['contactFirstName','contactLastName','contactPhone','contactEmail'].every(k=>!!attr(detail)[k]), 'demo',attr(detail).demoAccountRequired);
  stage='age';
  const age=await api('appInfos/'+info.id+'/ageRatingDeclaration');
  report('age',!!age&&Object.values(attr(age)).some(x=>x!=null));
  assert.equal(b.id,target.id);
  const old=JSON.parse(readFileSync('baseline.json')),copy=JSON.parse(readFileSync('listing.json'));
  for(const k of Object.keys(copy))
    assert.equal(attr(k==='notes'?detail:k==='subtitle'?iloc:loc)[k],copy[k]);
  const list=JSON.parse(readFileSync('media.json'));
  const sizes={APP_IPHONE_67:[1320,2868],APP_IPHONE_61:[1206,2622],APP_IPAD_PRO_3GEN_129:[2064,2752]};
  const complete=x=>attr(x).assetDeliveryState?.state==='COMPLETE';
  const checksum=x=>attr(x).sourceFileChecksum?.toLowerCase();
  for(const {type,shots} of media){
    for(const x of shots.filter(s=>attr(s).fileName?.startsWith('ny130-')).slice(0,1)){
      const a=attr(x);
      report('readback',type,complete(x),a.imageAsset?.width,a.imageAsset?.height,checksum(x)?.match(/^[0-9a-f]{32}$/)?.[0],a.fileSize);
    }
  }
  const link=({type,id})=>({type,id});
  const delay=ms=>new Promise(done=>setTimeout(done,ms));
  async function upload(set,source){
    const {bytes,fileName,md5}=source;
    const type='appScreenshots';
    stage='reserve '+fileName;
    const {id,attributes:{uploadOperations}}=await api(type,'POST',{type,
      attributes:{fileName,fileSize:bytes.length},relationships:{appScreenshotSet:{data:link(set)}}});
    stage='transfer '+fileName;
    for(const {url,method,length,offset,requestHeaders} of uploadOperations){
      const u=new URL(url);
      assert(u.protocol==='https:' && /\.(apple\.com|icloud\.com|mzstatic\.com)$/.test(u.hostname));
      assert.equal(method,'PUT');
      const headers=Object.fromEntries(requestHeaders.map(({name,value})=>[name,value]));
      const response=await fetch(u,{method,headers,body:bytes.subarray(offset,offset+length),redirect:'error',signal:AbortSignal.timeout(60000)});
      if(!response.ok)report('transfer',response.status);
      assert(response.ok);
    }
    stage='process '+fileName;
    await api(type+'/'+id,'PATCH',{type,id,attributes:{uploaded:true,sourceFileChecksum:md5}});
    for(let count=0;count<60;count++){
      await delay(count===0?1000:2500);
      const shot=await api(type+'/'+id);
      if(count%10===2)report('wait',type,attr(shot).assetDeliveryState.state);
      if(complete(shot)){
        if(checksum(shot)===md5)return shot;
        if(count===0)report('delayed hash',checksum(shot)?.length);
        if(count>3){
          const row=one((await api('appScreenshotSets/'+set.id+'/appScreenshots')).filter(x=>x.id===id));
          assert.equal(checksum(row),md5);
          return row;
        }
      }
      if(attr(shot).assetDeliveryState.state==='FAILED'){
        report('processing failed',attr(shot).assetDeliveryState.errors?.map(e=>e.code).join(','));
        throw Error();
      }
    }
    throw Error();
  }
  for(const [type,[width,height]] of Object.entries(sizes).sort(([a],[b])=>a.localeCompare(b))){
    stage='preflight '+type;
    const previous=old.sets[type]||[];
    const assets=list[type].map(({name,sha256})=>{
      assert(/^[0-9a-z-]+\.png$/.test(name));
      const bytes=readFileSync(type+'/'+name);
      assert.equal(sha(bytes),sha256);
      assert.equal(bytes.readUInt32BE(16),width);
      assert.equal(bytes.readUInt32BE(20),height);
      assert.equal(bytes[25],2);
      return {bytes,fileName:'ny130-'+type+'-'+name,md5:createHash('md5').update(bytes).digest('hex')};
    });
    assert.equal(new Set(assets.map(a=>a.md5)).size,8);
    let {set,shots=[]}=media.find(x=>x.type===type)||{};
    if(!set){
      assert.equal(type,'APP_IPHONE_67');
      set=await api('appScreenshotSets','POST',{type:'appScreenshotSets',attributes:{screenshotDisplayType:type},
        relationships:{appStoreVersionLocalization:{data:link(loc)}}});
    }
    const route='appScreenshotSets/'+set.id;
    for(const x of shots.filter(s=>!complete(s))){
      const source=assets.find(a=>a.fileName===attr(x).fileName);
      assert(source && !previous.includes(checksum(x)));
      const status=attr(x).assetDeliveryState.state;
      report('retry status',type,status);
      if(status==='FAILED'||status==='AWAITING_UPLOAD'){
        await api('appScreenshots/'+x.id,'DELETE');
        shots=shots.filter(s=>s.id!==x.id);
      }
    }
    const existing=shots.filter(x=>previous.includes(checksum(x)));
    const fresh=shots.filter(x=>assets.some(a=>a.md5===checksum(x)));
    report('inventory',type,existing.length,fresh.length,shots.length);
    assert.equal(existing.length+fresh.length,shots.length);
    assert(shots.every(complete));
    async function retire(){
      stage='replace backed up image '+type;
      assert(fresh.length>=2);
      const image=existing.pop();
      assert(previous.includes(checksum(image)));
      await api('appScreenshots/'+image.id,'DELETE');
    }
    const ordered=[];
    for(const source of assets){
      let shot=fresh.find(x=>checksum(x)===source.md5);
      if(!shot){
        if(fresh.length+existing.length===10)await retire();
        shot=await upload(set,source);
        fresh.push(shot);
        report('complete',type,fresh.length);
      }
      ordered.push(shot);
    }
    while(existing.length)await retire();
    stage='order '+type;
    const verify=async()=>{const rows=await api(route+'/appScreenshots');
      return rows.length===8&&rows.every((x,i)=>complete(x)&&checksum(x)===assets[i].md5&&attr(x).imageAsset.width===width&&attr(x).imageAsset.height===height)};
    if(!await verify()){
      await api(route+'/relationships/appScreenshots','PATCH',ordered.map(link));
      await delay(2000);
      assert(await verify());
    }
    report('verified',type,8,width,height);
  }
  report('verified media and listing',24);}
main().catch((err)=>{report('stopped',stage,err.name,err.code,err.stack?.match(/store.mjs:(\d+)/)?.[1]);process.exitCode=1});
