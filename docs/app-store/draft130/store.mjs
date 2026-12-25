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
  assert.equal(request.operation,'verify');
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
  const manifest=JSON.parse(readFileSync('media.json'));
  const listing=JSON.parse(readFileSync('listing.json'));
  assert.equal(b.id,target.id);
  assert.equal(media.length,3);
  assert.equal(Object.keys(manifest).length,3);
  for(const key of Object.keys(listing))assert.equal(attr(key==='notes'?detail:key==='subtitle'?iloc:loc)[key],listing[key]);
  for(const {type,shots} of media){
    assert.equal(shots.length,8);
    for(const [i,x] of shots.entries()){
      const file=manifest[type][i];
      const buf=readFileSync(type+'/'+file.name);
      assert.equal(sha(buf),file.sha256);
      assert.equal(attr(x).sourceFileChecksum.toLowerCase(),createHash('md5').update(buf).digest('hex'));
      assert.equal(attr(x).assetDeliveryState.state,'COMPLETE');
    }
  }
  report('verified listing, build and all media');
  const products=await api('subscriptionGroups/22689987/subscriptions');
  report('products', products.length,products.every(s=>attr(s).state==='READY_TO_SUBMIT'),products.map(s=>attr(s).subscriptionPeriod).sort().join(','));
  report('metadata checks', attr(iloc).privacyPolicyUrl==='https://kimbumeff.github.io/NeYesem/gizlilik.html',attr(loc).supportUrl==='https://kimbumeff.github.io/NeYesem/destek.html',attr(v).releaseType==='AFTER_APPROVAL');
  stage='backup';
  const bundle={listing:{...attr(loc),subtitle:attr(iloc).subtitle,notes:attr(detail).notes},sets:{}};
  for(const {type,shots} of media){
    bundle.sets[type]=[];
    for(const {attributes:{sourceFileChecksum,imageAsset:{width:w,height:h,templateUrl}}} of shots){
      let data;
      for(const suffix of ['bb.png','bb.jpg']){
        const url=new URL(templateUrl.replace('{w}',w).replace('{h}',h).replace('bb.{f}',suffix).replace('{f}','png'));
        assert.equal(url.protocol,'https:');
        assert(url.hostname.endsWith('.mzstatic.com'));
        const img=await fetch(url,{redirect:'error',signal:AbortSignal.timeout(30000)});
        if(!img.ok){report('image',img.status);continue}
        const bytes=Buffer.from(await img.arrayBuffer());
        if(bytes.toString('ascii',1,4)==='PNG' && bytes.readUInt32BE(16)===w && bytes.readUInt32BE(20)===h){data=bytes;break}
        report('other format',bytes.length);
      }
      assert(data);
      bundle.sets[type].push({w,h,sourceFileChecksum,bytes:data.toString('base64')});
    }
    report('saved',type,shots.length);
  }
  const {execFileSync}=await import('node:child_process');
  execFileSync('openssl',['cms','-encrypt','-binary','-aes-256-gcm','-outform','DER','-out','rollback.cms','transfer.crt'],{input:JSON.stringify(bundle),stdio:['pipe','ignore','ignore']});
  report('backup',sha(readFileSync('rollback.cms')));
}
main().catch(()=>{report('stopped',stage);process.exitCode=1});
