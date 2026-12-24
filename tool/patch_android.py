#!/usr/bin/env python3
"""Patch the generated Android project before building.

Runs inside GitHub Actions after `flutter create` generates android/.
- Arabic launcher name
- INTERNET permission (needed for the release APK; Flutter only adds it to debug)
- minSdk 23 (Firebase Auth requirement)
- release build signed with the debug key (installable by tapping the file)
"""
import glob
import re


def read(path):
    with open(path, encoding='utf-8') as f:
        return f.read()


def write(path, text):
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


changed = []

manifest = 'android/app/src/main/AndroidManifest.xml'
s = read(manifest)
s = re.sub(r'android:label="[^"]*"', 'android:label="شات قروب العواطلية"', s, count=1)
for perm in ('android.permission.INTERNET', 'android.permission.RECORD_AUDIO',
             'android.permission.MODIFY_AUDIO_SETTINGS'):
    if perm not in s:
        s = s.replace('<application',
                      '<uses-permission android:name="%s"/>\n    <application' % perm,
                      1)
write(manifest, s)
changed.append(manifest)

for path in glob.glob('android/app/build.gradle*'):
    t = read(path)
    orig = t
    t = t.replace('minSdk = flutter.minSdkVersion', 'minSdk = 23')
    t = t.replace('minSdkVersion flutter.minSdkVersion', 'minSdkVersion 23')
    # lint بيكراش على firebase_core مع نسخة AGP دي، فبنقفله للـrelease
    if 'checkReleaseBuilds' not in t:
        if path.endswith('.kts'):
            t = t.replace('android {',
                          'android {\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }',
                          1)
        else:
            t = t.replace('android {',
                          'android {\n    lintOptions {\n        checkReleaseBuilds false\n        abortOnError false\n    }',
                          1)
    if path.endswith('.kts'):
        if 'signingConfigs.getByName("debug")' not in t:
            t = t.replace('release {',
                          'release {\n            signingConfig = signingConfigs.getByName("debug")',
                          1)
    else:
        if 'signingConfig signingConfigs.debug' not in t:
            t = t.replace('release {',
                          'release {\n            signingConfig signingConfigs.debug',
                          1)

    # فلترة الأبيس اللي بتدخل جوه الـAPK على حسب --target-platform
    # من غيرها الـplugins (زي webrtc) بتحط مكتبات x86_64 جوه الفايل العام، وده وزن ميّت
    if 'target-platform' not in t:
        m = re.search(r'^([ \t]*)defaultConfig\s*\{', t, re.M)
        if not m:
            raise SystemExit('defaultConfig not found in ' + path)
        ind = m.group(1)
        if path.endswith('.kts'):
            block = (
                ind + 'defaultConfig {\n'
                + ind + '    val _tp = (project.findProperty("target-platform") ?: "").toString()\n'
                + ind + '    val _abiMap = mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64", "android-x86" to "x86")\n'
                + ind + '    val _abis = _tp.split(",").mapNotNull { _abiMap[it.trim()] }\n'
                + ind + '    if (_abis.isNotEmpty()) { println("ABI filter from target-platform: $_abis"); ndk { abiFilters.addAll(_abis) } }\n'
            )
        else:
            block = (
                ind + 'defaultConfig {\n'
                + ind + '    def _tp = (project.findProperty("target-platform") ?: "").toString()\n'
                + ind + '    def _abiMap = ["android-arm": "armeabi-v7a", "android-arm64": "arm64-v8a", "android-x64": "x86_64", "android-x86": "x86"]\n'
                + ind + '    def _abis = _tp.split(",").collect { _abiMap[it.trim()] }.findAll { it != null }\n'
                + ind + '    if (_abis) { println "ABI filter from target-platform: $_abis"; ndk { abiFilters.addAll(_abis) } }\n'
            )
        t = t[:m.start()] + block + t[m.end():]
        if 'target-platform' not in t:
            raise SystemExit('target-platform injection failed for ' + path)
    if t != orig:
        write(path, t)
        changed.append(path)

print('patched:')
for c in changed:
    print(' -', c)
