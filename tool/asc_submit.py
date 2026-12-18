#!/usr/bin/env python3
"""إرسال «البيان» لمراجعة App Store: يربط أحدث بناء جاهز بنسخة المتجر ثم يرسلها للمراجعة.
MODE=status يعرض الحالة فقط، MODE=submit يرسل."""
import os, sys, time
sys.path.insert(0, os.path.dirname(__file__))
from asc import call  # noqa: E402

APP = os.environ.get("APP_ID", "6835200705")
MODE = os.environ.get("MODE", "status")
WHATS_NEW = "تصميم جديد لبطاقات السور، ومتشابهات السورة مع نفسها بخط المصحف مع الانتقال للآية، والاستماع للتلاوة (إبراهيم الأخضر وسعد الغامدي)، وإطار مصحف المدينة، وتحسينات عامة."
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}

vers = call("GET", f"/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
for v in vers:
    a = v["attributes"]
    print(f"• نسخة {a['versionString']}: {a.get('appStoreState')} / {a.get('appVersionState')}")
builds = call("GET", f"/builds?filter[app]={APP}&sort=-uploadedDate&limit=5")["data"]
for b in builds:
    a = b["attributes"]
    print(f"• بناء {a['version']}: {a['processingState']} expired={a.get('expired')}")
subs = call("GET", f"/reviewSubmissions?filter[app]={APP}&limit=5")["data"]
for s in subs:
    print(f"• إرسال مراجعة {s['id']}: {s['attributes'].get('state')}")
    for it in call("GET", f"/reviewSubmissions/{s['id']}/items")["data"]:
        print(f"• عنصر {it['id']}: {it['attributes'].get('state')}")

for v in vers[:1]:
    for loc in call("GET", f"/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]:
        a = loc["attributes"]
        print(f"• لغة {a['locale']}: وصف={bool(a.get('description'))} كلمات={bool(a.get('keywords'))} دعم={a.get('supportUrl')} تسويق={a.get('marketingUrl')}")
        for ss in call("GET", f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]:
            shots = call("GET", f"/appScreenshotSets/{ss['id']}/appScreenshots")["data"]
            st = [x["attributes"].get("assetDeliveryState", {}).get("state") for x in shots]
            print(f"• لقطات {ss['attributes']['screenshotDisplayType']}: {len(shots)} {st}")
    print("• حقوق:", v["attributes"].get("copyright"), "| الإصدار:", v["attributes"].get("releaseType"))
    rd = call("GET", f"/appStoreVersions/{v['id']}/appStoreReviewDetail", fatal=False) if False else None
infos = call("GET", f"/apps/{APP}/appInfos")["data"]
for i in infos:
    print("• appInfo:", i["attributes"].get("appStoreState"), "عمر:", i["attributes"].get("appStoreAgeRating"))
    for l in call("GET", f"/appInfos/{i['id']}/appInfoLocalizations")["data"]:
        a = l["attributes"]; print(f"   {a['locale']}: اسم={a.get('name')} خصوصية={a.get('privacyPolicyUrl')}")
    cat = call("GET", f"/appInfos/{i['id']}/primaryCategory")["data"]
    print("   تصنيف:", cat and cat["id"])
try:
    pr = call("GET", f"/apps/{APP}/appPriceSchedule", fatal=False)
    print("• سعر: موجود")
except RuntimeError:
    print("• سعر: غير محدد")
app = call("GET", f"/apps/{APP}")["data"]["attributes"]
print("• لغة أساسية:", app.get("primaryLocale"), "| content rights:", app.get("contentRightsDeclaration"))
if MODE != "submit":
    sys.exit(0)

build = next((b for b in builds if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired")), None)
if not build:
    print("❌ لا يوجد بناء جاهز"); sys.exit(1)
ver = next((v for v in vers if v["attributes"]["appStoreState"] in EDITABLE), None)
first_release = not any(v["attributes"]["appStoreState"] in {"READY_FOR_SALE", "REPLACED_WITH_NEW_VERSION"} for v in vers)
if not ver:
    busy = [v for v in vers if v["attributes"]["appStoreState"] in {"WAITING_FOR_REVIEW", "IN_REVIEW", "PENDING_DEVELOPER_RELEASE", "PROCESSING_FOR_APP_STORE"}]
    if busy:
        print(f"⛔ BUSY — نسخة {busy[0]['attributes']['versionString']} حالتها {busy[0]['attributes']['appStoreState']}"); sys.exit(3)
    last = vers[0]["attributes"]["versionString"]
    p = [int(x) for x in last.split(".")] + [0, 0]
    nv = f"{p[0]}.{p[1]}.{p[2] + 1}"
    ver = call("POST", "/appStoreVersions", {"data": {"type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": nv},
        "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})["data"]
    print(f"✅ أُنشئت نسخة {nv}")
vid = ver["id"]
call("PATCH", f"/appStoreVersions/{vid}/relationships/build", {"data": {"type": "builds", "id": build["id"]}})
print(f"✅ رُبط البناء {build['attributes']['version']} بالنسخة {ver['attributes']['versionString']}")
if not first_release:
    for loc in call("GET", f"/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]:
        call("PATCH", f"/appStoreVersionLocalizations/{loc['id']}", {"data": {"type": "appStoreVersionLocalizations",
            "id": loc["id"], "attributes": {"whatsNew": WHATS_NEW}}})
    print("✅ أُضيف «ما الجديد»")
# إرسال المراجعة
sub = next((s for s in subs if s["attributes"].get("state") in ("READY_FOR_REVIEW", "UNRESOLVED_ISSUES")), None)
resubmit = bool(sub and sub["attributes"].get("state") == "UNRESOLVED_ISSUES")
if not sub:
    sub = call("POST", "/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
        "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})["data"]
if resubmit:
    for it in call("GET", f"/reviewSubmissions/{sub['id']}/items")["data"]:
        if it["attributes"].get("state") == "REJECTED":
            call("PATCH", f"/reviewSubmissionItems/{it['id']}", {"data": {"type": "reviewSubmissionItems", "id": it["id"],
                "attributes": {"resolved": True}}})
            print("✅ عُلّم العنصر المرفوض كمحلول")
if not resubmit: call("POST", "/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
    "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                      "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
call("PATCH", f"/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions", "id": sub["id"],
    "attributes": {"submitted": True}}})
print("✅ SUBMITTED — أُرسل التطبيق لمراجعة Apple")
