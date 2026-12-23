import 'package:flutter/material.dart';

import 'main.dart' show db, s, i, nowMs;

/// أوامر الشات — نفس أوامر الموقع بالحرف:
/// /نرد  /مايك  /خروج  /اخفاء  /هدية اسم  /clear (للإدارة)
class RoomCommands {
  RoomCommands({
    required this.roomId,
    required this.me,
    required this.myName,
    required this.myRole,
    required this.onMic,
    required this.onLeave,
    required this.onGift,
    required this.onClear,
    required this.snack,
  });

  final String roomId;
  final String me;
  final String myName;
  final String myRole;
  final void Function() onMic;
  final void Function() onLeave;
  final void Function(String username) onGift;
  final void Function() onClear;
  final void Function(String msg) snack;

  bool get _staff =>
      myRole == 'owner' || myRole == 'owneress' || myRole == 'admin' || myRole == 'moderator';

  /// بيرجع true لو النص كان أمر واتنفذ (فمافيش داعي يتبعت كرسالة).
  Future<bool> handle(String raw) async {
    final t = raw.trim();
    if (!t.startsWith('/')) return false;
    final c = t;
    final low = c.toLowerCase();

    if (c == '/نرد' || low == '/dice') {
      await _dice();
      return true;
    }
    if (c == '/مايك' || low == '/mic') {
      onMic();
      return true;
    }
    if (c == '/خروج' || low == '/leave') {
      onLeave();
      return true;
    }
    if (c == '/اخفاء' || low == '/hide') {
      await _hideLast();
      return true;
    }
    if (c == '/clear' || c == '/مسح') {
      if (!_staff) {
        snack('الأمر ده للإدارة بس');
        return true;
      }
      onClear();
      return true;
    }
    if (c.startsWith('/هدية') || low.startsWith('/gift')) {
      final nm = (c.startsWith('/هدية') ? c.replaceFirst('/هدية', '') : c.substring(5))
          .trim()
          .replaceFirst(RegExp(r'^@'), '')
          .toLowerCase();
      if (nm.isEmpty) {
        snack('اكتب: /هدية اسم_العضو');
        return true;
      }
      onGift(nm);
      return true;
    }
    if (low == '/help' || c == '/مساعدة') {
      snack('الأوامر: /نرد · /مايك · /خروج · /اخفاء · /هدية اسم' +
          (_staff ? ' · /clear' : ''));
      return true;
    }
    snack('أمر غير معروف');
    return true;
  }

  Future<void> _dice() async {
    try {
      final v = 1 + DateTime.now().microsecond % 6;
      await db.ref('rooms/$roomId/messages').push().set(<String, dynamic>{
        'uid': me,
        'name': myName.isEmpty ? 'عضو' : myName,
        'role': myRole.isEmpty ? 'member' : myRole,
        'type': 'dice',
        'text': '',
        'd': [v],
        'ts': nowMs(),
      });
      debugPrint('CMD_DICE v=$v');
    } catch (e) {
      snack('النرد مشتغلش');
    }
  }

  Future<void> _hideLast() async {
    try {
      final snap = await db.ref('rooms/$roomId/messages').limitToLast(40).get();
      final v = snap.value;
      if (v is! Map) return;
      String? key;
      var best = 0;
      for (final e in v.entries) {
        final m = e.value;
        if (m is! Map) continue;
        if (s(m['uid']) != me) continue;
        final ts = i(m['ts']);
        if (ts >= best) {
          best = ts;
          key = e.key.toString();
        }
      }
      if (key == null) {
        snack('مفيش رسالة ليك تختفي');
        return;
      }
      await db.ref('rooms/$roomId/messages/$key').remove();
      debugPrint('CMD_HIDE key=$key');
    } catch (_) {
      snack('مش قادر أخفي الرسالة');
    }
  }
}
