import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// ---------------------------------------------------------------------------
// Firebase — نفس مشروع الشات (mafiachat99)
// ---------------------------------------------------------------------------

const String kDbUrl = 'https://mafiachat99-default-rtdb.firebaseio.com';

const FirebaseOptions kOptions = FirebaseOptions(
  apiKey: 'AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4',
  appId: '1:418972023367:android:6b1c2f9d4e7a8b3c5d0e1f',
  messagingSenderId: '418972023367',
  projectId: 'mafiachat99',
  databaseURL: kDbUrl,
  storageBucket: 'mafiachat99.appspot.com',
  authDomain: 'mafiachat99.firebaseapp.com',
);

FirebaseDatabase? _dbCache;
FirebaseDatabase get db =>
    _dbCache ??= FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: kDbUrl);

// ---------------------------------------------------------------------------
// ألوان وهوية
// ---------------------------------------------------------------------------

const Color kBg = Color(0xFF12101A);
const Color kCard = Color(0xFF1B1826);
const Color kCard2 = Color(0xFF241F33);
const Color kAccent = Color(0xFF7C5CFF);
const Color kText = Color(0xFFEDEAF6);
const Color kMuted = Color(0xFF9C97AE);

const Map<String, String> kRoleAr = {
  'owner': 'صاحب الموقع',
  'owneress': 'صاحبة الموقع',
  'admin': 'ماستر',
  'moderator': 'مشرف',
  'premium': 'بريميوم',
  'member': 'عضو',
  'guest': 'زائر',
};

Color roleColor(String? role) {
  switch (role) {
    case 'owner':
      return const Color(0xFFF59E0B);
    case 'owneress':
      return const Color(0xFFEC4899);
    case 'admin':
      return const Color(0xFFEF4444);
    case 'moderator':
      return const Color(0xFF3B82F6);
    case 'premium':
      return const Color(0xFFA78BFA);
    case 'guest':
      return const Color(0xFF9CA3AF);
    default:
      return const Color(0xFF22D3EE);
  }
}

String roleLabel(String? role) => kRoleAr[role ?? ''] ?? 'عضو';

String initialOf(String name) {
  final t = name.trim();
  if (t.isEmpty) return '؟';
  return t.substring(0, 1).toUpperCase();
}

bool isStaff(String? role) =>
    role == 'owner' || role == 'owneress' || role == 'admin' || role == 'moderator';

bool isPremiumLike(String? role) =>
    isStaff(role) || role == 'premium' || role == 'owneress' || role == 'owner';

// ---------------------------------------------------------------------------
// أدوات
// ---------------------------------------------------------------------------

int nowMs() => DateTime.now().millisecondsSinceEpoch;

String usernameToEmail(String u) => '${u.trim().toLowerCase()}@mafia.local';

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map) {
    final out = <String, dynamic>{};
    v.forEach((k, val) => out[k.toString()] = val);
    return out;
  }
  return <String, dynamic>{};
}

String s(dynamic v) => v == null ? '' : v.toString();

int i(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(s(v)) ?? 0;
}

String two(int n) => n < 10 ? '0$n' : '$n';

String hhmm(dynamic ts) {
  final v = i(ts);
  if (v <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(v);
  return '${two(d.hour)}:${two(d.minute)}';
}

String sinceLabel(dynamic ts) {
  final v = i(ts);
  if (v <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(v);
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'الآن';
  if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
  return '${two(d.day)}/${two(d.month)}';
}

Stream<Map<String, dynamic>> mapStream(Query q) =>
    q.onValue.map((e) => asMap(e.snapshot.value));

String friendlyAuth(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'كلمة السر غلط';
      case 'user-not-found':
        return 'مفيش حساب بالاسم ده';
      case 'invalid-email':
        return 'اسم المستخدم مش صحيح';
      case 'too-many-requests':
        return 'محاولات كتير — استنى شوية وجرب تاني';
      case 'network-request-failed':
        return 'مفيش نت — اتأكد من الاتصال';
      case 'user-disabled':
        return 'الحساب ده مقفول';
      default:
        return 'مش قادر أدخل (${e.code})';
    }
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied' || e.code == 'PERMISSION_DENIED') {
      return 'مش مسموح — قواعد قاعدة البيانات رافضة العملية';
    }
    return 'خطأ: ${e.code}${e.message == null ? '' : ' — ${e.message}'}';
  }
  return e.toString().replaceFirst('Exception: ', '');
}

// ---------------------------------------------------------------------------
// التطبيق
// ---------------------------------------------------------------------------

void main() {
  runApp(const MafiaChatApp());
}

class MafiaChatApp extends StatefulWidget {
  const MafiaChatApp({super.key});
  @override
  State<MafiaChatApp> createState() => _MafiaChatAppState();
}

class _MafiaChatAppState extends State<MafiaChatApp> {
  late final Future<void> _boot;

  @override
  void initState() {
    super.initState();
    _boot = _init();
  }

  Future<void> _init() async {
    WidgetsFlutterBinding.ensureInitialized();
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: kOptions);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'شات قروب العواطلية',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.dark(
          primary: kAccent,
          secondary: kAccent,
          surface: kCard,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kCard,
          foregroundColor: kText,
          elevation: 0,
          centerTitle: true,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kCard2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          hintStyle: const TextStyle(color: kMuted),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: kCard2,
          contentTextStyle: TextStyle(color: kText),
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: FutureBuilder<void>(
        future: _boot,
        builder: (context, snap) {
          if (snap.hasError) {
            return _BootError(error: snap.error!);
          }
          if (snap.connectionState != ConnectionState.done) {
            return const _Splash();
          }
          return const AuthGate();
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🦅', style: TextStyle(fontSize: 48)),
            SizedBox(height: 16),
            Text('شات قروب العواطلية',
                style: TextStyle(color: kText, fontSize: 20, fontWeight: FontWeight.bold)),
            SizedBox(height: 20),
            CircularProgressIndicator(color: kAccent),
          ],
        ),
      ),
    );
  }
}

class _BootError extends StatelessWidget {
  const _BootError({required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Color(0xFFEF4444), size: 48),
              const SizedBox(height: 16),
              const Text('التطبيق مش قادر يوصل لقاعدة البيانات',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kText, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(error.toString(),
                  textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
              const SizedBox(height: 20),
              const Text('اتأكد إن فيه نت، وبعدين اقفل التطبيق وافتحه تاني.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// بوابة الدخول
// ---------------------------------------------------------------------------

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _Splash();
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return HomeScreen(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String _err = '';

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final raw = _user.text.trim();
      final pwd = _pass.text;
      if (raw.isEmpty || pwd.isEmpty) throw 'اكتب اسم المستخدم وكلمة السر';
      final base = raw.toLowerCase();
      final cands = <String>[];
      void add(String v) {
        v = v.trim().toLowerCase();
        if (v.isEmpty) return;
        if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(v)) return;
        if (!cands.contains(v)) cands.add(v);
      }

      add(base);
      add(base.replaceAll(RegExp(r'\s+'), '_'));
      add(base.replaceAll(RegExp(r'\s+'), ''));
      add(base.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), ''));
      if (cands.isEmpty) {
        throw 'اسم المستخدم لازم حروف إنجليزي صغيرة/أرقام/_ من 3 لـ 20 حرف';
      }
      Object? lastErr;
      for (final u in cands) {
        try {
          await FirebaseAuth.instance
              .signInWithEmailAndPassword(email: usernameToEmail(u), password: pwd);
          return;
        } on FirebaseAuthException catch (e) {
          lastErr = e;
          if (e.code == 'too-many-requests' || e.code == 'network-request-failed') break;
        }
      }
      throw lastErr ?? 'مش قادر أدخل';
    } catch (e) {
      if (mounted) setState(() => _err = friendlyAuth(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🦅', style: TextStyle(fontSize: 56)),
                const SizedBox(height: 8),
                const Text('شات قروب العواطلية',
                    style: TextStyle(color: kText, fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text('ادخل بنفس حسابك اللي على الموقع',
                    style: TextStyle(color: kMuted, fontSize: 13)),
                const SizedBox(height: 28),
                TextField(
                  controller: _user,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                  style: const TextStyle(color: kText),
                  decoration: const InputDecoration(
                    hintText: 'اسم المستخدم',
                    prefixIcon: Icon(Icons.person_outline, color: kMuted),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: !_show,
                  style: const TextStyle(color: kText),
                  onSubmitted: (_) => _login(),
                  decoration: InputDecoration(
                    hintText: 'كلمة السر',
                    prefixIcon: const Icon(Icons.lock_outline, color: kMuted),
                    suffixIcon: IconButton(
                      icon: Icon(_show ? Icons.visibility_off : Icons.visibility, color: kMuted),
                      onPressed: () => setState(() => _show = !_show),
                    ),
                  ),
                ),
                if (_err.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(_err,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFF87171), fontSize: 13)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _busy ? null : _login,
                    style: FilledButton.styleFrom(backgroundColor: kAccent),
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('دخول', style: TextStyle(fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('مفيش حساب؟ سجّل من الموقع الأول بنفس اسم المستخدم.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMuted, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الشاشة الرئيسية
// ---------------------------------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.user});
  final User user;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  Map<String, dynamic> _prof = <String, dynamic>{};
  Map<String, String> _uidName = <String, String>{}; // uid -> username
  final List<StreamSubscription> _subs = [];

  String get uid => widget.user.uid;
  String get myName => s(_prof['name']).isNotEmpty ? s(_prof['name']) : s(_prof['username']);
  String get myRole => s(_prof['role']).isNotEmpty ? s(_prof['role']) : 'member';

  @override
  void initState() {
    super.initState();
    _subs.add(mapStream(db.ref('users/$uid')).listen((v) {
      if (mounted) setState(() => _prof = v);
    }, onError: (_) {}));
    _subs.add(mapStream(db.ref('usernames')).listen((v) {
      final inv = <String, String>{};
      v.forEach((name, id) {
        final k = s(id);
        if (k.isNotEmpty) inv[k] = name;
      });
      if (mounted) setState(() => _uidName = inv);
    }, onError: (_) {}));
  }

  @override
  void dispose() {
    for (final x in _subs) {
      x.cancel();
    }
    super.dispose();
  }

  String nameOf(String otherUid) {
    final n = _uidName[otherUid];
    if (n != null && n.isNotEmpty) return n;
    return otherUid.length > 6 ? otherUid.substring(0, 6) : otherUid;
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['الغرف', 'الأعضاء', 'الخاص', 'ملفي'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: InkWell(
                onTap: () => setState(() => _tab = 3),
                borderRadius: BorderRadius.circular(20),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: roleColor(myRole).withValues(alpha: 0.25),
                  child: Text(
                    initialOf(myName),
                    style: TextStyle(color: roleColor(myRole), fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          RoomsTab(prof: _prof, uid: uid),
          MembersTab(uid: uid, nameOf: nameOf),
          DmsTab(uid: uid, nameOf: nameOf),
          MeTab(prof: _prof, uid: uid),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: kCard,
        indicatorColor: kAccent.withValues(alpha: 0.25),
        selectedIndex: _tab,
        onDestinationSelected: (v) => setState(() => _tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'الغرف'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'الأعضاء'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'الخاص'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'ملفي'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الغرف
// ---------------------------------------------------------------------------

class RoomsTab extends StatelessWidget {
  const RoomsTab({super.key, required this.prof, required this.uid});
  final Map<String, dynamic> prof;
  final String uid;

  @override
  Widget build(BuildContext context) {
    return LiveMap(
      query: () => db.ref('rooms'),
      builder: (context, data, err, retry) {
        if (err != null) return _ErrBox(message: err, onRetry: retry);
        if (data == null) return const Center(child: CircularProgressIndicator(color: kAccent));
        final rooms = data.entries
            .map((e) => MapEntry(e.key, asMap(e.value)))
            .where((e) => e.value.isNotEmpty)
            .toList();
        rooms.sort((a, b) {
          final oa = i(a.value['order']) == 0 ? 99 : i(a.value['order']);
          final ob = i(b.value['order']) == 0 ? 99 : i(b.value['order']);
          if (oa != ob) return oa.compareTo(ob);
          return s(a.value['name']).compareTo(s(b.value['name']));
        });
        if (rooms.isEmpty) {
          return const Center(
              child: Text('مفيش غرف لسه', style: TextStyle(color: kMuted)));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: rooms.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, idx) {
            final id = rooms[idx].key;
            final r = rooms[idx].value;
            final type = s(r['type']);
            final locked = type == 'vip' && !isPremiumLike(s(prof['role']));
            final hasPass = s(r['passHash']).isNotEmpty && !isStaff(s(prof['role']));
            return Material(
              color: kCard,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (locked) {
                    _snack(context, 'الغرفة دي لأعضاء VIP — من المتجر على الموقع.');
                    return;
                  }
                  if (hasPass) {
                    _snack(context, 'الغرفة دي بباسورد — افتحها من الموقع.');
                    return;
                  }
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => RoomScreen(
                      roomId: id,
                      roomName: s(r['name']).isEmpty ? id : s(r['name']),
                      prof: prof,
                      uid: uid,
                    ),
                  ));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kCard2,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          s(r['icon']).isEmpty ? '💬' : s(r['icon']),
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s(r['name']).isEmpty ? id : s(r['name']),
                              style: const TextStyle(
                                  color: kText, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            if (s(r['desc']).isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(s(r['desc']),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kMuted, fontSize: 12)),
                            ],
                          ],
                        ),
                      ),
                      if (locked || hasPass)
                        const Icon(Icons.lock_outline, color: kMuted, size: 18)
                      else
                        const Icon(Icons.chevron_left, color: kMuted),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class _ErrBox extends StatelessWidget {
  const _ErrBox({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Color(0xFFF87171), size: 36),
            const SizedBox(height: 10),
            Text(message,
                textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('جرب تاني'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// بتربط على مسار في قاعدة البيانات مرة واحدة (مش مع كل rebuild)،
/// وبعد 12 ثانية من غير رد بتطلع رسالة خطأ بدل السبينر اللانهائي.
class LiveMap extends StatefulWidget {
  const LiveMap({super.key, required this.query, required this.builder});
  final Query Function() query;
  final Widget Function(BuildContext context, Map<String, dynamic>? data,
      String? error, VoidCallback retry) builder;

  @override
  State<LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<LiveMap> {
  Map<String, dynamic>? _data;
  String? _err;
  StreamSubscription<DatabaseEvent>? _sub;
  Timer? _watch;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _sub?.cancel();
    _watch?.cancel();
    setState(() {
      _err = null;
    });
    try {
      _sub = widget.query().onValue.listen((e) {
        if (!mounted) return;
        _watch?.cancel();
        setState(() {
          _data = asMap(e.snapshot.value);
          _err = null;
        });
      }, onError: (Object e) {
        if (!mounted) return;
        _watch?.cancel();
        setState(() => _err = friendlyAuth(e));
      });
      _watch = Timer(const Duration(seconds: 12), () {
        if (!mounted || _data != null) return;
        setState(() => _err = 'مفيش رد من قاعدة البيانات — اتأكد من النت وجرب تاني.');
      });
    } catch (e) {
      _err = friendlyAuth(e);
    }
  }

  void _retry() {
    setState(() {
      _data = null;
      _err = null;
    });
    _start();
  }

  @override
  void dispose() {
    _watch?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _data, _err, _retry);
}

// ---------------------------------------------------------------------------
// غرفة الشات
// ---------------------------------------------------------------------------

class RoomScreen extends StatefulWidget {
  const RoomScreen({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.prof,
    required this.uid,
  });
  final String roomId;
  final String roomName;
  final Map<String, dynamic> prof;
  final String uid;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final m = <String, dynamic>{
        'uid': widget.uid,
        'name': s(widget.prof['name']).isEmpty ? 'عضو' : s(widget.prof['name']),
        'role': s(widget.prof['role']).isEmpty ? 'member' : s(widget.prof['role']),
        'color': s(widget.prof['color']).isEmpty
            ? '#22d3ee'
            : s(widget.prof['color']),
        'type': 'text',
        'text': text,
        'ts': nowMs(),
      };
      await db.ref('rooms/${widget.roomId}/messages').push().set(m);
      _input.clear();
    } catch (e) {
      if (mounted) _snack(context, 'الرسالة مبعتتش: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.roomName)),
      body: Column(
        children: [
          Expanded(
            child: LiveMap(
              query: () => db.ref('rooms/${widget.roomId}/messages')
                  .orderByKey()
                  .limitToLast(120),
              builder: (context, data, err, retry) {
                if (err != null) return _ErrBox(message: err, onRetry: retry);
                if (data == null) {
                  return const Center(child: CircularProgressIndicator(color: kAccent));
                }
                final keys = data.keys.toList()..sort();
                if (keys.isEmpty) {
                  return const Center(
                      child: Text('مفيش رسايل لسه — ابدأ الكلام',
                          style: TextStyle(color: kMuted)));
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  itemCount: keys.length,
                  itemBuilder: (context, idx) {
                    final m = asMap(data[keys[idx]]);
                    return _Bubble(m: m, mine: s(m['uid']) == widget.uid);
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              color: kCard,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      style: const TextStyle(color: kText),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'اكتب رسالة…',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: FilledButton(
                      onPressed: _sending ? null : _send,
                      style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Icon(Icons.send, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, required this.mine});
  final Map<String, dynamic> m;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final type = s(m['type']).isEmpty ? 'text' : s(m['type']);
    final isSys = type == 'sys' || s(m['bot']) == '1' || m['bot'] == 1;
    var text = s(m['text']);
    if (text.isEmpty) {
      switch (type) {
        case 'image':
          text = '[صورة]';
          break;
        case 'audio':
          text = '[ريكورد]';
          break;
        case 'sticker':
          text = '[ستيكر]';
          break;
        case 'gift':
          text = '[هدية]';
          break;
        default:
          text = '[${type}]';
      }
    }
    if (isSys) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 20),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, fontSize: 12)),
      );
    }
    final color = mine ? kAccent : kCard2;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    s(m['name']).isEmpty ? 'عضو' : s(m['name']),
                    style: TextStyle(
                        color: mine ? Colors.white : roleColor(s(m['role'])),
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),
                Text(hhmm(m['ts']),
                    style: TextStyle(
                        color: mine ? Colors.white70 : kMuted, fontSize: 10)),
              ],
            ),
            const SizedBox(height: 3),
            Text(text,
                style: TextStyle(
                    color: mine ? Colors.white : kText, fontSize: 14, height: 1.35)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الأعضاء
// ---------------------------------------------------------------------------

class MembersTab extends StatefulWidget {
  const MembersTab({super.key, required this.uid, required this.nameOf});
  final String uid;
  final String Function(String) nameOf;
  @override
  State<MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends State<MembersTab> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            controller: _q,
            style: const TextStyle(color: kText),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'دوّر على عضو…',
              isDense: true,
              prefixIcon: Icon(Icons.search, color: kMuted),
            ),
          ),
        ),
        Expanded(
          child: LiveMap(
            query: () => db.ref('usernames'),
            builder: (context, data, err, retry) {
              if (err != null) return _ErrBox(message: err, onRetry: retry);
              if (data == null) {
                return const Center(child: CircularProgressIndicator(color: kAccent));
              }
              final query = _q.text.trim().toLowerCase();
              final rows = <MapEntry<String, String>>[];
              data.forEach((name, id) {
                final u = s(id);
                if (u.isEmpty || u == widget.uid) return;
                if (query.isNotEmpty && !name.toLowerCase().contains(query)) return;
                rows.add(MapEntry(u, name));
              });
              rows.sort((a, b) => a.value.compareTo(b.value));
              if (rows.isEmpty) {
                return const Center(
                    child: Text('مفيش أعضاء', style: TextStyle(color: kMuted)));
              }
              return ListView.builder(
                itemCount: rows.length,
                itemBuilder: (context, idx) {
                  final u = rows[idx].key;
                  final name = rows[idx].value;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: kCard2,
                      child: Text(initialOf(name),
                          style: const TextStyle(color: kText)),
                    ),
                    title: Text(name, style: const TextStyle(color: kText)),
                    trailing: const Icon(Icons.chevron_left, color: kMuted),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfileScreen(uid: u, fallbackName: name),
                    )),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// كارت البروفايل
// ---------------------------------------------------------------------------

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.uid, required this.fallbackName});
  final String uid;
  final String fallbackName;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Future<Map<String, dynamic>> _data = _load();

  // الموقع بيقرا حقول البروفايل حقل حقل (القواعد بتمنع قراءة عقدة عضو كاملة
  // للعضو العادي)، فبنعمل نفس الحاجة.
  Future<Map<String, dynamic>> _load() async {
    const keys = [
      'name',
      'username',
      'role',
      'bio',
      'coins',
      'gold',
      'msgCount',
      'avatar',
      'profLock'
    ];
    final out = <String, dynamic>{};
    await Future.wait(keys.map((k) async {
      try {
        final snap = await db.ref('users/${widget.uid}/$k').get();
        if (snap.value != null) out[k] = snap.value;
      } catch (_) {}
    }));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الملف')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _data,
        builder: (context, snap) {
          final u = snap.data ?? <String, dynamic>{};
          final loading = snap.connectionState == ConnectionState.waiting;
          final name = s(u['name']).isNotEmpty
              ? s(u['name'])
              : (s(u['username']).isNotEmpty ? s(u['username']) : widget.fallbackName);
          final role = s(u['role']).isEmpty ? 'member' : s(u['role']);
          final locked = u['profLock'] == true;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: roleColor(role).withValues(alpha: 0.25),
                  child: Text(initialOf(name),
                      style: TextStyle(
                          color: roleColor(role), fontSize: 34, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(name,
                    style: const TextStyle(
                        color: kText, fontSize: 20, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 6),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: roleColor(role).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(roleLabel(role),
                      style: TextStyle(
                          color: roleColor(role), fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 18),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator(color: kAccent)),
                ),
              if (locked)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('الملف مقفول',
                      textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                ),
              if (s(u['bio']).isNotEmpty)
                Card(
                  color: kCard,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(s(u['bio']), style: const TextStyle(color: kText)),
                  ),
                ),
              if (u.isNotEmpty && !locked) ...[
                const SizedBox(height: 10),
                _kv('النقاط', '${i(u['coins'])}'),
                _kv('الذهب', '${i(u['gold'])}'),
                _kv('الرسايل', '${i(u['msgCount'])}'),
                if (s(u['username']).isNotEmpty) _kv('اسم المستخدم', s(u['username'])),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: [
          Text(k, style: const TextStyle(color: kMuted, fontSize: 13)),
          const Spacer(),
          Text(v, style: const TextStyle(color: kText, fontSize: 14)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الخاص
// ---------------------------------------------------------------------------

class DmsTab extends StatelessWidget {
  const DmsTab({super.key, required this.uid, required this.nameOf});
  final String uid;
  final String Function(String) nameOf;

  @override
  Widget build(BuildContext context) {
    return LiveMap(
      query: () => db.ref('dmIndex/$uid'),
      builder: (context, data, err, retry) {
        if (err != null) return _ErrBox(message: err, onRetry: retry);
        if (data == null) {
          return const Center(child: CircularProgressIndicator(color: kAccent));
        }
        final items = data.entries
            .map((e) => MapEntry(s(asMap(e.value)['other']).isEmpty ? e.key : s(asMap(e.value)['other']),
                asMap(e.value)))
            .where((e) => e.key.isNotEmpty)
            .toList();
        items.sort((a, b) => i(b.value['lastTs']).compareTo(i(a.value['lastTs'])));
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('مفيش محادثات خاصة لسه.\nافتح خاص من الموقع الأول، أو من كارت أي عضو.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
            ),
          );
        }
        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, idx) {
            final other = items[idx].key;
            final it = items[idx].value;
            final name = nameOf(other);
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: kCard2,
                child: Text(initialOf(name),
                    style: const TextStyle(color: kText)),
              ),
              title: Text(name, style: const TextStyle(color: kText)),
              subtitle: Text(
                s(it['lastText']).isEmpty ? '—' : s(it['lastText']),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kMuted, fontSize: 12),
              ),
              trailing: Text(sinceLabel(it['lastTs']),
                  style: const TextStyle(color: kMuted, fontSize: 11)),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => DmScreen(me: uid, other: other, title: name),
              )),
            );
          },
        );
      },
    );
  }
}

class DmScreen extends StatefulWidget {
  const DmScreen({super.key, required this.me, required this.other, required this.title});
  final String me;
  final String other;
  final String title;
  @override
  State<DmScreen> createState() => _DmScreenState();
}

class _DmScreenState extends State<DmScreen> {
  final _input = TextEditingController();
  bool _sending = false;

  String get _key {
    final l = [widget.me, widget.other]..sort();
    return '${l[0]}__${l[1]}';
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final ts = nowMs();
      await db.ref('dms/$_key/messages').push().set({
        'uid': widget.me,
        'to': widget.other,
        'text': text,
        'ts': ts,
      });
      try {
        await db.ref('dmIndex/${widget.me}/${widget.other}').update({
          'other': widget.other,
          'lastText': text.length > 60 ? text.substring(0, 60) : text,
          'lastFrom': widget.me,
          'lastTs': ts,
        });
        await db.ref('dmIndex/${widget.other}/${widget.me}').update({
          'other': widget.me,
          'lastText': text.length > 60 ? text.substring(0, 60) : text,
          'lastFrom': widget.me,
          'lastTs': ts,
        });
      } catch (_) {}
      _input.clear();
    } catch (e) {
      if (mounted) _snack(context, 'الرسالة مبعتتش: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: LiveMap(
              query: () => db.ref('dms/$_key/messages').orderByKey().limitToLast(80),
              builder: (context, data, err, retry) {
                if (err != null) return _ErrBox(message: err, onRetry: retry);
                if (data == null) {
                  return const Center(child: CircularProgressIndicator(color: kAccent));
                }
                final keys = data.keys.toList()..sort();
                if (keys.isEmpty) {
                  return const Center(
                      child: Text('ابدأ المحادثة', style: TextStyle(color: kMuted)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  itemCount: keys.length,
                  itemBuilder: (context, idx) {
                    final m = asMap(data[keys[idx]]);
                    final mine = s(m['uid']) == widget.me;
                    return Align(
                      alignment: mine
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding:
                            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        constraints: const BoxConstraints(maxWidth: 300),
                        decoration: BoxDecoration(
                          color: mine ? kAccent : kCard2,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s(m['text']).isEmpty ? '[مرفق]' : s(m['text']),
                              style: TextStyle(
                                  color: mine ? Colors.white : kText, fontSize: 14),
                            ),
                            const SizedBox(height: 3),
                            Text(hhmm(m['ts']),
                                style: TextStyle(
                                    color: mine ? Colors.white70 : kMuted,
                                    fontSize: 10)),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              color: kCard,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      style: const TextStyle(color: kText),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'اكتب رسالة خاصة…',
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: FilledButton(
                      onPressed: _sending ? null : _send,
                      style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Icon(Icons.send, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ملفي
// ---------------------------------------------------------------------------

class MeTab extends StatelessWidget {
  const MeTab({super.key, required this.prof, required this.uid});
  final Map<String, dynamic> prof;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final name = s(prof['name']).isNotEmpty ? s(prof['name']) : s(prof['username']);
    final role = s(prof['role']).isEmpty ? 'member' : s(prof['role']);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: roleColor(role).withValues(alpha: 0.25),
            child: Text(initialOf(name),
                style: TextStyle(
                    color: roleColor(role), fontSize: 30, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(name.isEmpty ? '—' : name,
              style: const TextStyle(
                  color: kText, fontSize: 19, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(roleLabel(role),
              style: TextStyle(
                  color: roleColor(role), fontSize: 13, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 22),
        Card(
          color: kCard,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.stars_outlined, color: kMuted),
                title: const Text('النقاط', style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text('${i(prof['coins'])}',
                    style: const TextStyle(color: kText, fontSize: 15)),
              ),
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined, color: kMuted),
                title: const Text('الذهب', style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text('${i(prof['gold'])}',
                    style: const TextStyle(color: kText, fontSize: 15)),
              ),
              ListTile(
                leading: const Icon(Icons.forum_outlined, color: kMuted),
                title: const Text('عدد الرسايل',
                    style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text('${i(prof['msgCount'])}',
                    style: const TextStyle(color: kText, fontSize: 15)),
              ),
              ListTile(
                leading: const Icon(Icons.badge_outlined, color: kMuted),
                title: const Text('اسم المستخدم',
                    style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text(s(prof['username']).isEmpty ? '—' : s(prof['username']),
                    style: const TextStyle(color: kText, fontSize: 15)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  backgroundColor: kCard,
                  title: const Text('تسجيل الخروج', style: TextStyle(color: kText)),
                  content: const Text('تقفل التطبيق وتسجل خروج؟',
                      style: TextStyle(color: kMuted)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('لأ')),
                    TextButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('خروج',
                            style: TextStyle(color: Color(0xFFF87171)))),
                  ],
                ),
              );
              if (ok == true) await FirebaseAuth.instance.signOut();
            },
            icon: const Icon(Icons.logout, color: Color(0xFFF87171)),
            label: const Text('تسجيل الخروج',
                style: TextStyle(color: Color(0xFFF87171))),
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text('النسخة 1.0 — الغرف والكتابة والخاص',
              style: TextStyle(color: kMuted, fontSize: 11)),
        ),
      ],
    );
  }
}
