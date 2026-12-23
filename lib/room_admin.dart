import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'admin_panel.dart';

const Color _kCard = Color(0xFF1B1030);
const Color _kCard2 = Color(0xFF2A1A47);
const Color _kText = Color(0xFFF3EEFF);
const Color _kMuted = Color(0xFF9C90B8);
const Color _kAccent = Color(0xFF7C4DFF);

String _s(dynamic v) => v == null ? '' : v.toString();
bool _b(dynamic v) => v == true;


/// سجل مواقع عناصر الشيت عشان سكربت التصوير يلاقيها
final GlobalKey _crNameK = GlobalKey();
final GlobalKey _crPassK = GlobalKey();
final GlobalKey _crSaveK = GlobalKey();
final GlobalKey _rsNameK = GlobalKey();
final GlobalKey _rsPassK = GlobalKey();
final GlobalKey _rsSaveK = GlobalKey();
final GlobalKey _rsAdminK = GlobalKey();
final GlobalKey _lkFieldK = GlobalKey();
final GlobalKey _lkOkK = GlobalKey();
Timer? _rectTimer;

void _startRectLog(BuildContext ctx, Map<String, GlobalKey> keys) {
  _rectTimer?.cancel();
  final dpr = MediaQuery.of(ctx).devicePixelRatio;
  _rectTimer = Timer.periodic(const Duration(seconds: 2), (_) {
    keys.forEach((tag, gk) {
      final b = gk.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) return;
      final o = b.localToGlobal(Offset.zero);
      // ignore: avoid_print
      print('$tag x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
          'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
    });
  });
}

void _stopRectLog() {
  _rectTimer?.cancel();
  _rectTimer = null;
}

/// SHA-256 مطابق للي الموقع بيستخدمه: sha256(pass + "|" + roomId)
String sha256Hex(String input) {
  const k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;
  final h = <int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
  ];
  final msg = <int>[...utf8.encode(input), 0x80];
  while (msg.length % 64 != 56) {
    msg.add(0);
  }
  final bits = (utf8.encode(input).length) * 8;
  for (var i = 7; i >= 0; i--) {
    msg.add((bits >> (i * 8)) & 0xff);
  }
  final w = List<int>.filled(64, 0);
  for (var off = 0; off < msg.length; off += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = (msg[off + i * 4] << 24) |
          (msg[off + i * 4 + 1] << 16) |
          (msg[off + i * 4 + 2] << 8) |
          msg[off + i * 4 + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var i = 0; i < 64; i++) {
      final S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (hh + S1 + ch + k[i] + w[i]) & 0xffffffff;
      final S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final mj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (S0 + mj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h[0] = (h[0] + a) & 0xffffffff;
    h[1] = (h[1] + b) & 0xffffffff;
    h[2] = (h[2] + c) & 0xffffffff;
    h[3] = (h[3] + d) & 0xffffffff;
    h[4] = (h[4] + e) & 0xffffffff;
    h[5] = (h[5] + f) & 0xffffffff;
    h[6] = (h[6] + g) & 0xffffffff;
    h[7] = (h[7] + hh) & 0xffffffff;
  }
  final out = StringBuffer();
  for (final v in h) {
    out.write(v.toRadixString(16).padLeft(8, '0'));
  }
  return out.toString();
}

/// الغرف اللي اتفتحت بكلمة سر في الجلسة الحالية
final Set<String> _unlocked = <String>{};

/// بيتأكد إن الغرفة مفتوحة: بيسأل الباسورد لو محتاجة، وبيقارن بالهاش بتاع الموقع
Future<bool> ensureRoomUnlocked(
  BuildContext context, {
  required String roomId,
  required String roomName,
  required String passHash,
  required bool isStaff,
}) async {
  if (passHash.isEmpty) return true;
  if (isStaff) {
    // ignore: avoid_print
    print('PASS_STAFF_BYPASS $roomId');
    return true;
  }
  if (_unlocked.contains('$roomId:$passHash')) return true;
  final ctrl = TextEditingController();
  WidgetsBinding.instance.addPostFrameCallback(
      (_) => _startRectLog(context, {'LOCK_FIELD': _lkFieldK, 'LOCK_OK': _lkOkK}));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _kCard,
      title: Text('غرفة مقفولة', style: const TextStyle(color: _kText)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('الغرفة «$roomName» محتاجة باسورد',
              style: const TextStyle(color: _kMuted, fontSize: 13)),
          const SizedBox(height: 10),
          TextField(
            key: _lkFieldK,
            controller: ctrl,
            obscureText: true,
            autofocus: true,
            style: const TextStyle(color: _kText),
            decoration: const InputDecoration(hintText: 'كلمة السر'),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('LOCK_CANCEL'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          key: _lkOkK,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('دخول'),
        ),
      ],
    ),
  );
  _stopRectLog();
  if (ok != true) {
    // ignore: avoid_print
    print('PASS_CANCELLED $roomId');
    return false;
  }
  final given = ctrl.text.trim();
  final hash = sha256Hex('$given|$roomId');
  if (hash == passHash) {
    _unlocked.add('$roomId:$passHash');
    // ignore: avoid_print
    print('PASS_OK $roomId');
    return true;
  }
  // ignore: avoid_print
  print('PASS_FAIL $roomId');
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('الباسورد غلط')));
  }
  return false;
}

String _newRoomId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final r = Random();
  return 'room_${List.generate(6, (_) => chars[r.nextInt(chars.length)]).join()}';
}

/// إنشاء غرفة — للإدارة بس، بنفس شكل عقدة الموقع
Future<void> showCreateRoomSheet(BuildContext context,
    {required String uid, required int order}) async {
  final name = TextEditingController();
  final topic = TextEditingController();
  final pass = TextEditingController();
  String type = 'public';
  WidgetsBinding.instance.addPostFrameCallback((_) => _startRectLog(context, {
        'CR_NAME': _crNameK,
        'CR_PASS': _crPassK,
        'CR_SAVE': _crSaveK,
      }));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _kCard,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('غرفة جديدة',
                style: TextStyle(
                    color: _kText, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              key: _crNameK,
              controller: name,
              style: const TextStyle(color: _kText),
              decoration: const InputDecoration(hintText: 'اسم الغرفة'),
            ),
            TextField(
              key: const ValueKey('CR_TOPIC'),
              controller: topic,
              style: const TextStyle(color: _kText),
              decoration: const InputDecoration(hintText: 'الموضوع (اختياري)'),
            ),
            TextField(
              key: _crPassK,
              controller: pass,
              style: const TextStyle(color: _kText),
              decoration:
                  const InputDecoration(hintText: 'باسورد (سيبه فاضي لو مفتوحة)'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('النوع: ', style: TextStyle(color: _kMuted)),
                ChoiceChip(
                  key: const ValueKey('CR_PUBLIC'),
                  label: const Text('عامة'),
                  selected: type == 'public',
                  onSelected: (_) => setSt(() => type = 'public'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  key: const ValueKey('CR_VIP'),
                  label: const Text('VIP'),
                  selected: type == 'vip',
                  onSelected: (_) => setSt(() => type = 'vip'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: _crSaveK,
              onPressed: () async {
                final nm = name.text.trim();
                if (nm.length < 2) return;
                final id = _newRoomId();
                final node = <String, dynamic>{
                  'name': nm,
                  'icon': '💬',
                  'desc': '',
                  'topic': topic.text.trim(),
                  'order': order,
                  'type': type,
                  'chatOff': false,
                  'createdAt': DateTime.now().millisecondsSinceEpoch,
                  'createdBy': uid,
                };
                final p = pass.text.trim();
                if (p.isNotEmpty) node['passHash'] = sha256Hex('$p|$id');
                try {
                  await FirebaseDatabase.instance.ref('rooms/$id').set(node);
                  // ignore: avoid_print
                  print('ROOM_CREATE_OK $id pass=${p.isEmpty ? 0 : 1} type=$type');
                } catch (e) {
                  // ignore: avoid_print
                  print('ROOM_CREATE_ERR $e');
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('إنشاء'),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    ),
  );
  _stopRectLog();
}

/// إعدادات الغرفة — للمالك/الإدارة
Future<void> showRoomSettingsSheet(
  BuildContext context, {
  required String roomId,
  required Map<String, dynamic> room,
}) async {
  String myRole = _s(room['__myRole']);
  if (myRole.isEmpty) {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final snap = await FirebaseDatabase.instance.ref('users/$uid/role').get();
        myRole = _s(snap.value);
      }
    } catch (_) {}
  }
  final name = TextEditingController(text: _s(room['name']));
  final topic = TextEditingController(text: _s(room['topic']));
  final pass = TextEditingController();
  String type = _s(room['type']).isEmpty ? 'public' : _s(room['type']);
  bool chatOff = _b(room['chatOff']);
  final hasPass = _s(room['passHash']).isNotEmpty;
  WidgetsBinding.instance.addPostFrameCallback((_) => _startRectLog(context, {
        'RSET_NAME': _rsNameK,
        'RSET_PASS': _rsPassK,
        'RSET_SAVE': _rsSaveK,
        'ADMIN_PANEL_BTN': _rsAdminK,
      }));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _kCard,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('إعدادات «${_s(room['name'])}»',
                style: const TextStyle(
                    color: _kText, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              key: _rsNameK,
              controller: name,
              style: const TextStyle(color: _kText),
              decoration: const InputDecoration(hintText: 'اسم الغرفة'),
            ),
            TextField(
              key: const ValueKey('RSET_TOPIC'),
              controller: topic,
              style: const TextStyle(color: _kText),
              decoration: const InputDecoration(hintText: 'الموضوع'),
            ),
            TextField(
              key: _rsPassK,
              controller: pass,
              obscureText: true,
              style: const TextStyle(color: _kText),
              decoration: InputDecoration(
                  hintText: hasPass
                      ? 'باسورد جديد (سيبه فاضي لو مش عايز تغيّره)'
                      : 'حط باسورد لقفل الغرفة'),
            ),
            Row(
              children: [
                const Text('النوع: ', style: TextStyle(color: _kMuted)),
                ChoiceChip(
                  key: const ValueKey('RSET_PUBLIC'),
                  label: const Text('عامة'),
                  selected: type == 'public',
                  onSelected: (_) => setSt(() => type = 'public'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  key: const ValueKey('RSET_VIP'),
                  label: const Text('VIP'),
                  selected: type == 'vip',
                  onSelected: (_) => setSt(() => type = 'vip'),
                ),
              ],
            ),
            SwitchListTile(
              key: const ValueKey('RSET_CHATOFF'),
              contentPadding: EdgeInsets.zero,
              title: const Text('قفل الشات',
                  style: TextStyle(color: _kText, fontSize: 13)),
              value: chatOff,
              onChanged: (v) => setSt(() => chatOff = v),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: _rsSaveK,
                    onPressed: () async {
                      final upd = <String, dynamic>{
                        'name': name.text.trim().isEmpty
                            ? _s(room['name'])
                            : name.text.trim(),
                        'topic': topic.text.trim(),
                        'type': type,
                        'chatOff': chatOff,
                      };
                      final p = pass.text.trim();
                      if (p.isNotEmpty) {
                        upd['passHash'] = sha256Hex('$p|$roomId');
                      }
                      try {
                        await FirebaseDatabase.instance
                            .ref('rooms/$roomId')
                            .update(upd);
                        // ignore: avoid_print
                        print('RSET_SAVE_OK $roomId type=$type '
                            'pass=${p.isEmpty ? (hasPass ? 1 : 0) : 1} '
                            'chatOff=$chatOff');
                      } catch (e) {
                        // ignore: avoid_print
                        print('RSET_SAVE_ERR $e');
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('حفظ'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  key: const ValueKey('RSET_UNLOCK'),
                  onPressed: hasPass
                      ? () async {
                          try {
                            await FirebaseDatabase.instance
                                .ref('rooms/$roomId/passHash')
                                .remove();
                            // ignore: avoid_print
                            print('RSET_UNLOCK_OK $roomId');
                          } catch (e) {
                            // ignore: avoid_print
                            print('RSET_UNLOCK_ERR $e');
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        }
                      : null,
                  child: const Text('شيل القفل'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const ValueKey('RSET_DELETE'),
              onPressed: () async {
                final sure = await showDialog<bool>(
                  context: ctx,
                  builder: (c2) => AlertDialog(
                    backgroundColor: _kCard,
                    title: const Text('حذف الغرفة؟',
                        style: TextStyle(color: _kText)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.of(c2).pop(false),
                          child: const Text('لا')),
                      FilledButton(
                          key: const ValueKey('RSET_DELETE_YES'),
                          onPressed: () => Navigator.of(c2).pop(true),
                          child: const Text('احذف')),
                    ],
                  ),
                );
                if (sure != true) return;
                try {
                  await FirebaseDatabase.instance.ref('rooms/$roomId').remove();
                  // ignore: avoid_print
                  print('ROOM_DELETE_OK $roomId');
                } catch (e) {
                  // ignore: avoid_print
                  print('ROOM_DELETE_ERR $e');
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('حذف الغرفة',
                  style: TextStyle(color: Color(0xFFFF6B6B))),
            ),
            const SizedBox(height: 10),
            if (_isStaffRole(myRole))
              ListTile(
                key: _rsAdminK,
                tileColor: _kCard2,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.admin_panel_settings, color: _kAccent),
                title: const Text('لوحة الإدارة',
                    style: TextStyle(color: _kText, fontSize: 14)),
                subtitle: const Text('أعضاء، رتب، كتم، حظر، بوتات',
                    style: TextStyle(color: _kMuted, fontSize: 11)),
                trailing: const Icon(Icons.chevron_left, color: _kMuted),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showAdminPanel(context,
                      roomId: roomId, room: room, myRole: myRole);
                },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    ),
  );
  _stopRectLog();
}

/// زر وإعدادات في شريط الغرفة
class RoomSettingsButton extends StatelessWidget {
  const RoomSettingsButton(
      {super.key, required this.roomId, required this.room});
  static final GlobalKey rectKey = GlobalKey();
  final String roomId;
  final Map<String, dynamic> room;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: rectKey,
      tooltip: 'إعدادات الغرفة',
      icon: const Icon(Icons.settings, color: Colors.white),
      onPressed: () => showRoomSettingsSheet(context, roomId: roomId, room: room),
    );
  }
}

/// علامة القفل على الغرفة في القائمة
class RoomLockBadge extends StatelessWidget {
  const RoomLockBadge({super.key, required this.locked});
  final bool locked;

  @override
  Widget build(BuildContext context) {
    if (!locked) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.only(left: 6),
      child: Icon(Icons.lock, size: 15, color: _kMuted),
    );
  }
}

const Color kAccentColor = _kAccent;
const Color kCard2Color = _kCard2;


bool _isStaffRole(String r) =>
    r == 'owner' || r == 'owneress' || r == 'admin' || r == 'moderator';
