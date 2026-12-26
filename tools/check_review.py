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
assert limits['photoScan'] == limits['receiptScan'] == limits['dishAnalysis']
for name,marker in [("listing-tr","Ücretsiz planda fotoğraf"),("listing-en","Every month the free plan"),("review-notes","Free monthly limits")]:
 s=read("docs/app-store/"+name+".md")
 line=next(l for l in s.splitlines() if marker in l)
 assert ("toplam 5 ortak hak" if name == "listing-tr" else "5 uses shared across") in line
 assert re.findall(r"\d+",line)==[limits[k] for k in "photoScan chef chefChat mealPlan recipeImport".split()],line
 if name=="review-notes":
  size=len(s.split("```text\n")[1].split("\n```")[0])
  print("Review notes",size)
  assert size<=4000
catalog=json.loads(read("App/Resources/Localizable.xcstrings"))["strings"]
translations=json.loads(read("tools/strings_en.json"))
for key in translations:
 if "OpenAI" in key:
  assert catalog[key]["localizations"]["en"]["stringUnit"]["value"]==translations[key]
recipes=json.loads(read(core+"Resources/recipes.json"))
en=json.loads(read(core+"Resources/content_en.json"))["recipes"]
ids={r["id"] for r in recipes}
assert len(ids)==len(recipes) and ids==set(en)
images={p.name[7:-9] for p in (root/"App/Resources/Assets.xcassets/Illustrations").glob("recipe-*.imageset")}
assert ids <= images, ids - images
print(len(ids),"recipes,",len(ids & images),"direct image matches,",len(features),"AI gates")
for lang in ("en","tr"):
    listing=read("docs/app-store/listing-"+lang+".md")
    fields=re.findall(r"<!-- field:(\w+) max:(\d+) -->(.*?)<!-- /field -->",listing,re.S)
    assert len(fields)==6
    for key,maximum,value in fields:
        assert len(value.strip())<=int(maximum),(lang,key)
        if key=="description":print(lang,len(value.strip()))
assert 'personal.collection("entitlements").document("current").delete()' in read("App/Sources/Cloud/FirestoreKitchenSync.swift")

store=read("App/Sources/Features/Premium/SubscriptionStore.swift")
config=json.loads(read("App/NeYesem.storekit"))
products=config["subscriptionGroups"][0]["subscriptions"]
assert {item["productID"] for item in products} == set(re.findall(r'ProductID = "([^"]+)"',store))
assert len(products)==2 and len({item["subscriptionGroupID"] for item in products})==1
assert {item["productID"].split(".")[-1]:item["recurringSubscriptionPeriod"] for item in products} == {"monthly":"P1M","yearly":"P1Y"}
assert "UsageLimits.standard.limit" not in read("App/Sources/Features/Premium/PremiumStatusView.swift")
assert "UsageLimits.standard.limit" not in read("App/Sources/Features/Premium/PremiumFairUse.swift")
print("StoreKit products and display limits OK")

# Account deletion must not treat an unresolved household as an empty one.
account=read("App/Sources/Cloud/AccountService.swift").split("func deleteAccount(",1)[1].split("// MARK:",1)[0]
assert account.index("try await user.reauthenticate") < account.index("deletingUID = user.uid") < account.index("try await deleteData()") < account.index("try await user.delete()")
assert "Auth.auth().currentUser?.uid == user.uid" in account
house=read("App/Sources/Cloud/HouseholdService.swift").split("func prepareForAccountDeletion(",1)[1].split("func rotateCode",1)[0]
assert "case .none where !pointer.exists" in house and "throw HouseholdError.membershipUnconfirmed" in house
assert house.count("getDocument(source: .server)") >= 2 and "!remaining.exists" in house
assert "account.deletingUID != uid" in read("App/Sources/NeYesemApp.swift")
ui=read("App/Sources/Views/AccountSection.swift")
assert ui.index("try await household.prepareForAccountDeletion") < ui.index("try await FirestoreKitchenSync(uid: uid).deleteAll()")
notice=next(key for key in catalog if key.startswith("Hesabın ve kişisel mutfak verilerin"))
assert notice in translations and "sayaç" in notice and "Apple" in notice
assert catalog[notice]["localizations"]["en"]["stringUnit"]["value"]==translations[notice]
assert notice.count("%@")==translations[notice].count("%@")==1
print("Account deletion order and TR/EN notice OK")

# No raw provider failure in the user-facing diagnostic or public logs.
gemini=read("App/Sources/AI/GeminiAIService.swift")
assert r'shortCode = "\(kind.rawValue) \(nsError.code)"' in gemini
assert "String(describing: underlying)" not in gemini
for source in (root/"App/Sources").rglob("*.swift"):
    code=source.read_text(encoding="utf8")
    assert not re.search(r"(?:String\(describing: (?:error|\$0)\)|error\.localizedDescription|document\.documentID),\s*privacy:\s*\.public",code),source
assert calls.count("try confirmAccess(access)") == len(features)
chat=read("App/Sources/AI/ChefChatAI.swift").split("extension AIClient {")[-1]
assert "onPartial" not in chat and "chefChatReplyStream" not in chat
assert chat.index("try confirmAccess(access)") < chat.index("guard conflicts.isEmpty") < chat.index("gate.recordUse(.chefChat)")
assert "streamingReply" not in read("App/Sources/Features/Chef/ChefChatView.swift")
chef=read("App/Sources/AI/AIService.swift")
assert chef.index("guard conflicts.isEmpty") < chef.index("gate.recordUse(.chef)")
assert "usage.forgetAccount(uid)" in ui and "deletion_manage_subscription" in ui
assert "services.usage.selectAccount(newUID)" in read("App/Sources/NeYesemApp.swift")
assert read("App/Sources/AI/KitchenAssistant.swift").count("string(forKey: revisionKey) == revision")==2
assert "guard !blocked.contains(url)" in read("App/Sources/Store/KitchenPersistence.swift")
assert "revision == consentRevision" in ai
print("Public diagnostic and consent revision checks OK")

units=read(core+"Models.swift").split("public enum MeasureUnit:",1)[1].split("public static let pantryUnits",1)[0]
labels=re.findall(r'case \.\w+: return "([^"]+)"', units)
assert len(labels)==len(re.findall(r"^    case \w+",units,re.M))>0
for label in labels:
    assert catalog[label]["localizations"]["en"]["stringUnit"]["value"]==translations[label]
assert translations["adet"]=="pcs" and translations["yemek kaşığı"]=="tbsp"
print(len(labels),"measurement labels OK")

# Account-scoped writes, truthful camera copy and no success UI on failed saves.
scope=read("App/Sources/Store/KitchenSession.swift")
assert "store.disconnectCloud(clearingLocalData: false)" in scope
for name in ["kitchen.json","recipe-library.json","RecipePhotos","meal-plan.json"]:
    assert 'scope.directory.appendingPathComponent("'+name+'"' in scope
library=read("App/Sources/Features/Library/RecipeLibrary.swift").split("private func commit(",1)[1]
assert library.index("try persistence.save(newSnapshot)") < library.index("snapshot = newSnapshot")
for view in ["Import/RecipeImportPreviewView","Library/CustomRecipeEditor"]:
    assert "guard library.saveCustomRecipe" in read("App/Sources/Features/"+view+".swift")
camera=json.loads(read("App/Resources/InfoPlist.xcstrings"))["strings"]["NSCameraUsageDescription"]["localizations"]
assert "thumbnail" in camera["en"]["stringUnit"]["value"] and "küçük" in camera["tr"]["stringUnit"]["value"]
assert camera["tr"]["stringUnit"]["value"] in read("project.yml")
print("Account files, recipe save and camera purpose checks OK")
