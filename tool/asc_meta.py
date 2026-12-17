#!/usr/bin/env python3
"""تعبئة بيانات صفحة «البيان» في App Store ورفع لقطات الشاشة (store/screens/*.png)."""
import glob, hashlib, os, sys, urllib.request
sys.path.insert(0, os.path.dirname(__file__))
from asc import call  # noqa: E402

APP = "6835200705"
BASE = "https://github.com/almubarky05588-lab/tool-build_data.py/blob/main/docs/"
DESC = """«البيان» مصحف المتشابهات: مصحف المدينة النبوية كاملًا بخط مجمع الملك فهد، مع إبراز المواضع المتشابهة في القرآن الكريم ليعينك على ضبط الحفظ والمراجعة.

• تلوين المتشابهات: كل موضع متشابه ملوّن في صفحته، مع علامة في الهامش تدلّك عليه.
• الانتقال بين المتشابهات: اضغط الموضع لترى نظائره في السور الأخرى وانتقل إليها، ثم ارجع لمكانك بضغطة.
• متشابهات السورة مع نفسها: مجموعات المواضع المتشابهة داخل كل سورة، تُعرض فيها الآيات بخط المصحف ويُلوّن الجزء المشترك، وتنتقل لأي آية مباشرة.
• بطاقات السور: بطاقة لكل سورة من سور القرآن الـ١١٤ فيها عدد آياتها ومعنى اسمها وسبب تسميتها وأسماؤها ومقصدها وسبب نزولها وفضلها ومناسباتها.
• الاستماع للتلاوة: بصوت الشيخ إبراهيم الأخضر والشيخ سعد الغامدي، مع تظليل الآية المتلوّة وتكرارها، ويستمر التشغيل في الخلفية.
• إطار مصحف المدينة وزخارف تراويس السور، ووضع ليلي مريح للعين.
• فهرس السور والأجزاء، والبحث، والعلامات، ومتابعة آخر قراءة.

التطبيق مجاني بالكامل، بلا إعلانات، ولا يجمع أي بيانات."""
KEYWORDS = "مصحف,متشابهات,قرآن,حفظ,مراجعة,تلاوة,مصحف المدينة,تحفيظ,المتشابه,بطاقات السور"
PROMO = "مصحف المدينة مع تلوين المتشابهات والتنقل بينها، وبطاقات السور، والتلاوة."

ver = next(v for v in call("GET", f"/apps/{APP}/appStoreVersions?filter[platform]=IOS")["data"]
           if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "REJECTED", "DEVELOPER_REJECTED", "METADATA_REJECTED"))
vid = ver["id"]
call("PATCH", f"/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid,
     "attributes": {"copyright": "© 2026 Share Co.", "releaseType": "AFTER_APPROVAL"}}})
print("✅ حقوق النشر")
loc = call("GET", f"/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"][0]
call("PATCH", f"/appStoreVersionLocalizations/{loc['id']}", {"data": {"type": "appStoreVersionLocalizations",
     "id": loc["id"], "attributes": {"description": DESC, "keywords": KEYWORDS, "promotionalText": PROMO,
     "supportUrl": BASE + "support.md"}}})
print("✅ الوصف والكلمات والدعم")

info = next(i for i in call("GET", f"/apps/{APP}/appInfos")["data"]
            if i["attributes"].get("appStoreState") != "READY_FOR_SALE")
iid = info["id"]
call("PATCH", f"/appInfos/{iid}", {"data": {"type": "appInfos", "id": iid, "relationships": {
     "primaryCategory": {"data": {"type": "appCategories", "id": "REFERENCE"}},
     "secondaryCategory": {"data": {"type": "appCategories", "id": "EDUCATION"}}}}})
print("✅ التصنيف")
for l in call("GET", f"/appInfos/{iid}/appInfoLocalizations")["data"]:
    call("PATCH", f"/appInfoLocalizations/{l['id']}", {"data": {"type": "appInfoLocalizations", "id": l["id"],
         "attributes": {"privacyPolicyUrl": BASE + "privacy.md", "subtitle": None}}})
print("✅ رابط الخصوصية")

ar = call("GET", f"/appInfos/{iid}/ageRatingDeclaration")["data"]
SKIP = {"kidsAgeBand", "ageRatingOverride", "ageRatingOverrideV2", "koreaAgeRatingOverride", "developerAgeRatingInfoUrl", "gracRatingClassificationNumber"}
BOOLS = {"gamblingAndContests", "unrestrictedWebAccess", "lootBox", "messagingAndChat", "parentalControls",
         "ageAssurance", "userGeneratedContent", "advertising", "healthOrWellnessTopics", "gambling", "datingAndRelationships", "sharedLocation"}
attrs = {}
for k, v in ar["attributes"].items():
    if k in SKIP:
        continue
    if k in BOOLS or isinstance(v, bool):
        attrs[k] = False
    else:
        attrs[k] = "NONE"
import json as _j, re as _re, urllib.error
from asc import token, API
for _ in range(12):
    req = urllib.request.Request(API + f"/ageRatingDeclarations/{ar['id']}", method="PATCH",
        data=_j.dumps({"data": {"type": "ageRatingDeclarations", "id": ar["id"], "attributes": attrs}}).encode(),
        headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"})
    try:
        urllib.request.urlopen(req).read(); print("✅ التصنيف العمري"); break
    except urllib.error.HTTPError as e:
        body = e.read().decode()
        errs = _j.loads(body).get("errors", [])
        changed = False
        for er in errs:
            k = er.get("source", {}).get("pointer", "").split("/")[-1]
            d = er.get("detail", "")
            if k not in attrs:
                for q in _re.findall(r"'(\w+)'", d):
                    if q in attrs and ar["attributes"].get(q) is None:
                        attrs.pop(q); changed = True; break
                continue
            if k in attrs:
                if "Expected a BOOLEAN" in d: attrs[k] = False
                elif "Expected a STRING" in d or "Expected one of" in d: attrs[k] = "NONE"
                else: attrs.pop(k)
                changed = True
        print("↻", [er.get("detail") for er in errs][:3])
        if not changed: print(body[:600]); sys.exit(1)

try:
    call("PATCH", f"/apps/{APP}", {"data": {"type": "apps", "id": APP,
         "attributes": {"contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"}}}, fatal=False)
    print("✅ إقرار المحتوى")
except RuntimeError:
    pass

# السعر: مجاني
try:
    pts = call("GET", f"/apps/{APP}/appPricePoints?filter[territory]=SAU&limit=200", fatal=False)["data"]
    free = next(p for p in pts if float(p["attributes"]["customerPrice"]) == 0)
    call("POST", "/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {
        "app": {"data": {"type": "apps", "id": APP}},
        "baseTerritory": {"data": {"type": "territories", "id": "SAU"}},
        "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
        "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]}, fatal=False)
    print("✅ السعر: مجاني")
except (RuntimeError, StopIteration) as e:
    print("❌ السعر", e)

# بيانات المراجعة
rd = call("GET", f"/appStoreVersions/{vid}/appStoreReviewDetail", fatal=False)
RA = {"contactFirstName": "Nabil", "contactLastName": "Almubarky", "contactPhone": "+966559796917",
      "contactEmail": "napil_ksa1@hotmail.com", "demoAccountRequired": False,
      "notes": ("1. Screen recording: provided in the App Review reply (iPhone, latest iOS). No accounts, login, user-generated or paid content.\n"
                "2. Purpose: a Quran (Mushaf) app for Arabic-speaking Muslims who memorize and review the Quran. It highlights 'mutashabihat' (similar, easily-confused verses) on each page and lets users jump between them and return. Also includes surah info cards, similar verses within each surah, and audio recitation.\n"
                "3. No setup or login. Open the app > Mushaf > tap any colored word to see its similar verses. Tap a surah header for its card and similar-verses list. Tap the headphones icon to listen.\n"
                "4. External services: audio recitations streamed from everyayah.com only. No analytics, ads, AI or authentication.\n"
                "5. Works the same in all regions.\n"
                "6. Quran text and fonts: King Fahd Glorious Quran Printing Complex (free for use). Surah cards and similar-verses lists are authored by the app owner (Asma Al-Abboudi). Recitations of Sheikh Ibrahim Al-Akhdar and Sheikh Saad Al-Ghamdi via everyayah.com.\n"
                "7. Completely free, no In-App Purchases.")}
if rd and rd.get("data"):
    call("PATCH", f"/appStoreReviewDetails/{rd['data']['id']}", {"data": {"type": "appStoreReviewDetails",
         "id": rd["data"]["id"], "attributes": RA}})
else:
    call("POST", "/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": RA,
         "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
print("✅ بيانات المراجعة")

# لقطات الشاشة 6.9" (1290×2796)
def upload(folder, kind):
  files = sorted(glob.glob(os.path.join(os.path.dirname(__file__), "..", "store", folder, "*.png")))
  sets = call("GET", f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
  ss = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == kind), None)
  if ss:
      for old in call("GET", f"/appScreenshotSets/{ss['id']}/appScreenshots")["data"]:
          call("DELETE", f"/appScreenshots/{old['id']}", fatal=False)
  else:
      ss = call("POST", "/appScreenshotSets", {"data": {"type": "appScreenshotSets",
           "attributes": {"screenshotDisplayType": kind},
           "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}}}})["data"]
  for f in files:
      data = open(f, "rb").read()
      sh = call("POST", "/appScreenshots", {"data": {"type": "appScreenshots",
           "attributes": {"fileName": os.path.basename(f), "fileSize": len(data)},
           "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": ss["id"]}}}}})["data"]
      for op in sh["attributes"]["uploadOperations"]:
          part = data[op["offset"]:op["offset"] + op["length"]]
          req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                       headers={h["name"]: h["value"] for h in op["requestHeaders"]})
          urllib.request.urlopen(req).read()
      call("PATCH", f"/appScreenshots/{sh['id']}", {"data": {"type": "appScreenshots", "id": sh["id"],
           "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
      print("✅ لقطة", os.path.basename(f))

upload("screens", "APP_IPHONE_67")
upload("ipad", "APP_IPAD_PRO_3GEN_129")
