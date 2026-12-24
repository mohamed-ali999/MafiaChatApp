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

    # فلترة الأبيس اللي بتدخل جوه الـAPK (بيتحكم فيها الوركفلو عن طريق ABI_FILTERS)
    # من غيرها الـplugins (زي webrtc) بتحط مكتبات x86_64 جوه الفايل العام، وده وزن ميّت
    if 'ABI_FILTERS' not in t:
        m = re.search(r'^([ \t]*)defaultConfig\s*\{', t, re.M)
        if not m:
            raise SystemExit('defaultConfig not found in ' + path)
        ind = m.group(1)
        if path.endswith('.kts'):
            block = (
                ind + 'defaultConfig {\n'
                + ind + '    val _abi = System.getenv("ABI_FILTERS")\n'
                + ind + '    if (!_abi.isNullOrBlank()) { ndk { abiFilters.addAll(_abi.split(",")) } }\n'
            )
        else:
            block = (
                ind + 'defaultConfig {\n'
                + ind + '    def _abi = System.getenv("ABI_FILTERS")\n'
                + ind + '    if (_abi) { ndk { abiFilters.addAll(_abi.split(",").toList()) } }\n'
            )
        t = t[:m.start()] + block + t[m.end():]
        if 'ABI_FILTERS' not in t:
            raise SystemExit('ABI_FILTERS injection failed for ' + path)
    if t != orig:
        write(path, t)
        changed.append(path)

print('patched:')
for c in changed:
    print(' -', c)
