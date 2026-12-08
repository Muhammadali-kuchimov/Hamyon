#!/usr/bin/env python3
"""
Hamyon — platforma papkalarini yaratish va sozlash (bir marta ishga tushiring).

    python tool/setup.py

Nima qiladi:
  1. `flutter create` bilan android/ va ios/ papkalarini yaratadi (lib/ ga tegmaydi)
  2. Android: ruxsatlar, eslatma qabul qiluvchilari, nutqni aniqlash so'rovi,
     desugaring, lint o'chirish (ilova va barcha plaginlar uchun)
  3. iOS: mikrofon, nutq, kamera, galereya ruxsat matnlari
  4. flutter pub get
Qayta ishga tushirish xavfsiz — allaqachon qo'shilgan narsalar takrorlanmaydi.
"""
import os
import plistlib
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP_NAME = "Hamyon"
DESUGAR = "com.android.tools:desugar_jdk_libs:2.1.4"

PERMISSIONS = [
    "android.permission.INTERNET",
    "android.permission.RECORD_AUDIO",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.VIBRATE",
]

RECEIVERS = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""

SPEECH_QUERY = """        <intent>
            <action android:name="android.speech.RecognitionService" />
        </intent>
"""

# Ilovaning o'z moduli uchun lint sozlamasi
LINT_KTS = """
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }
"""

LINT_GROOVY = """
    lint {
        checkReleaseBuilds false
        abortOnError false
    }
"""

# Barcha modullar (plaginlar ham) uchun: lint task'larini butunlay o'chirish.
# Plaginlar (masalan image_picker_android) o'z modullarida lint ishga tushiradi
# va u Java versiyasi bilan mos kelmay qulaydi. taskGraph.whenReady barcha
# task'lar ro'yxati tayyor bo'lgandan keyin ishlaydi, shuning uchun kech
# ro'yxatdan o'tgan lint task'lari ham o'chadi.
ROOT_LINT_KTS = """
// LINT_DISABLED: plaginlardagi lint Java versiyasi bilan mos kelmay qulaydi
gradle.taskGraph.whenReady {
    allTasks.forEach { task ->
        if (task.name.startsWith("lintVital") ||
            task.name.startsWith("lintAnalyze") ||
            task.name.startsWith("lintReport") ||
            task.name.startsWith("lintFix")) {
            task.enabled = false
        }
    }
}
"""

ROOT_LINT_GROOVY = """
// LINT_DISABLED: plaginlardagi lint Java versiyasi bilan mos kelmay qulaydi
gradle.taskGraph.whenReady { graph ->
    graph.allTasks.each { task ->
        if (task.name.startsWith("lintVital") ||
            task.name.startsWith("lintAnalyze") ||
            task.name.startsWith("lintReport") ||
            task.name.startsWith("lintFix")) {
            task.enabled = false
        }
    }
}
"""

IOS_KEYS = {
    "NSMicrophoneUsageDescription": "Xarajat va vazifalarni ovoz bilan qo'shish uchun mikrofon kerak.",
    "NSSpeechRecognitionUsageDescription": "Aytganingizni matnga aylantirib, yozuv yaratish uchun.",
    "NSCameraUsageDescription": "Chekni suratga olib, summani avtomatik aniqlash uchun.",
    "NSPhotoLibraryUsageDescription": "Galereyadagi chek yoki to'lov skrinshotini tanlash uchun.",
}


def run(cmd):
    print("$", " ".join(cmd))
    exe = shutil.which(cmd[0])
    if exe is None:
        sys.exit(f"'{cmd[0]}' topilmadi. Flutter o'rnatilganini va PATH'da ekanini tekshiring: https://docs.flutter.dev/get-started/install")
    subprocess.run([exe] + cmd[1:], cwd=ROOT, check=True)


def patch_gradle_kts(s: str) -> str:
    if "isCoreLibraryDesugaringEnabled" not in s:
        s = s.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    if "checkReleaseBuilds" not in s:
        s = s.replace("android {", "android {" + LINT_KTS, 1)
    if DESUGAR not in s:
        s = s.rstrip() + f'\n\ndependencies {{\n    coreLibraryDesugaring("{DESUGAR}")\n}}\n'
    return s


def patch_gradle_groovy(s: str) -> str:
    if "coreLibraryDesugaringEnabled" not in s:
        s = s.replace("compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true", 1)
    if "checkReleaseBuilds" not in s:
        s = s.replace("android {", "android {" + LINT_GROOVY, 1)
    if DESUGAR not in s:
        s = s.rstrip() + f"\n\ndependencies {{\n    coreLibraryDesugaring '{DESUGAR}'\n}}\n"
    return s


def patch_root_gradle_kts(s: str) -> str:
    if "LINT_DISABLED" not in s:
        s = s.rstrip() + "\n" + ROOT_LINT_KTS
    return s


def patch_root_gradle_groovy(s: str) -> str:
    if "LINT_DISABLED" not in s:
        s = s.rstrip() + "\n" + ROOT_LINT_GROOVY
    return s


def patch_manifest(s: str) -> str:
    for p in PERMISSIONS:
        if p not in s:
            s = s.replace("<application", f'<uses-permission android:name="{p}" />\n    <application', 1)
    s = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', s, count=1)
    if "usesCleartextTraffic" not in s:
        # Lokal tarmoqdagi http:// serverni sinash uchun. Productionda https ishlating.
        s = s.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
    if "ScheduledNotificationReceiver" not in s:
        s = s.replace("</application>", RECEIVERS + "    </application>", 1)
    if "android.speech.RecognitionService" not in s:
        if "<queries>" in s:
            s = s.replace("<queries>", "<queries>\n" + SPEECH_QUERY, 1)
        else:
            s = s.replace("</manifest>", "    <queries>\n" + SPEECH_QUERY + "    </queries>\n</manifest>", 1)
    return s


def patch_plist(path: str):
    with open(path, "rb") as f:
        pl = plistlib.load(f)
    changed = False
    for k, v in IOS_KEYS.items():
        if k not in pl:
            pl[k] = v
            changed = True
    if pl.get("CFBundleDisplayName") != APP_NAME:
        pl["CFBundleDisplayName"] = APP_NAME
        changed = True
    if changed:
        with open(path, "wb") as f:
            plistlib.dump(pl, f)


def patch_file(path, fn):
    with open(path, encoding="utf-8") as f:
        old = f.read()
    new = fn(old)
    if new != old:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        print("  ✓", os.path.relpath(path, ROOT))
    else:
        print("  =", os.path.relpath(path, ROOT), "(o'zgarish shart emas)")


def copy_icons():
    src = os.path.join(ROOT, "assets", "icon")
    n = 0
    for dpi in ["mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"]:
        dst = os.path.join(ROOT, "android", "app", "src", "main", "res", f"mipmap-{dpi}", "ic_launcher.png")
        if os.path.isdir(os.path.dirname(dst)):
            shutil.copyfile(os.path.join(src, f"android_{dpi}.png"), dst)
            n += 1
    ios_dir = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    if os.path.isdir(ios_dir):
        for f in os.listdir(ios_dir):
            if f.endswith(".png") and os.path.exists(os.path.join(src, f)):
                shutil.copyfile(os.path.join(src, f), os.path.join(ios_dir, f))
                n += 1
    print(f"  ✓ ilova ikonkasi ({n} fayl)")


def main():
    run(["flutter", "create", "--org", "uz", "--project-name", "hamyon", "--platforms", "android,ios", "."])
    print("Sozlanmoqda:")

    android_dir = os.path.join(ROOT, "android")
    app = os.path.join(android_dir, "app")

    # 1. Ilova moduli (desugaring + lint)
    kts, groovy = os.path.join(app, "build.gradle.kts"), os.path.join(app, "build.gradle")
    if os.path.exists(kts):
        patch_file(kts, patch_gradle_kts)
    elif os.path.exists(groovy):
        patch_file(groovy, patch_gradle_groovy)

    # 2. Ildiz Gradle fayli: barcha modullar (plaginlar) uchun lint o'chirish
    root_kts = os.path.join(android_dir, "build.gradle.kts")
    root_groovy = os.path.join(android_dir, "build.gradle")
    if os.path.exists(root_kts):
        patch_file(root_kts, patch_root_gradle_kts)
    elif os.path.exists(root_groovy):
        patch_file(root_groovy, patch_root_gradle_groovy)
    else:
        print("  ! android/build.gradle(.kts) topilmadi — lint o'chirilmadi")

    # 3. Manifest
    patch_file(os.path.join(app, "src", "main", "AndroidManifest.xml"), patch_manifest)

    copy_icons()
    plist = os.path.join(ROOT, "ios", "Runner", "Info.plist")
    if os.path.exists(plist):
        patch_plist(plist)
        print("  ✓ ios/Runner/Info.plist")
    run(["flutter", "pub", "get"])
    print("\nTayyor! APK uchun:  flutter build apk --release")


if __name__ == "__main__":
    main()
