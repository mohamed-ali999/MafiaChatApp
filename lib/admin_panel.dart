import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'main.dart' show db, kCard, kCard2, kBg, kAccent, kText, kMuted, s, i, nowMs, friendlyAuth, RectLogger;
import 'room_admin.dart' show sha256Hex;

/// لوحة الإدارة — نفس اللي الموقع بيعمله من كارت العضو وإعدادات الغرفة:
/// إعدادات الغرفة، إدارة الأعضاء (كتم/حظر/رتبة/نقاط/لقب)، وإعدادات البوتات.
class AdminPanel extends StatefulWidget {
  const AdminPanel({
    super.key,
    required this.roomId,
    required this.myRole,
    required this.room,
    this.me = '',
    this.myName = '',
  });

  final String roomId;
  final String myRole;
  final String me;
  final String myName;
  final Map<String, dynamic> room;

  @override
  State<AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _mics = TextEditingController();
  final _pass = TextEditingController();
  final _botName = TextEditingController();
  final _athkarEvery = TextEditingController();
  final _quranEvery = TextEditingController();

  bool _chatOff = false;
  bool _athkarOn = false;
  bool _quranOn = false;
  String _type = 'public';
  bool _busy = false;
  bool _loading = true;
  List<MapEntry<String, Map<String, dynamic>>> _users = [];

  String get _me => widget.me.isNotEmpty
      ? widget.me
      : (FirebaseAuth.instance.currentUser?.uid ?? '');

  bool get _isOwner => widget.myRole == 'owner' || widget.myRole == 'owneress';
  bool get _isAdmin => _isOwner || widget.myRole == 'admin';

  @override
  void initState() {
    super.initState();
    _name.text = s(widget.room['name']);
    _desc.text = s(widget.room['desc']);
    _mics.text = i(widget.room['maxMics']) == 0 ? '3' : '${i(widget.room['maxMics'])}';
    _chatOff = widget.room['chatOff'] == true;
    _type = s(widget.room['type']).isEmpty ? 'public' : s(widget.room['type']);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _name.dispose();
    _desc.dispose();
    _mics.dispose();
    _pass.dispose();
    _botName.dispose();
    _athkarEvery.dispose();
    _quranEvery.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([
        db.ref('users').get(),
        db.ref('settings').get(),
        db.ref('rooms/${widget.roomId}/quran').get(),
      ]);
      final us = res[0].value;
      final out = <MapEntry<String, Map<String, dynamic>>>[];
      if (us is Map) {
        us.forEach((k, v) {
          if (v is! Map) return;
          final m = Map<String, dynamic>.from(v);
          m['uid'] = k.toString();
          out.add(MapEntry(k.toString(), m));
        });
      }
      out.sort((a, b) => s(a.value['name']).compareTo(s(b.value['name'])));
      final st = res[1].value;
      final settings = st is Map ? Map<String, dynamic>.from(st) : <String, dynamic>{};
      final ath = settings['athkar'];
      final athMap = ath is Map ? Map<String, dynamic>.from(ath) : <String, dynamic>{};
      final q = res[2].value;
      final qMap = q is Map ? Map<String, dynamic>.from(q) : <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _users = out;
        _botName.text = s(settings['botName']);
        _athkarOn = athMap['enabled'] == true;
        _athkarEvery.text = i(athMap['intervalMin']) == 0 ? '20' : '${i(athMap['intervalMin'])}';
        _quranOn = qMap['on'] == true;
        _quranEvery.text = i(qMap['every']) == 0 ? '300' : '${i(qMap['every'])}';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: kCard2));
  }

  Future<void> _saveRoom() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final patch = <String, dynamic>{
        'name': _name.text.trim(),
        'desc': _desc.text.trim(),
        'maxMics': int.tryParse(_mics.text.trim()) ?? 3,
        'chatOff': _chatOff,
        'type': _type,
      };
      final pw = _pass.text.trim();
      if (pw.isNotEmpty) {
        patch['passHash'] = sha256Hex('$pw|${widget.roomId}');
        patch['pass'] = 1;
      } else if (_pass.text.isEmpty && widget.room.containsKey('clearPass')) {
        patch['passHash'] = null;
      }
      await db.ref('rooms/${widget.roomId}').update(patch);
      debugPrint('ADMIN_ROOM_SAVED name=${patch['name']} maxMics=${patch['maxMics']} '
          'chatOff=$_chatOff type=$_type pass=${pw.isNotEmpty}');
      _snack('اتحفظ ✓');
    } catch (e) {
      _snack(friendlyAuth(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveBots() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await db.ref('settings').update({'botName': _botName.text.trim()});
      await db.ref('settings/athkar').update({
        'enabled': _athkarOn,
        'intervalMin': int.tryParse(_athkarEvery.text.trim()) ?? 20,
      });
      await db.ref('rooms/${widget.roomId}/quran').update({
        'on': _quranOn,
        'every': int.tryParse(_quranEvery.text.trim()) ?? 300,
      });
      debugPrint('ADMIN_BOTS_SAVED botName=${_botName.text.trim()} athkar=$_athkarOn '
          'quran=$_quranOn');
      _snack('اتحفظ ✓');
    } catch (e) {
      _snack(friendlyAuth(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mute(String uid, String name, int minutes) async {
    try {
      await db.ref('mutes/${widget.roomId}/$uid').set(nowMs() + minutes * 60000);
      debugPrint('ADMIN_MUTE uid=$uid min=$minutes');
      _snack('اتكتم $name ($minutes دقيقة)');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  Future<void> _unmute(String uid, String name) async {
    try {
      await db.ref('mutes/${widget.roomId}/$uid').remove();
      debugPrint('ADMIN_UNMUTE uid=$uid');
      _snack('اتفك الكتم عن $name');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  Future<void> _ban(String uid, String name, bool ban) async {
    try {
      if (ban) {
        await db.ref('bans/$uid').set(<String, dynamic>{
          'ts': nowMs(),
          'by': _me,
          'name': name,
        });
      } else {
        await db.ref('bans/$uid').remove();
      }
      debugPrint('ADMIN_BAN uid=$uid ban=$ban');
      _snack(ban ? 'اتحظر $name' : 'اتفك الحظر عن $name');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  Future<void> _kickMic(String uid, String name) async {
    try {
      final snap = await db.ref('mics/${widget.roomId}').get();
      final v = snap.value;
      final keys = <String>[];
      if (v is Map) {
        v.forEach((k, row) {
          final m = row is Map ? row : const {};
          if (s(m['uid']) == uid) keys.add(k.toString());
        });
      } else if (v is List) {
        for (var n = 0; n < v.length; n++) {
          final row = v[n];
          final m = row is Map ? row : const {};
          if (s(m['uid']) == uid) keys.add('$n');
        }
      }
      for (final k in keys) {
        await db.ref('mics/${widget.roomId}/$k').remove();
      }
      debugPrint('ADMIN_MIC_DROP uid=$uid seats=${keys.join(",")}');
      _snack(keys.isEmpty ? '$name مش على المايك' : 'نزل $name من المايك');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  Future<void> _setRole(String uid, String name, String role) async {
    try {
      await db.ref('users/$uid/role').set(role);
      debugPrint('ADMIN_ROLE uid=$uid role=$role');
      _snack('رتبة $name بقت $role');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  Future<void> _editWallet(String uid, String name) async {
    final c = TextEditingController();
    final g = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: Text('نقاط وذهب $name', style: const TextStyle(color: kText, fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: kText),
              decoration: const InputDecoration(labelText: 'النقاط'),
            ),
            TextField(
              controller: g,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: kText),
              decoration: const InputDecoration(labelText: 'الذهب'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final patch = <String, dynamic>{};
      if (c.text.trim().isNotEmpty) patch['coins'] = int.tryParse(c.text.trim()) ?? 0;
      if (g.text.trim().isNotEmpty) patch['gold'] = int.tryParse(g.text.trim()) ?? 0;
      if (patch.isEmpty) return;
      await db.ref('users/$uid').update(patch);
      debugPrint('ADMIN_WALLET uid=$uid ${patch.toString()}');
      _snack('اتحفظ ✓');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  Future<void> _editTitle(String uid, String name) async {
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: Text('لقب $name', style: const TextStyle(color: kText, fontSize: 15)),
        content: TextField(
          controller: t,
          maxLength: 24,
          style: const TextStyle(color: kText),
          decoration: const InputDecoration(labelText: 'اللقب'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await db.ref('users/$uid/title').set(t.text.trim());
      debugPrint('ADMIN_TITLE uid=$uid len=${t.text.trim().length}');
      _snack('اتحفظ ✓');
    } catch (e) {
      _snack(friendlyAuth(e));
    }
  }

  void _memberSheet(MapEntry<String, Map<String, dynamic>> u) {
    final uid = u.key;
    final name = s(u.value['name']).isEmpty ? uid : s(u.value['name']);
    final role = s(u.value['role']).isEmpty ? 'member' : s(u.value['role']);
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(name, style: const TextStyle(color: kText, fontWeight: FontWeight.bold)),
              subtitle: Text('@${s(u.value['username'])} · $role',
                  style: const TextStyle(color: kMuted, fontSize: 12)),
            ),
            ListTile(
              leading: const Icon(Icons.mic_off, color: kMuted),
              title: const Text('نزّله من المايك', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(ctx);
                _kickMic(uid, name);
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_off, color: kMuted),
              title: const Text('اكتمه ١٠ دقايق', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(ctx);
                _mute(uid, name, 10);
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_off, color: kMuted),
              title: const Text('اكتمه ساعة', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(ctx);
                _mute(uid, name, 60);
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_up, color: kMuted),
              title: const Text('فك الكتم', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(ctx);
                _unmute(uid, name);
              },
            ),
            if (_isAdmin)
              ListTile(
                leading: const Icon(Icons.block, color: Color(0xFFF87171)),
                title: const Text('احظره من الموقع', style: TextStyle(color: kText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _ban(uid, name, true);
                },
              ),
            if (_isAdmin)
              ListTile(
                leading: const Icon(Icons.check_circle_outline, color: kMuted),
                title: const Text('فك الحظر', style: TextStyle(color: kText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _ban(uid, name, false);
                },
              ),
            if (_isAdmin)
              ListTile(
                leading: const Icon(Icons.military_tech, color: kMuted),
                title: const Text('خليه مشرف', style: TextStyle(color: kText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _setRole(uid, name, 'moderator');
                },
              ),
            if (_isOwner)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings, color: kMuted),
                title: const Text('خليه أدمن', style: TextStyle(color: kText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _setRole(uid, name, 'admin');
                },
              ),
            if (_isOwner)
              ListTile(
                leading: const Icon(Icons.person, color: kMuted),
                title: const Text('رجّعه عضو', style: TextStyle(color: kText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _setRole(uid, name, 'member');
                },
              ),
            ListTile(
              leading: const Icon(Icons.stars, color: kMuted),
              title: const Text('نقاطه وذهبه', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(ctx);
                _editWallet(uid, name);
              },
            ),
            ListTile(
              leading: const Icon(Icons.badge, color: kMuted),
              title: const Text('لقبه', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(ctx);
                _editTitle(uid, name);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {TextInputType? kb, bool obscure = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: kb,
          obscureText: obscure,
          style: const TextStyle(color: kText),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: kMuted),
            filled: true,
            fillColor: kCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );

  Widget _switchRow(String label, bool v, ValueChanged<bool> on) => SwitchListTile(
        value: v,
        onChanged: on,
        title: Text(label, style: const TextStyle(color: kText, fontSize: 13)),
        activeThumbColor: kAccent,
        contentPadding: EdgeInsets.zero,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('لوحة الإدارة'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: kAccent,
          labelColor: kText,
          unselectedLabelColor: kMuted,
          tabs: const [
            Tab(child: RectLogger(tag: 'ADMIN_TAB_ROOM', child: Text('الغرفة'))),
            Tab(child: RectLogger(tag: 'ADMIN_TAB_MEMBERS', child: Text('الأعضاء'))),
            Tab(child: RectLogger(tag: 'ADMIN_TAB_BOTS', child: Text('البوتات'))),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    _field(_name, 'اسم الغرفة'),
                    _field(_desc, 'الوصف'),
                    RectLogger(
                      tag: 'ADMIN_MICS_FIELD',
                      child: _field(_mics, 'عدد كراسي المايك (1-8)',
                          kb: TextInputType.number),
                    ),
                    _field(_pass, 'باسورد الغرفة (سيبه فاضي لو مفيش)', obscure: true),
                    _switchRow('اقفل الشات', _chatOff, (v) => setState(() => _chatOff = v)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _type,
                      dropdownColor: kCard,
                      style: const TextStyle(color: kText),
                      decoration: InputDecoration(
                        labelText: 'نوع الغرفة',
                        labelStyle: const TextStyle(color: kMuted),
                        filled: true,
                        fillColor: kCard,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'public', child: Text('عامة')),
                        DropdownMenuItem(value: 'vip', child: Text('VIP')),
                      ],
                      onChanged: (v) => setState(() => _type = v ?? 'public'),
                    ),
                    const SizedBox(height: 14),
                    RectLogger(
                      tag: 'ADMIN_SAVE_ROOM',
                      child: FilledButton(
                        onPressed: _busy ? null : _saveRoom,
                        child: const Text('حفظ إعدادات الغرفة'),
                      ),
                    ),
                  ],
                ),
                ListView.builder(
                  itemCount: _users.length,
                  itemBuilder: (context, idx) {
                    final u = _users[idx];
                    final name = s(u.value['name']).isEmpty ? u.key : s(u.value['name']);
                    final role = s(u.value['role']).isEmpty ? 'member' : s(u.value['role']);
                    return RectLogger(
                      tag: 'ADMIN_MEMBER_ROW$idx',
                      child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: kCard2,
                        child: Text(name.characters.first,
                            style: const TextStyle(color: kAccent)),
                      ),
                      title: Text(name, style: const TextStyle(color: kText)),
                      subtitle: Text('@${s(u.value['username'])} · $role',
                          style: const TextStyle(color: kMuted, fontSize: 11)),
                      trailing: const Icon(Icons.more_vert, color: kMuted),
                      onTap: () => _memberSheet(u),
                      ),
                    );
                  },
                ),
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    _field(_botName, 'اسم البوت'),
                    _switchRow('بوت الأذكار', _athkarOn, (v) => setState(() => _athkarOn = v)),
                    _field(_athkarEvery, 'كل كام دقيقة يبعت ذكر', kb: TextInputType.number),
                    _switchRow('بوت القرآن (الغرفة دي)', _quranOn,
                        (v) => setState(() => _quranOn = v)),
                    _field(_quranEvery, 'كل كام ثانية يبعت آية', kb: TextInputType.number),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _busy ? null : _saveBots,
                      child: const Text('حفظ إعدادات البوتات'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}


/// بيفتح لوحة الإدارة (للإدارة بس).
Future<void> showAdminPanel(
  BuildContext context, {
  required String roomId,
  required Map<String, dynamic> room,
  required String myRole,
  String me = '',
  String myName = '',
}) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => AdminPanel(
      roomId: roomId,
      room: room,
      myRole: myRole,
      me: me,
      myName: myName,
    ),
  ));
}
