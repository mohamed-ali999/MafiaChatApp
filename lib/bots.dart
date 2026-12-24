import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'bots_data.dart';
import 'main.dart' show db, s, i, nowMs;

/// بوتات الموقع: الترحيب، الأذكار، والقرآن — نفس منطق الموقع بالحرف.
///
/// - الترحيب: لما عضو جديد يظهر في الغرفة، البوت يبعت رسالة ترحيب
///   (uid = bot_welcome) بنفس قوالب الموقع.
/// - الأذكار: كل ٤٥ ثانية، لو فيه ناس في الغرفة وآخر رسالة بشرية أقل من
///   ١٠ دقايق، وبفاصل settings.athkar.intervalMin، يبعت ذكر
///   (uid = bot_athkar) ويسجل athkarLast/{room}.
/// - القرآن: كل ٣٠ ثانية، لو rooms/{room}/quran.on، واللي معاه أصغر uid
///   في الغرفة هو اللي يبعت (زي الموقع)، وبفاصل quran.every ثانية.
class RoomBots {
  RoomBots({
    required this.roomId,
    required this.me,
    required this.myName,
    required this.myRole,
    required this.roomName,
  });

  final String roomId;
  final String me;
  final String myName;
  final String myRole;
  final String roomName;

  Timer? _athkarTimer;
  Timer? _quranTimer;
  StreamSubscription? _presSub;
  StreamSubscription? _msgSub;
  StreamSubscription? _settingsSub;

  final Set<String> _welcomed = <String>{};
  final Set<String> _present = <String>{};
  Map<String, dynamic> _settings = <String, dynamic>{};
  bool _presSeeded = false;
  int _quranLastLocal = 0;
  bool _athkarBusy = false;
  bool _quranBusy = false;
  int _lastHumanTs = 0;
  String _lastAzkar = '';
  final Random _rnd = Random();

  String get _botName {
    final n = s(_settings['botName']).trim();
    return n.isEmpty ? 'عواطلي باشا (بوت)' : n;
  }

  void start() {
    _settingsSub = db.ref('settings').onValue.listen((e) {
      final v = e.snapshot.value;
      _settings = v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    }, onError: (_) {});

    // حضور الغرفة: ترحيب بالأعضاء الجدد
    _presSub = db.ref('presence/$roomId').onValue.listen((e) {
      final v = e.snapshot.value;
      if (v is! Map) return;
      final now = <String>{};
      for (final row in v.values) {
        final m = row is Map ? row : const {};
        final uid = s(m['uid']);
        if (uid.isEmpty || uid == me) continue;
        now.add(uid);
      }
      if (!_presSeeded) {
        // أول لقطة: دول ناس موجودة أصلاً — منرحبش بيهم تاني
        _presSeeded = true;
        _present
          ..clear()
          ..addAll(now);
        // زي الموقع: اللي داخل الغرفة هو اللي بيرحب بنفسه (مش المالك/صاحبة الموقع)
        unawaited(_selfWelcome());
        return;
      }
      for (final uid in now) {
        if (_present.contains(uid)) continue;
        _welcome(uid);
      }
      _present
        ..clear()
        ..addAll(now);
    }, onError: (_) {});

    // آخر رسالة بشرية (عشان الأذكار ما تزعجش غرفة ساكتة)
    _msgSub = db.ref('rooms/$roomId/messages').limitToLast(8).onValue.listen((e) {
      final v = e.snapshot.value;
      if (v is! Map) return;
      var best = 0;
      for (final row in v.values) {
        final m = row is Map ? row : const {};
        final uid = s(m['uid']);
        if (uid.startsWith('bot') || m['bot'] == true) continue;
        final t = i(m['ts']);
        if (t > best) best = t;
      }
      if (best > 0) _lastHumanTs = best;
    }, onError: (_) {});

    _athkarTimer = Timer.periodic(const Duration(seconds: 45), (_) => _athkarTick());
    Timer(const Duration(seconds: 4), _athkarTick);
    _quranTimer = Timer.periodic(const Duration(seconds: 30), (_) => _quranTick());
    Timer(const Duration(seconds: 6), _quranTick);
  }

  void dispose() {
    _athkarTimer?.cancel();
    _quranTimer?.cancel();
    _presSub?.cancel();
    _msgSub?.cancel();
    _settingsSub?.cancel();
  }

  Future<void> _push(String uid, String name, String role, String color, String text) async {
    try {
      await db.ref('rooms/$roomId/messages').push().set(<String, dynamic>{
        'uid': uid,
        'name': name,
        'role': role,
        'color': color,
        'type': 'sys',
        'bot': 1,
        'text': text.length > 200 ? text.substring(0, 200) : text,
        'ts': nowMs(),
      });
    } catch (_) {}
  }

  String _fill(String tpl, String name) => tpl
      .replaceAll('{name}', name)
      .replaceAll('{room}', roomName.isEmpty ? 'الغرفة' : roomName);

  /// ترحيب الداخل بنفسه — نفس سلوك الموقع: رسالة «انضم للغرفة» + ترحيب،
  /// مرة واحدة لكل غرفة (وجود ترحيب ليّا في آخر ٢٠ رسالة بيمنع التكرار).
  Future<void> _selfWelcome() async {
    if (me.isEmpty) return;
    if (myRole == 'owner' || myRole == 'owneress') return;
    if (_settings['welcomeOff'] == true) return;
    if (_welcomed.contains(me)) return;
    try {
      final snap = await db.ref('rooms/$roomId/messages').limitToLast(20).get();
      final v = snap.value;
      if (v is Map) {
        for (final row in v.values) {
          final m = row is Map ? row : const {};
          if (s(m['uid']) != 'bot_welcome') continue;
          if (s(m['for']).trim() == me) return;
        }
      }
    } catch (_) {}
    _welcomed.add(me);
    final nm = myName.trim().isEmpty ? 'عضو' : myName.trim();
    try {
      await db.ref('rooms/$roomId/messages').push().set(<String, dynamic>{
        'uid': 'bot_sys',
        'name': _botName,
        'role': 'bot',
        'type': 'sys',
        'bot': 1,
        'text': '$nm — انضم للغرفة',
        'ts': nowMs(),
      });
    } catch (_) {}
    try {
      final tpl = kWelcomeTpl[_rnd.nextInt(kWelcomeTpl.length)];
      await db.ref('rooms/$roomId/messages').push().set(<String, dynamic>{
        'uid': 'bot_welcome',
        'name': _botName,
        'role': 'bot',
        'color': '#22d3ee',
        'type': 'sys',
        'bot': 1,
        'for': me,
        'text': _fill(tpl, nm),
        'ts': nowMs(),
      });
      debugPrint('BOT_WELCOME_SELF uid=$me name=$nm');
    } catch (_) {}
  }

  Future<void> _welcome(String uid) async {
    if (_welcomed.contains(uid)) return;
    _welcomed.add(uid);
    try {
      // مفيش ترحيب مكرر: لو آخر ٢٠ رسالة فيها ترحيب لنفس العضو، منسيبها
      final snap = await db.ref('rooms/$roomId/messages').limitToLast(20).get();
      final v = snap.value;
      if (v is Map) {
        for (final row in v.values) {
          final m = row is Map ? row : const {};
          if (s(m['uid']) != 'bot_welcome') continue;
          if (s(m['for']).trim() == uid) return;
        }
      }
      var name = '';
      try {
        final n = await db.ref('users/$uid/name').get();
        name = s(n.value).trim();
      } catch (_) {}
      if (name.isEmpty) {
        try {
          final n = await db.ref('users/$uid/username').get();
          name = s(n.value).trim();
        } catch (_) {}
      }
      if (name.isEmpty) name = 'عضو';
      String tpl;
      final custom = _settings['welcomeCustom'];
      if (custom is Map && s(custom[uid]).trim().isNotEmpty) {
        tpl = s(custom[uid]);
      } else {
        tpl = kWelcomeTpl[_rnd.nextInt(kWelcomeTpl.length)];
      }
      await db.ref('rooms/$roomId/messages').push().set(<String, dynamic>{
        'uid': 'bot_welcome',
        'name': _botName,
        'role': 'bot',
        'color': '#22d3ee',
        'type': 'sys',
        'bot': 1,
        'for': uid,
        'text': _fill(tpl, name),
        'ts': nowMs(),
      });
      debugPrint('BOT_WELCOME uid=$uid name=$name');
    } catch (_) {}
  }

  Future<void> _athkarTick() async {
    if (_athkarBusy) return;
    final cfg = _settings['athkar'];
    if (cfg is! Map) return;
    if (cfg['enabled'] == false) return;
    final msgs = <String>[];
    final raw = cfg['messages'];
    if (raw is List) {
      for (final m in raw) {
        final t = s(m).trim();
        if (t.isNotEmpty) msgs.add(t);
      }
    }
    if (msgs.isEmpty) return;
    final cfgRoom = s(cfg['roomId']).trim();
    if (cfgRoom.isNotEmpty && cfgRoom != roomId) return;
    final intervalMin = i(cfg['intervalMin']);
    final every = (intervalMin < 1 ? 20 : intervalMin) * 60000;
    if (_lastHumanTs == 0 || nowMs() - _lastHumanTs > 600000) return;
    _athkarBusy = true;
    try {
      var last = 0;
      try {
        final snap = await db.ref('athkarLast/$roomId').get();
        last = i(snap.value);
      } catch (_) {}
      if (nowMs() - last < every) return;
      var pool = msgs.where((m) => m != _lastAzkar).toList();
      if (pool.isEmpty) pool = msgs;
      final text = pool[_rnd.nextInt(pool.length)];
      await _push('bot_athkar', s(cfg['botName']).trim().isEmpty ? 'الذكر' : s(cfg['botName']).trim(),
          'bot', '#22d3ee', text);
      _lastAzkar = text;
      try {
        await db.ref('athkarLast/$roomId').set(nowMs());
      } catch (_) {}
      debugPrint('BOT_ATHKAR room=$roomId text=${text.length}');
    } catch (_) {
    } finally {
      _athkarBusy = false;
    }
  }

  Future<void> _quranTick() async {
    if (_quranBusy) return;
    _quranBusy = true;
    try {
      final snap = await db.ref('rooms/$roomId/quran').get();
      final cfg = snap.value;
      if (cfg is! Map || cfg['on'] != true) return;
      final every = max(60, i(cfg['every']) == 0 ? 300 : i(cfg['every'])) * 1000;
      // القائد: أصغر uid في الغرفة هو اللي يبعت
      final pres = await db.ref('presence/$roomId').get();
      final uids = <String>[];
      final pv = pres.value;
      if (pv is Map) {
        for (final row in pv.values) {
          final m = row is Map ? row : const {};
          final u = s(m['uid']);
          if (u.isNotEmpty) uids.add(u);
        }
      }
      uids.sort();
      if (uids.isEmpty || uids.first != me) return;
      if (nowMs() - _quranLastLocal < every) return;
      String text;
      if (_rnd.nextDouble() < 0.6) {
        final a = kAyat[_rnd.nextInt(kAyat.length)];
        text = '﴿ ${a['s']} ﴾ — ${a['r']}';
      } else {
        text = kAzkar[_rnd.nextInt(kAzkar.length)];
      }
      await _push('bot_quran', 'قرآن وأذكار', 'member', '#22c55e', text);
      _quranLastLocal = nowMs();
      debugPrint('BOT_QURAN room=$roomId text=${text.length}');
    } catch (_) {
    } finally {
      _quranBusy = false;
    }
  }
}
