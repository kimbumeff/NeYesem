from pathlib import Path
import re,json,sys
root=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]
def read(p):return (root/p).read_text(encoding="utf-8")
ai=read("App/Sources/AI/AIService.swift").split("func checkAccess",1)[1]
assert ai.index("guard sharingAllowed") < ai.index("await gate.reserve") < ai.index("currentUID() == uid, sharingAllowed")
calls="".join(p.read_text("utf8") for p in (root/"App/Sources/AI").glob("*.swift"))
features=re.findall(r"try await checkAccess\(\.(\w+)\)",calls)
core="Packages/NeYesemCore/Sources/NeYesemCore/"
line=next(x for x in read(core+"UsageQuota.swift").splitlines() if "free: [.photoScan:" in x)
limits=dict(re.findall(r"\.(\w+): (\d+)",line))
assert sorted(features)==sorted(limits) and len(features)==7
for name,marker in [("listing-tr","Ücretsiz planda"),("listing-en","Every month the free plan"),("review-notes","Free monthly limits")]:
 s=read("docs/app-store/"+name+".md")
 line=next(l for l in s.splitlines() if marker in l)
 assert re.findall(r"\d+",line)==[limits[k] for k in "photoScan receiptScan chef dishAnalysis chefChat mealPlan recipeImport".split()],line
 if name=="review-notes":
  size=len(s.split("```text\n")[1].split("\n```")[0])
  print("Review notes",size)
  assert size<=4000
catalog=json.loads(read("App/Resources/Localizable.xcstrings"))["strings"]
translations=json.loads(read("tools/strings_en.json"))
for key in translations:
 if "Google Gemini" in key:
  assert catalog[key]["localizations"]["en"]["stringUnit"]["value"]==translations[key]
recipes=json.loads(read(core+"Resources/recipes.json"))
en=json.loads(read(core+"Resources/content_en.json"))["recipes"]
ids={r["id"] for r in recipes}
assert len(ids)==len(recipes) and ids==set(en)
images={p.name[7:-9] for p in (root/"App/Resources/Assets.xcassets/Illustrations").glob("recipe-*.imageset")}
print(len(ids),"recipes,",len(ids & images),"direct image matches,",len(features),"AI gates")
for lang in ("en","tr"):
    listing=read("docs/app-store/listing-"+lang+".md")
    fields=re.findall(r"<!-- field:(\w+) max:(\d+) -->(.*?)<!-- /field -->",listing,re.S)
    assert len(fields)==6
    for key,maximum,value in fields:
        assert len(value.strip())<=int(maximum),(lang,key)
        if key=="description":print(lang,len(value.strip()))
assert 'personal.collection("entitlements").document("current").delete()' in read("App/Sources/Cloud/FirestoreKitchenSync.swift")
