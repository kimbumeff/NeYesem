"""From the project root: python -I -B -S docs/app-store/check_site.py [--live] [--report FILE]."""
import sys,hashlib,re,urllib.request,urllib.parse,xml.etree.ElementTree as ET,html.parser,json
from pathlib import Path
root=Path("site")
approved=set(""".nojekyll 404.html assets/apple-touch-icon.png assets/og-image.png assets/plate-kisir.webp assets/plate-menemen.webp assets/plate-mercimek.webp assets/style.css destek.html en/delete-account.html en/index.html en/privacy.html en/support.html en/terms.html favicon.svg gizlilik.html hesap-silme.html index.html kosullar.html robots.txt sitemap.xml tarif/index.html""".split())
allfiles={p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file()}
assert allfiles==approved and not any(p.is_symlink() for p in root.rglob('*'))
base='https://kimbumeff.github.io/NeYesem/'
links=set()
ids={}
def path(url):
 assert url.startswith(base),url
 s=urllib.parse.urlparse(url).path[len('/NeYesem/'):]
 return s+'index.html' if not s or s.endswith('/') else s
class Check(html.parser.HTMLParser):
 def handle_starttag(self,t,attrs):
  d=dict(attrs)
  if 'id' in d:
   assert d['id'] not in ids[filename]
   ids[filename].add(d['id'])
  for a in ['src','href']:
   if a not in d:continue
   v=d[a]
   assert v and v!='#' and not v.startswith(('javascript:','data:')),filename
   u=urllib.parse.urljoin(url,v)
   if u.startswith(base):links.add(u)
   elif u.startswith('mailto:'):assert u=='mailto:neyesem-destek@googlegroups.com'
   else:assert u.startswith('https:') and t in ('a','link') and not u.startswith('https://kimbumeff.github.io/'),(filename,t)
def normal(b):return b.replace(b'\r\n',b'\n')
live='--live' in sys.argv
report=[]
for filename in sorted(approved):
 b=(root/filename).read_bytes()
 text=filename.endswith(('.css','.html','.xml','.svg','.txt'))
 url=base+(filename[:-10] if filename.endswith('index.html') else filename)
 if live and filename!='.nojekyll':
  with urllib.request.urlopen(url,timeout=15) as r:
   raw=r.read()
   assert r.status==200 and r.url==url
   assert (normal(raw)==normal(b) if text else raw==b),('content',filename)
   report.append({'url':url,'status':r.status,'size':len(raw),'sha256':hashlib.sha256(raw).hexdigest()})
   print(filename,r.status,len(raw))
 if not text:continue
 s=b.decode('utf8')
 assert not re.search(r'(?i)(?:BEGIN [\w ]*PRIVATE KEY|AIza[\w-]{30,}|gh[pors]_[a-zA-Z0-9]{20,}|eyJ\w{24,}\.|file:///|[a-z]:\\Users\\|authkey_|googleService-Info|api[_-]?key[=:])',s),filename
 assert not set(re.findall(r'[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}',s))-{'neyesem-destek@googlegroups.com'},filename
 if filename.endswith('.html'):
  assert not re.search(r"support email|no contact form|destek e-postası.*bulunmuyor|e-posta adresi bulunmuyor",s,re.I),filename
  assert '<title>' in s and '<main' in s
  ids[filename]=set()
  Check().feed(s)
 if filename.endswith(('.svg','.xml')):ET.fromstring(s)
 if filename in ('gizlilik.html','en/privacy.html'):
  assert 'Gemini' in s and 'Firestore' in s and not any(x in s for x in ('14 ay','14 months','6/2 ','SCC)','a few weeks','birkaç hafta'))
 if filename in ('destek.html','en/support.html'):assert 'Gemini' in s and 'mailto:' in s
for u in links:
 k=path(u)
 assert k in approved,(u,k)
 f=urllib.parse.urlparse(u).fragment
 if f:assert f in ids[k],(u,f)
for x in ET.parse(root/'sitemap.xml').iter():
 if x.tag.endswith('}loc'):assert path(x.text) in approved
print('checked:',len(approved),'files',len(ids),'pages',len(links),'internal URLs, including anchors')
if live:
 for addr in ('tarif/?id=menemen','index.html','en/index.html'):
  with urllib.request.urlopen(base+addr,timeout=15) as r:assert normal(r.read())==normal((root/path(base+addr)).read_bytes())
 if '--report' in sys.argv:Path(sys.argv[sys.argv.index('--report')+1]).write_text(json.dumps(report,indent=2),encoding='utf8')
