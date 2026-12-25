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
  assert.equal(method,'GET');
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
  assert.equal(request.operation,'inspect');
  stage='version';
  const v=one(await api('apps/'+app+'/appStoreVersions?filter[platform]=IOS&filter[versionString]=1.0'));
  const ver='appStoreVersions/'+v.id;
  report('editable', ['REJECTED','PREPARE_FOR_SUBMISSION','DEVELOPER_REJECTED','METADATA_REJECTED'].includes(attr(v).appStoreState),'copyright',!!attr(v).copyright);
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
}
main().catch(()=>{report('stopped',stage);process.exitCode=1});
