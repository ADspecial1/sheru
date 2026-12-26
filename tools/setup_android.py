#!/usr/bin/env python3
"""Put Sheru's native parts back into android/build. Run after every "Install Android Build Template":
that button wipes them (it silently killed Analytics, Crashlytics and Billing in v0.35 + v0.36).
    python3 tools/setup_android.py            # safe to run again
    python3 tools/setup_android.py --check    # exit 1 if anything is missing (run before a release build)
"""
import os, shutil, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, DST = os.path.join(ROOT, "tools/android_src"), os.path.join(ROOT, "android/build")
JAVA = os.path.join(DST, "src/main/java/com/godot/game")
PLUGINS = ["SheruAnalytics", "SheruLogin", "SheruBilling"]
META = "".join('        <meta-data android:name="org.godotengine.plugin.v2.%s" android:value="com.godot.game.%s" />\n' % (p, p) for p in PLUGINS)
DEPS = '''
    // SHERU (tools/setup_android.py)
    implementation platform("com.google.firebase:firebase-bom:33.7.0")
    implementation "com.google.firebase:firebase-analytics"
    implementation "com.google.firebase:firebase-crashlytics-ndk"
    implementation "com.android.billingclient:billing:8.0.0"
    implementation "androidx.credentials:credentials:1.3.0"
    implementation "androidx.credentials:credentials-play-services-auth:1.3.0"
    implementation "com.google.android.libraries.identity.googleid:googleid:1.1.1"
'''
PLUG = """    id 'com.google.gms.google-services' version '4.4.2'
    id 'com.google.firebase.crashlytics' version '3.0.2'
"""
EDITS = [   # file, marker that proves it is in, text to find, text put after it
    ("src/main/AndroidManifest.xml", "plugin.v2.SheruLogin", 'tools:ignore="GoogleAppIndexingWarning" >\n', META),
    ("build.gradle", "google-services", "    id 'org.jetbrains.kotlin.android'\n", PLUG),
    ("build.gradle", "// SHERU", 'implementation "androidx.documentfile:documentfile:$versions.documentfileVersion"\n', DEPS),
]
check, bad = "--check" in sys.argv, []
for f in [p + ".java" for p in PLUGINS] + ["google-services.json"]:
    a, b = os.path.join(SRC, f), os.path.join(JAVA if f.endswith(".java") else DST, f)
    if check:
        if not os.path.exists(b) or open(a).read() != open(b).read():
            bad.append(f)
    else:
        shutil.copy(a, b)
for f, mark, find, add in EDITS:
    p = os.path.join(DST, f)
    s = open(p).read()
    if mark in s:
        continue
    if check:
        bad.append(f + ": " + mark)
        continue
    assert s.count(find) == 1, "template changed: %s has no unique %r" % (f, find)
    open(p, "w").write(s.replace(find, find + add))
if bad:
    sys.exit("MISSING in android/build: " + ", ".join(bad) + "  →  run tools/setup_android.py")
print("android/build OK: " + ", ".join(PLUGINS) + ", Firebase, Crashlytics")
