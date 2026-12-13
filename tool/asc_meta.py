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
           if v["attributes"]["appStoreState"] == "PREPARE_FOR_SUBMISSION")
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
            if i["attributes"].get("appStoreState") == "PREPARE_FOR_SUBMISSION")
iid = info["id"]
call("PATCH", f"/appInfos/{iid}", {"data": {"type": "appInfos", "id": iid, "relationships": {
     "primaryCategory": {"data": {"type": "appCategories", "id": "REFERENCE"}},
     "secondaryCategory": {"data": {"type": "appCategories", "id": "EDUCATION"}}}}})
print("✅ التصنيف")
for l in call("GET", f"/appInfos/{iid}/appInfoLocalizations")["data"]:
    call("PATCH", f"/appInfoLocalizations/{l['id']}", {"data": {"type": "appInfoLocalizations", "id": l["id"],
         "attributes": {"privacyPolicyUrl": BASE + "privacy.md", "subtitle": "مصحف المتشابهات"}}})
print("✅ رابط الخصوصية")

ar = call("GET", f"/appInfos/{iid}/ageRatingDeclaration")["data"]
SKIP = {"kidsAgeBand", "ageRatingOverride", "ageRatingOverrideV2", "koreaAgeRatingOverride", "developerAgeRatingInfoUrl"}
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
for _ in range(6):
    try:
        call("PATCH", f"/ageRatingDeclarations/{ar['id']}", {"data": {"type": "ageRatingDeclarations",
             "id": ar["id"], "attributes": attrs}}, fatal=False)
        print("✅ التصنيف العمري"); break
    except RuntimeError:
        # نحذف آخر حقل مشكوك فيه ونعيد (أسماء الحقول تتغير عند Apple)
        bad = [k for k in attrs if k not in BOOLS and attrs[k] == "NONE" and ar["attributes"].get(k) is None]
        if not bad:
            sys.exit(1)
        attrs.pop(bad[-1])

try:
    call("PATCH", f"/apps/{APP}", {"data": {"type": "apps", "id": APP,
         "attributes": {"contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"}}}, fatal=False)
    print("✅ إقرار المحتوى")
except RuntimeError:
    pass

# بيانات المراجعة
rd = call("GET", f"/appStoreVersions/{vid}/appStoreReviewDetail", fatal=False)
RA = {"contactFirstName": "Nabil", "contactLastName": "Almubarky", "contactPhone": "+966559796917",
      "contactEmail": "napil_ksa1@hotmail.com", "demoAccountRequired": False,
      "notes": "التطبيق مصحف لا يتطلب تسجيل دخول. اضغط أي موضع ملوّن في المصحف لعرض المواضع المتشابهة."}
if rd and rd.get("data"):
    call("PATCH", f"/appStoreReviewDetails/{rd['data']['id']}", {"data": {"type": "appStoreReviewDetails",
         "id": rd["data"]["id"], "attributes": RA}})
else:
    call("POST", "/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": RA,
         "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
print("✅ بيانات المراجعة")

# لقطات الشاشة 6.9" (1290×2796)
files = sorted(glob.glob(os.path.join(os.path.dirname(__file__), "..", "store", "screens", "*.png")))
sets = call("GET", f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
ss = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
if ss:
    for old in call("GET", f"/appScreenshotSets/{ss['id']}/appScreenshots")["data"]:
        call("DELETE", f"/appScreenshots/{old['id']}", fatal=False)
else:
    ss = call("POST", "/appScreenshotSets", {"data": {"type": "appScreenshotSets",
         "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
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
