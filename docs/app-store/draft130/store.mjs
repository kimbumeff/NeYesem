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
  assert(method==='GET'||(method==='PATCH'&&/^((appStoreVersionLocalizations|appInfoLocalizations|appStoreReviewDetails)\/[a-f0-9-]+|appStoreVersions\/[a-f0-9-]+\/relationships\/build)$/i.test(path)));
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
  assert.equal(request.operation,'listing');
  stage='version';
  const v=one(await api('apps/'+app+'/appStoreVersions?filter[platform]=IOS&filter[versionString]=1.0'));
  const ver='appStoreVersions/'+v.id;
  report('editable', ['REJECTED','PREPARE_FOR_SUBMISSION','DEVELOPER_REJECTED','METADATA_REJECTED'].includes(attr(v).appStoreState),'copyright',!!attr(v).copyright);
  assert(['REJECTED','PREPARE_FOR_SUBMISSION','DEVELOPER_REJECTED','METADATA_REJECTED'].includes(attr(v).appStoreState));
  stage='build';
  const b=await api(ver+'/build?fields[builds]=version');
  const target=one(await api('builds?filter[app]='+app+'&filter[version]=130&filter[processingState]=VALID&filter[expired]=false'));
  report('build',attr(b||{})?.version||'empty', 'target',attr(target).version,'compliance-set',attr(target).usesNonExemptEncryption!=null);
  assert([target.id].includes(b?.id)||attr(b||{})?.version==='129');
  assert.notEqual(attr(target).usesNonExemptEncryption,null);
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
  const old=JSON.parse(readFileSync('baseline.json')),copy=JSON.parse(readFileSync('listing.json'));
  const resources=[[loc,['description','promotionalText','keywords']],[detail,['notes']],[iloc,['subtitle']]];
  for(const [resource,fields] of resources){
    for(const field of fields){
      stage='validate '+field;
      const value=copy[field],before=attr(resource)[field];
      assert(value && value.length<=({description:4000,promotionalText:170,keywords:100,subtitle:30,notes:4000})[field]);
      if(field==='keywords')assert(Buffer.byteLength(value)<=100);
      assert(before===value||sha(before)===old.fields[field]);
    }
  }
  stage='select build';
  if(b.id!==target.id)await api(ver+'/relationships/build','PATCH',{type:'builds',id:target.id});
  assert.equal((await api(ver+'/relationships/build')).id,target.id);
  report('selected',130);
  for(const [resource,fields] of resources){
    const {type,id}=resource;
    stage=type;
    const path=type+'/'+id;
    if(fields.some(k=>attr(resource)[k]!==copy[k])){
      const attributes=Object.fromEntries(fields.map(k=>[k,copy[k]]));
      await api(path,'PATCH',{type,id,attributes});
    }
    const fresh=await api(path+'?fields['+type+']='+fields.join(','));
    assert(fields.every(k=>attr(fresh)[k]===copy[k]));
    report('verified',fields.join(','));
  }
  stage='checks';
  assert.equal(attr(await api(ver)).releaseType,attr(v).releaseType);
  report('release unchanged', 'privacy URL',attr(iloc).privacyPolicyUrl==='https://kimbumeff.github.io/NeYesem/gizlilik.html');
  const products=await api('subscriptionGroups/22689987/subscriptions');
  report('subscriptions',products.length,products.every(s=>['READY_TO_SUBMIT','WAITING_FOR_REVIEW','IN_REVIEW','APPROVED'].includes(attr(s).state)));
}
main().catch(()=>{report('stopped',stage);process.exitCode=1});
