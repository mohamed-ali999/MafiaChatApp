import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'main.dart'
    show
        db,
        s,
        kAccent,
        kCard,
        kCard2,
        kText,
        kMuted,
        Avatar,
        decodeDataUrl,
        pickImageData;

/// تعديل الملف الشخصي — نفس حقول «حسابي» في الموقع:
/// users/{uid}/name و status و avatar (صورة base64 data URL).
Future<bool> showEditProfile(
  BuildContext context, {
  required String uid,
  required Map<String, dynamic> prof,
}) async {
  final nameC = TextEditingController(text: s(prof['name']));
  final statusC = TextEditingController(text: s(prof['status']));
  var avatar = s(prof['avatar']);
  var busy = false;
  var err = '';
  final kName = GlobalKey(), kStatus = GlobalKey(), kSave = GlobalKey(), kAvatarBtn = GlobalKey();

  final ok = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (ctx) {
      Timer.periodic(const Duration(seconds: 2), (t) {
        if (!ctx.mounted) {
          t.cancel();
          return;
        }
        final dpr = MediaQuery.of(ctx).devicePixelRatio;
        for (final e in {
          'PROF_NAME': kName,
          'PROF_STATUS': kStatus,
          'PROF_SAVE': kSave,
          'PROF_AVATAR': kAvatarBtn
        }.entries) {
          final b = e.value.currentContext?.findRenderObject() as RenderBox?;
          if (b == null || !b.hasSize || b.size.width < 5) continue;
          final o = b.localToGlobal(Offset.zero);
          debugPrint('${e.key} x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
              'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
        }
      });
      return StatefulBuilder(
      builder: (ctx2, setState) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx2).viewInsets.bottom,
            left: 14,
            right: 14,
            top: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('تعديل الملف',
                style: TextStyle(
                    color: kText, fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: decodeDataUrl(avatar) != null
                        ? Image.memory(decodeDataUrl(avatar)!, fit: BoxFit.cover)
                        : Avatar(
                            uid: uid,
                            name: s(prof['name']),
                            role: s(prof['role']),
                            size: 64),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  key: kAvatarBtn,
                  style: FilledButton.styleFrom(backgroundColor: kCard2),
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() => busy = true);
                          final data = await pickImageData(maxWidth: 512, quality: 72);
                          setState(() => busy = false);
                          if (data == null) return;
                          if (data.startsWith('ERR:')) {
                            setState(() => err = data == 'ERR:big'
                                ? 'الصورة كبيرة — جرّب صورة أصغر'
                                : 'مش عارف أفتح الصورة');
                            return;
                          }
                          setState(() {
                            avatar = data;
                            err = '';
                          });
                        },
                  child: const Text('تغيير الصورة'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: kName,
              controller: nameC,
              style: const TextStyle(color: kText, fontSize: 13.5),
              decoration: const InputDecoration(
                  labelText: 'الاسم', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              key: kStatus,
              controller: statusC,
              style: const TextStyle(color: kText, fontSize: 13.5),
              decoration: const InputDecoration(
                  labelText: 'الحالة', border: OutlineInputBorder()),
            ),
            if (err.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(err,
                    style: const TextStyle(
                        color: Color(0xFFF87171), fontSize: 11.5)),
              ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: kSave,
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: busy
                    ? null
                    : () async {
                        final name = nameC.text.trim();
                        if (name.length < 2) {
                          setState(() => err = 'الاسم قصير');
                          return;
                        }
                        setState(() {
                          busy = true;
                          err = '';
                        });
                        try {
                          final patch = <String, dynamic>{
                            'name': name.length > 24 ? name.substring(0, 24) : name,
                            'status': statusC.text.trim().length > 60
                                ? statusC.text.trim().substring(0, 60)
                                : statusC.text.trim(),
                          };
                          if (avatar.isNotEmpty) patch['avatar'] = avatar;
                          await db.ref('users/$uid').update(patch);
                          debugPrint(
                              'PROFILE_SAVE_OK name=$name statuslen=${patch['status'].toString().length} avatarlen=${avatar.length}');
                          if (ctx2.mounted) Navigator.pop(ctx2, true);
                        } catch (e) {
                          debugPrint('PROFILE_SAVE_ERR $e');
                          setState(() {
                            busy = false;
                            err = 'الحفظ مافيش: $e';
                          });
                        }
                      },
                child: const Text('حفظ'),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
      );
    },
  );
  return ok == true;
}
