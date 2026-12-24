import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'admin_panel.dart';
import 'bots.dart';
import 'commands.dart';
import 'games.dart';
import 'gifts.dart';
import 'levels.dart';
import 'shop.dart';
import 'sarih.dart';
import 'online_games.dart';
import 'stories.dart';
import 'voice.dart';
import 'voice_notes.dart';
import 'sounds.dart';
import 'youtube.dart';
import 'profile_edit.dart';
import 'room_admin.dart';
import 'wall.dart';
import 'polls.dart';

// ---------------------------------------------------------------------------
// Firebase — نفس مشروع الشات (mafiachat99)
// ---------------------------------------------------------------------------

const String kAppVersion = '1.5.1';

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

// Values taken from his site's default light theme (app.css,
// html[data-theme="light"] plus its v70 contrast pass).
const Color kBg = Color(0xFFEDEDED);
const Color kCard = Color(0xFFFFFFFF);
const Color kCard2 = Color(0xFFF1ECFD);
const Color kAccent = Color(0xFF6D28D9);
const Color kAccent2 = Color(0xFF8B5CF6);
const Color kText = Color(0xFF1A1430);
const Color kMuted = Color(0xFF4B4560);
const Color kBar = Color(0xFF4C1D95);
const Color kAuthBg = Color(0xFFF7F5FF);
const Color kLine = Color(0xFFE6DCFB);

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
    case 'member':
      return const Color(0xFF8B5CF6);
    case 'guest':
      return const Color(0xFF64748B);
    default:
      return const Color(0xFF8B5CF6);
  }
}

String roleLabel(String? role) => kRoleAr[role ?? ''] ?? 'عضو';

const List<String> kAvatarColors = [
  '#8b5cf6', '#22d3ee', '#f59e0b', '#34d399',
  '#f472b6', '#60a5fa', '#fb7185', '#a3e635'
];

/// Same hash his site uses for a new member's avatar colour.
String colorForSeed(String seed) {
  var h = 0;
  for (final c in seed.runes) {
    h = (31 * h + c) % 997;
  }
  return kAvatarColors[h % kAvatarColors.length];
}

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

String friendlyMsg(Object e) => friendlyAuth(e);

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
    if (e.code == 'permission-denied' ||
        e.code == 'PERMISSION_DENIED' ||
        e.code == 'PERMISSION_DENIED: Permission denied') {
      return 'مش مسموح — مكتّم أو محظور أو الخاص مقفول';
    }
    return 'خطأ: ${e.code}${e.message == null ? '' : ' — ${e.message}'}';
  }
  return e.toString().replaceFirst('Exception: ', '');
}

// ---------------------------------------------------------------------------
// صور الأعضاء (بتتحمّل مرة واحدة لكل عضو)
// ---------------------------------------------------------------------------

String compactNum(String raw) {
  final t = raw.replaceAll(',', '').replaceAll(' ', '').trim();
  if (t.isEmpty) return raw;
  final neg = t.startsWith('-');
  final body = neg ? t.substring(1) : t;
  final dot = body.indexOf('.');
  final intPart = dot < 0 ? body : body.substring(0, dot);
  final frac = dot < 0 ? '' : body.substring(dot);
  if (intPart.isEmpty) return raw;
  for (final c in intPart.codeUnits) {
    if (c < 48 || c > 57) return raw;
  }
  final b = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) b.write(',');
    b.write(intPart[i]);
  }
  return (neg ? '-' : '') + b.toString() + frac;
}

/// Picks an image from the gallery, compresses it, and returns a data URL.
/// Returns null when the user cancels, or 'ERR:big' when it is still too large.
Future<String?> pickImageData({
  int maxWidth = 1024,
  int quality = 70,
  int maxBytes = 400000,
}) async {
  try {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: maxWidth.toDouble(),
      imageQuality: quality,
    );
    if (f == null) return null;
    final b = await f.readAsBytes();
    if (b.length > maxBytes) return 'ERR:big';
    return 'data:image/jpeg;base64,${base64Encode(b)}';
  } catch (e) {
    return 'ERR:$e';
  }
}

/// Picks a short video from the gallery and returns it as a data URL.
Future<String?> pickVideoData({int maxBytes = 1200000}) async {
  try {
    final f = await ImagePicker().pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 20),
    );
    if (f == null) return null;
    final b = await f.readAsBytes();
    if (b.length > maxBytes) return 'ERR:big';
    return 'data:video/mp4;base64,${base64Encode(b)}';
  } catch (e) {
    return 'ERR:$e';
  }
}

/// Decodes a data URL (or returns null when it is not one).
Uint8List? decodeDataUrl(String v) {
  final i = v.indexOf('base64,');
  if (i < 0) return null;
  try {
    return base64Decode(v.substring(i + 7));
  } catch (_) {
    return null;
  }
}

class AvatarCache {
  static final Map<String, String> _photo = <String, String>{};
  static final Set<String> _busy = <String>{};

  static String? photoOf(String uid) => _photo[uid];

  static Future<void> ensure(String uid) async {
    if (uid.isEmpty || _photo.containsKey(uid) || _busy.contains(uid)) return;
    _busy.add(uid);
    try {
      for (final k in const ['photo', 'avatar']) {
        final snap = await db.ref('users/$uid/$k').get();
        final v = s(snap.value).trim();
        if (v.startsWith('http') || v.startsWith('data:image')) {
          _photo[uid] = v;
          return;
        }
      }
      _photo[uid] = '';
    } catch (_) {
      _photo[uid] = '';
    } finally {
      _busy.remove(uid);
    }
  }
}

class NameCache {
  static final Map<String, String> _name = <String, String>{};
  static final Set<String> _busy = <String>{};

  static String? of(String uid) => _name[uid];

  static Future<void> ensure(String uid) async {
    if (uid.isEmpty || _name.containsKey(uid) || _busy.contains(uid)) return;
    _busy.add(uid);
    try {
      final snap = await db.ref('users/$uid/name').get();
      _name[uid] = s(snap.value).trim();
    } catch (_) {
      _name[uid] = '';
    } finally {
      _busy.remove(uid);
    }
  }
}

class DisplayName extends StatefulWidget {
  const DisplayName({
    super.key,
    required this.uid,
    required this.fallback,
    this.style,
    this.maxLines = 1,
  });
  final String uid;
  final String fallback;
  final TextStyle? style;
  final int maxLines;

  @override
  State<DisplayName> createState() => _DisplayNameState();
}

class _DisplayNameState extends State<DisplayName> {
  String? _name;

  @override
  void initState() {
    super.initState();
    _name = NameCache.of(widget.uid);
    if (_name == null) {
      NameCache.ensure(widget.uid).then((_) {
        if (!mounted) return;
        setState(() => _name = NameCache.of(widget.uid));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _name;
    final shown = (n == null || n.isEmpty) ? widget.fallback : n;
    return Text(
      shown,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    );
  }
}

/// بيسجل مكان أي ويدجت في اللوج كل ٣ ثواني عشان الـharness يضرب عليه.
class RectLogger extends StatefulWidget {
  const RectLogger({super.key, required this.tag, required this.child});
  final String tag;
  final Widget child;

  @override
  State<RectLogger> createState() => _RectLoggerState();
}

class _RectLoggerState extends State<RectLogger> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final b = context.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) return;
      final o = b.localToGlobal(Offset.zero);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      debugPrint('${widget.tag} x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
          'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class Avatar extends StatefulWidget {
  const Avatar({
    super.key,
    required this.uid,
    required this.name,
    this.role,
    this.size = 40,
    this.radius,
  });
  final String uid;
  final String name;
  final String? role;
  final double size;
  final double? radius;

  @override
  State<Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<Avatar> {
  String? _url;

  @override
  void initState() {
    super.initState();
    _url = AvatarCache.photoOf(widget.uid);
    if (_url == null) {
      AvatarCache.ensure(widget.uid).then((_) {
        if (!mounted) return;
        setState(() => _url = AvatarCache.photoOf(widget.uid));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = roleColor(widget.role);
    final url = _url;
    final fallback = CircleAvatar(
      radius: widget.radius ?? widget.size / 2,
      backgroundColor: color.withValues(alpha: 0.25),
      child: Text(
        initialOf(widget.name),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: (widget.radius ?? widget.size / 2) * 0.8,
        ),
      ),
    );
    if (url == null || url.isEmpty) return fallback;
    if (url.startsWith('data:image')) {
      final i = url.indexOf('base64,');
      if (i < 0) return fallback;
      try {
        final bytes = base64Decode(url.substring(i + 7));
        return ClipOval(
          child: Image.memory(
            bytes,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback,
          ),
        );
      } catch (_) {
        return fallback;
      }
    }
    return ClipOval(
      child: Image.network(
        url,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
        loadingBuilder: (c, child, p) => p == null ? child : fallback,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// التطبيق
// ---------------------------------------------------------------------------

void main() {
  runApp(const MafiaChatApp());
}

/// Status bar: transparent so the page shows through, dark icons on the light
/// screens, light icons on the purple app bar (set per screen below).
const SystemUiOverlayStyle kLightBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const SystemUiOverlayStyle kBarOverlay = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);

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
        brightness: Brightness.light,
        fontFamily: 'Cairo',
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.light(
          primary: kAccent,
          secondary: kAccent,
          surface: kCard,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBar,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          systemOverlayStyle: kBarOverlay,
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
  final _regUser = TextEditingController();
  final _regName = TextEditingController();
  final _regPass = TextEditingController();
  final _regPass2 = TextEditingController();
  final _guestName = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String _err = '';
  int _tab = 0; // 0 دخول · 1 حساب جديد · 2 دخول سريع

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _regUser.dispose();
    _regName.dispose();
    _regPass.dispose();
    _regPass2.dispose();
    _guestName.dispose();
    super.dispose();
  }

  void _fail(Object e) {
    if (mounted) setState(() => _err = friendlyAuth(e));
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
          await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: usernameToEmail(u), password: pwd);
          return;
        } on FirebaseAuthException catch (e) {
          lastErr = e;
          if (e.code == 'too-many-requests' ||
              e.code == 'network-request-failed') {
            break;
          }
        }
      }
      throw lastErr ?? 'مش قادر أدخل';
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Same steps his site takes on «حساب جديد»: check the username, create the
  /// auth user, write the profile, then reserve the username.
  Future<void> _register() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = '';
    });
    var created = false;
    try {
      final u = _regUser.text.trim().toLowerCase();
      final nm = _regName.text.trim().isEmpty ? u : _regName.text.trim();
      final p1 = _regPass.text;
      final p2 = _regPass2.text;
      if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u)) {
        throw 'اسم المستخدم لازم حروف إنجليزي صغيرة/أرقام/_ من 3 لـ 20 حرف';
      }
      if (p1.length < 6) throw 'الباسورد 6 حروف على الأقل';
      if (p1 != p2) throw 'الباسوردين مش زي بعض';
      final taken = await db.ref('usernames/$u').get();
      if (taken.exists) throw 'اسم المستخدم ده محجوز، جرّب اسم تاني';
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: usernameToEmail(u), password: p1);
      created = true;
      final uid = cred.user!.uid;
      final prof = <String, dynamic>{
        'uid': uid,
        'username': u,
        'name': nm,
        'role': 'member',
        'color': colorForSeed(u),
        'country': '',
        'createdAt': nowMs(),
        'lastSeen': nowMs(),
        'coins': 500,
        'gold': 0,
        'msgCount': 0,
        'bio': '',
        'avatar': '',
      };
      try {
        await db.ref('users/$uid').set(prof);
      } catch (_) {
        await db.ref('users/$uid').update(
            {'username': u, 'name': nm, 'role': 'member'});
      }
      try {
        await db.ref('usernames/$u').set(uid);
      } catch (_) {}
      created = false;
    } catch (e) {
      if (created) {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
      }
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// «دخول سريع» — anonymous account with a display name, like his site.
  Future<void> _guest() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      var nm = _guestName.text.trim();
      if (nm.isEmpty) nm = 'زائر';
      if (nm.length < 2) throw 'اكتب اسم من حرفين على الأقل';
      final cred = await FirebaseAuth.instance.signInAnonymously();
      final uid = cred.user!.uid;
      final tail = uid.length > 6 ? uid.substring(uid.length - 6) : uid;
      final uname = 'guest_${tail.toLowerCase()}';
      final prof = <String, dynamic>{
        'uid': uid,
        'username': uname,
        'name': nm,
        'role': 'guest',
        'color': colorForSeed(uname),
        'country': '',
        'createdAt': nowMs(),
        'lastSeen': nowMs(),
        'coins': 0,
        'gold': 0,
        'msgCount': 0,
        'bio': '',
        'avatar': '',
      };
      try {
        await db.ref('users/$uid').set(prof);
      } catch (_) {
        await db.ref('users/$uid').update(
            {'username': uname, 'name': nm, 'role': 'guest'});
      }
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tabs() {
    const labels = ['دخول', 'حساب جديد', 'دخول سريع'];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: kCard2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: List.generate(labels.length, (i) {
          final on = _tab == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _tab = i;
                _err = '';
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  gradient: on
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [kAccent2, kAccent])
                      : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: on ? Colors.white : kMuted,
                        fontSize: 12.5,
                        fontWeight: on ? FontWeight.bold : FontWeight.w600)),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint,
      {bool pass = false, bool eye = false, VoidCallback? onSubmit}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        obscureText: pass ? !_show : false,
        textInputAction:
            onSubmit == null ? TextInputAction.next : TextInputAction.done,
        onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
        style: const TextStyle(color: kText, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: kMuted, fontSize: 13),
          filled: true,
          fillColor: kCard2,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
          suffixIcon: eye
              ? IconButton(
                  icon: Icon(_show ? Icons.visibility_off : Icons.visibility,
                      size: 20, color: kMuted),
                  onPressed: () => setState(() => _show = !_show),
                )
              : null,
        ),
      ),
    );
  }

  Widget _go(String label, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton(
        onPressed: _busy ? null : onTap,
        style: FilledButton.styleFrom(
          backgroundColor: kAccent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : Text(label,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kLightBars,
      child: Scaffold(
        backgroundColor: kAuthBg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🦅', style: TextStyle(fontSize: 50)),
                  const SizedBox(height: 6),
                  const Text('شات قروب العواطلية',
                      style: TextStyle(
                          color: kText,
                          fontSize: 22,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('ادخل بنفس حسابك اللي على الموقع',
                      style: TextStyle(color: kMuted, fontSize: 13)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: kCard,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 18,
                            offset: const Offset(0, 6))
                      ],
                    ),
                    child: Column(
                      children: [
                        _tabs(),
                        const SizedBox(height: 14),
                        if (_tab == 0) ...[
                          _field(_user, 'اسم المستخدم'),
                          _field(_pass, 'كلمة السر',
                              pass: true, eye: true, onSubmit: _login),
                          const SizedBox(height: 4),
                          _go('دخول', _login),
                        ] else if (_tab == 1) ...[
                          _field(_regUser, 'اسم المستخدم (إنجليزي)'),
                          _field(_regName, 'الاسم الظاهر'),
                          _field(_regPass, 'كلمة السر', pass: true, eye: true),
                          _field(_regPass2, 'كلمة السر تاني',
                              pass: true, onSubmit: _register),
                          const SizedBox(height: 4),
                          _go('اعمل حساب', _register),
                        ] else ...[
                          _field(_guestName, 'اسمك في الشات (اختياري)',
                              onSubmit: _guest),
                          const SizedBox(height: 4),
                          _go('ادخل كزائر', _guest),
                        ],
                        if (_err.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(_err,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Color(0xFFDC2626), fontSize: 12.5)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('الحساب اللي على الموقع بيفتح هنا بنفس الاسم والباسورد.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kMuted, fontSize: 12)),
                ],
              ),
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

final GlobalKey _createRoomKey = GlobalKey();

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  Timer? _rectT;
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
    _rectT = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final b = _createRoomKey.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) return;
      final o = b.localToGlobal(Offset.zero);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      debugPrint('HOME_CREATE x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
          'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
    });
  }

  @override
  void dispose() {
    _rectT?.cancel();
    for (final x in _subs) {
      x.cancel();
    }
    super.dispose();
  }

  String nameOf(String otherUid) {
    final n = _uidName[otherUid];
    if (n != null && n.isNotEmpty) return n;
    final c = NameCache.of(otherUid);
    if (c != null && c.isNotEmpty) return c;
    return otherUid;
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['الغرف', 'الأعضاء', 'الخاص', 'الألعاب', 'ملفي'];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tab != 0) setState(() => _tab = 0);
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          if (_tab == 0 && isStaff(myRole))
            IconButton(
              key: _createRoomKey,
              tooltip: 'غرفة جديدة',
              icon: const Icon(Icons.add),
              onPressed: () =>
                  showCreateRoomSheet(context, uid: uid, order: 0),
            ),
          IconButton(
            tooltip: 'الإشعارات',
            icon: const Icon(Icons.notifications_none),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => NotificationsScreen(uid: uid),
            )),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: InkWell(
                onTap: () => setState(() => _tab = 4),
                borderRadius: BorderRadius.circular(20),
                child: Avatar(uid: uid, name: myName, role: myRole, size: 32),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          RoomsTab(prof: _prof, uid: uid),
          MembersTab(uid: uid, nameOf: nameOf, me: uid, myName: myName),
          DmsTab(uid: uid, nameOf: nameOf),
          GamesScreen(uid: uid, myName: myName),
          MeTab(prof: _prof, uid: uid),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: kBar,
        indicatorColor: Colors.white.withValues(alpha: 0.18),
        labelTextStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
        selectedIndex: _tab,
        onDestinationSelected: (v) => setState(() => _tab = v),
        destinations: [
          NavigationDestination(
              icon: RectLogger(tag: 'NAV_ROOMS', child: const Icon(Icons.forum_outlined, color: Colors.white)),
              label: 'الغرف'),
          NavigationDestination(
              icon: RectLogger(tag: 'NAV_MEMBERS', child: const Icon(Icons.people_outline, color: Colors.white)),
              label: 'الأعضاء'),
          NavigationDestination(
              icon: RectLogger(tag: 'NAV_DMS', child: const Icon(Icons.chat_bubble_outline, color: Colors.white)),
              label: 'الخاص'),
          NavigationDestination(
              icon: RectLogger(tag: 'NAV_GAMES', child: const Icon(Icons.extension_outlined, color: Colors.white)),
              label: 'الألعاب'),
          NavigationDestination(
              icon: RectLogger(tag: 'NAV_ME', child: const Icon(Icons.person_outline, color: Colors.white)),
              label: 'ملفي'),
        ],
      ),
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
      query: () => db.ref('presence'),
      builder: (context, pres, presErr, presRetry) => LiveMap(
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
        return Column(
          children: [
            StoryTray(uid: uid, myName: s(prof['name'])),
            Expanded(
              child: ListView.separated(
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
                onTap: () async {
                  if (locked) {
                    _snack(context, 'الغرفة دي لأعضاء VIP — من المتجر على الموقع.');
                    return;
                  }
                  if (hasPass) {
                    final ok = await ensureRoomUnlocked(
                      context,
                      roomId: id,
                      roomName: s(r['name']).isEmpty ? id : s(r['name']),
                      passHash: s(r['passHash']),
                      isStaff: isStaff(s(prof['role'])),
                    );
                    if (!ok) return;
                    if (!context.mounted) return;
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
                      Builder(builder: (_) {
                        final online = pres == null
                            ? 0
                            : asMap(pres[id])
                                .values
                                .map((v) => s(asMap(v)['uid']))
                                .where((x) => x.isNotEmpty)
                                .toSet()
                                .length;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (online > 0) ...[
                              const Icon(Icons.circle, size: 8, color: Color(0xFF34D399)),
                              const SizedBox(width: 4),
                              Text('$online',
                                  style: const TextStyle(color: kMuted, fontSize: 11)),
                              const SizedBox(width: 8),
                            ],
                            if (locked || hasPass)
                              const Icon(Icons.lock_outline, color: kMuted, size: 18)
                            else
                              const Icon(Icons.chevron_right, color: kMuted),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          },
              ),
            ),
          ],
        );
      },
      ),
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
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _sid;
  Timer? _presTimer;
    Timer? _rectTimer;
  RoomBots? _bots;
  late final RoomCommands _commands = RoomCommands(
    roomId: widget.roomId,
    me: widget.uid,
    myName: s(widget.prof['name']),
    myRole: s(widget.prof['role']),
    onMic: () => _cmdMic(),
    onLeave: () => Navigator.of(context).maybePop(),
    onGift: (u) => _cmdGift(u),
    onClear: () => _cmdClear(),
    snack: (m) {
      if (mounted) _snack(context, m);
    },
  );
  final Set<String> _mentioned = <String>{};
  final Map<String, GlobalKey> _nameKeys = <String, GlobalKey>{};
  final Map<String, bool> _mineByKey = <String, bool>{};
  List<String> _visibleKeys = <String>[];
  int _lastCount = 0;
  final GlobalKey _mentionRowKey = GlobalKey();
  final GlobalKey _sendBtnKey = GlobalKey();
final GlobalKey _fieldKey = GlobalKey();
  final GlobalKey _attachBtnKey = GlobalKey();
  final GlobalKey _wallBtnKey = GlobalKey();
  final GlobalKey _pollBtnKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    debugPrint('ROOM_ID ${widget.roomId}');
    _bots = RoomBots(
      roomId: widget.roomId,
      me: widget.uid,
      myName: s(widget.prof['name']),
      myRole: s(widget.prof['role']),
      roomName: s(widget.roomName),
    )..start();
    _sid = 'a${nowMs().toRadixString(36)}${Random().nextInt(999)}';
    _presence();
    _presTimer = Timer.periodic(const Duration(seconds: 45), (_) => _presence());
    _rectTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final dpr = MediaQuery.of(context).devicePixelRatio;
      for (final k in _visibleKeys.reversed.take(5)) {
        if (_mineByKey[k] == true) continue;
        final gk = _nameKeys[k];
        final b = gk?.currentContext?.findRenderObject() as RenderBox?;
        if (b == null || !b.hasSize || b.size.width < 5) continue;
        final o = b.localToGlobal(Offset.zero);
        debugPrint('MSG_NAME $k x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
            'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      }
      for (final e in {
        'ROOM_SEND': _sendBtnKey,
        'ROOM_FIELD': _fieldKey,
        'ROOM_SETTINGS': RoomSettingsButton.rectKey,
        'ROOM_ATTACH': _attachBtnKey
      }.entries) {
        final b = e.value.currentContext?.findRenderObject() as RenderBox?;
        if (b == null || !b.hasSize || b.size.width < 5) continue;
        final o = b.localToGlobal(Offset.zero);
        debugPrint('${e.key} x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
            'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      }
    });
  }

  Future<void> _presence() async {
    final sid = _sid;
    if (sid == null) return;
    try {
      final r = db.ref('presence/${widget.roomId}/$sid');
      await r.onDisconnect().remove();
      await r.set(<String, dynamic>{
        'uid': widget.uid,
        'name': s(widget.prof['name']),
        'role': s(widget.prof['role']),
        'color': s(widget.prof['color']),
        'country': s(widget.prof['country']),
        'ts': nowMs(),
        'typing': 0,
        'mic': 0,
      });
    } catch (_) {}
  }

  Future<void> _deleteMsg(String key, String name) async {
    if (!isStaff(s(widget.prof['role']))) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('مسح الرسالة', style: TextStyle(color: kText)),
        content: Text('تمسح رسالة $name؟', style: const TextStyle(color: kMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('امسح', style: TextStyle(color: Color(0xFFF87171)))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await db.ref('rooms/${widget.roomId}/messages/$key').remove();
    } catch (e) {
      if (mounted) _snack(context, friendlyMsg(e));
    }
  }

  @override
  void dispose() {
    _bots?.dispose();
    _presTimer?.cancel();
    _rectTimer?.cancel();
    final sid = _sid;
    if (sid != null) {
      () async {
        try {
          await db.ref('presence/${widget.roomId}/$sid').remove();
        } catch (_) {}
      }();
    }
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    // أوامر الشات زي الموقع: /نرد /مايك /خروج /اخفاء /هدية /clear
    if (text.startsWith('/')) {
      final handled = await _commands.handle(text);
      if (handled) {
        _input.clear();
        return;
      }
    }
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
      // خبرة الرسالة زي الموقع (+3) وعدّاد الرسايل
      try {
        final xpRef = db.ref('users/${widget.uid}/xp');
        final xpSnap = await xpRef.get();
        await xpRef.set(i(xpSnap.value) + xpMsg);
        final mcRef = db.ref('users/${widget.uid}/msgCount');
        final mcSnap = await mcRef.get();
        await mcRef.set(i(mcSnap.value) + 1);
      } catch (_) {}
    } catch (e) {
      if (mounted) _snack(context, 'الرسالة مبعتتش: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _cmdMic() async {
    final f = voiceJoinFirstFree;
    if (f == null) {
      _snack(context, 'المايك مش جاهز');
      return;
    }
    try {
      await f();
    } catch (_) {}
  }

  Future<void> _cmdGift(String username) async {
    final key = username.replaceFirst(RegExp(r'^@'), '').toLowerCase();
    String uid = '';
    String name = '';
    try {
      final snap = await db.ref('users').get();
      final v = snap.value;
      if (v is Map) {
        for (final e in v.entries) {
          final m = e.value is Map ? Map<String, dynamic>.from(e.value as Map) : <String, dynamic>{};
          final un = s(m['username']).toLowerCase();
          final nm = s(m['name']).toLowerCase();
          if (un == key || nm == key) {
            uid = e.key.toString();
            name = s(m['name']).isEmpty ? e.key.toString() : s(m['name']);
            break;
          }
        }
      }
    } catch (_) {}
    if (uid.isEmpty) {
      _snack(context, 'مفيش عضو بالاسم ده');
      return;
    }
    var bal = 0;
    var gld = 0;
    try {
      bal = i((await db.ref('users/${widget.uid}/coins').get()).value);
      gld = i((await db.ref('users/${widget.uid}/gold').get()).value);
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => GiftSheet(
        me: widget.uid,
        myName: s(widget.prof['name']),
        toUid: uid,
        toName: name,
        roomId: widget.roomId,
        balance: bal,
        gold: gld,
      ),
    );
    debugPrint('CMD_GIFT uid=$uid');
  }

  Future<void> _cmdClear() async {
    try {
      await db.ref('rooms/${widget.roomId}/messages').remove();
      try {
        await db.ref('likes/${widget.roomId}').remove();
      } catch (_) {}
      debugPrint('CMD_CLEAR room=${widget.roomId}');
      _snack(context, 'اتمسحت كل رسايل الغرفة');
    } catch (e) {
      _snack(context, 'المسح مشتغلش');
    }
  }

  Future<void> _insertMention(String handle) async {
    var h = handle.trim().replaceAll('@', '');
    // المنشن في الموقع بيتعرف باليوزرنيم مش بالاسم الظاهر، فلو اللي جالنا
    // uid بنجيب اليوزرنيم بتاعه من users/{uid}/username.
    if (h.length > 20 && !h.contains(' ')) {
      try {
        final u = await db.ref('users/$h/username').get();
        final un = s(u.value).trim();
        if (un.isNotEmpty) h = un;
      } catch (_) {}
    }
    if (h.isEmpty) return;
    final cur = _input.text;
    final sep = (cur.isEmpty || cur.endsWith(' ')) ? '' : ' ';
    _input.text = '$cur$sep@$h ';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
    _inputFocus.requestFocus();
    debugPrint('MENTION_INSERT handle=$h text=${_input.text}');
    setState(() {});
  }

  Future<void> _pickMention() async {
    Map<String, dynamic> users = <String, dynamic>{};
    try {
      final snap = await db.ref('users').get();
      users = asMap(snap.value);
    } catch (_) {}
    if (!mounted) return;
    final rows = users.entries
        .map((e) => MapEntry(e.key, asMap(e.value)))
        .where((e) => s(e.value['name']).isNotEmpty || s(e.value['username']).isNotEmpty)
        .toList();
    rows.sort((a, b) => s(a.value['name']).compareTo(s(b.value['name'])));
    Timer.periodic(const Duration(seconds: 2), (t) {
      if (!mounted || _mentionRowKey.currentContext == null) {
        if (!mounted) t.cancel();
        return;
      }
      final b = _mentionRowKey.currentContext?.findRenderObject() as RenderBox?;
      if (b != null && b.hasSize && b.size.width > 5) {
        final o = b.localToGlobal(Offset.zero);
        final dpr = MediaQuery.of(context).devicePixelRatio;
        debugPrint('MENTION_ROW0 x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
            'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      }
    });
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: SizedBox(
          height: 420,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('منشن مين؟',
                    style: TextStyle(color: kText, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (c2, i) {
                    final u = rows[i].value;
                    final handle = s(u['username']).isEmpty
                        ? s(u['name'])
                        : s(u['username']);
                    return ListTile(
                      key: i == 0 ? _mentionRowKey : null,
                      leading: Avatar(
                          uid: rows[i].key,
                          name: s(u['name']),
                          role: s(u['role']),
                          size: 30),
                      title: Text(s(u['name']).isEmpty ? handle : s(u['name']),
                          style: const TextStyle(color: kText, fontSize: 13.5)),
                      subtitle: Text('@$handle',
                          style: const TextStyle(color: kMuted, fontSize: 11)),
                      onTap: () {
                        Navigator.pop(c2);
                        final cur = _input.text;
                        _input.text = cur.isEmpty || cur.endsWith(' ')
                            ? '$cur@$handle '
                            : '$cur @$handle ';
                        debugPrint('MENTION_PICK handle=$handle');
                        setState(() {});
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _lastSoundKey = '';

  void _newMessageSound(Map<dynamic, dynamic> data) {
    final keys = data.keys.map((e) => s(e)).toList()..sort();
    if (keys.isEmpty) return;
    final k = keys.last;
    if (_lastSoundKey.isEmpty) {
      _lastSoundKey = k;
      return;
    }
    if (k == _lastSoundKey) return;
    _lastSoundKey = k;
    final m = asMap(data[k]);
    if (s(m['uid']) == widget.uid) return;
    if (s(m['type']) == 'sys' || s(m['bot']) == '1' || m['bot'] == 1) return;
    if (_mentioned.contains(k)) return;
    AppSounds.msg();
    debugPrint('MSG_SOUND key=$k');
  }

  void _checkMentions(Map<dynamic, dynamic> data) {
    final meUser = s(widget.prof['username']);
    final meName = s(widget.prof['name']);
    if (meUser.isEmpty && meName.isEmpty) return;
    final keys = data.keys.map((e) => s(e)).toList()..sort();
    for (final k in keys.reversed.take(6)) {
      if (_mentioned.contains(k)) continue;
      final m = asMap(data[k]);
      if (s(m['uid']) == widget.uid) continue;
      final txt = s(m['text']);
      if (txt.isEmpty) continue;
      if ((meUser.isNotEmpty && txt.contains('@$meUser')) ||
          (meName.isNotEmpty && txt.contains('@$meName'))) {
        _mentioned.add(k);
        debugPrint('MENTION_HIT key=$k from=${s(m['name'])}');
        AppSounds.mention();
        if (mounted) {
          _snack(context, '${s(m['name']).isEmpty ? 'حد' : s(m['name'])} منشنك');
        }
      }
    }
  }

  Future<void> _sendImage() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final data = await pickImageData();
      if (data == null) return;
      if (data.startsWith('ERR:')) {
        if (mounted) {
          _snack(context,
              data == 'ERR:big' ? 'الصورة كبيرة — جرّب صورة أصغر' : 'مش عارف أفتح الصورة');
        }
        return;
      }
      final m = <String, dynamic>{
        'uid': widget.uid,
        'name': s(widget.prof['name']).isEmpty ? 'عضو' : s(widget.prof['name']),
        'role': s(widget.prof['role']).isEmpty ? 'member' : s(widget.prof['role']),
        'color': s(widget.prof['color']).isEmpty
            ? '#22d3ee'
            : s(widget.prof['color']),
        'type': 'image',
        'text': '[صورة]',
        'img': data,
        'ts': nowMs(),
      };
      await db.ref('rooms/${widget.roomId}/messages').push().set(m);
    } catch (e) {
      if (mounted) _snack(context, 'الصورة مبعتتش: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showAttach() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined, color: kAccent),
              title: const Text('صورة', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(c);
                _sendImage();
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: kAccent),
              title: const Text('فيديو', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(c);
                _sendVideo();
              },
            ),
            RectLogger(
              tag: 'ROOM_YOUTUBE_BTN',
              child: ListTile(
              key: const ValueKey('ROOM_YOUTUBE'),
              leading: const Icon(Icons.play_circle_outline, color: kAccent),
              title: const Text('يوتيوب', style: TextStyle(color: kText)),
              subtitle: const Text('دوّر وشغّل جوه التطبيق',
                  style: TextStyle(color: kMuted, fontSize: 11)),
              onTap: () {
                Navigator.pop(c);
                showYoutubeSheet(context, roomName: widget.roomName);
              },
              ),
            ),
            RectLogger(
              tag: 'ROOM_POLL_BTN',
              child: ListTile(
              key: const ValueKey('ROOM_POLL'),
              leading: const Icon(Icons.bar_chart, color: kAccent),
              title: const Text('استفتاءات الغرفة', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(c);
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PollsScreen(
                    roomId: widget.roomId,
                    roomName: widget.roomName,
                    uid: widget.uid,
                    prof: widget.prof,
                  ),
                ));
              },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendVideo() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final data = await pickVideoData();
      if (data == null) return;
      if (data.startsWith('ERR:')) {
        if (mounted) {
          _snack(context,
              data == 'ERR:big' ? 'الفيديو كبير — جرّب فيديو أقصر' : 'مش عارف أفتح الفيديو');
        }
        return;
      }
      final m = <String, dynamic>{
        'uid': widget.uid,
        'name': s(widget.prof['name']).isEmpty ? 'عضو' : s(widget.prof['name']),
        'role': s(widget.prof['role']).isEmpty ? 'member' : s(widget.prof['role']),
        'color': s(widget.prof['color']).isEmpty
            ? '#22d3ee'
            : s(widget.prof['color']),
        'type': 'video',
        'text': '[فيديو]',
        'vid': data,
        'ts': nowMs(),
      };
      await db.ref('rooms/${widget.roomId}/messages').push().set(m);
    } catch (e) {
      if (mounted) _snack(context, 'الفيديو مبعتش: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    onlineGamesRoom = widget.roomId;
    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
        title: Text(widget.roomName),
        actions: [
          if (isStaff(s(widget.prof['role'])))
            LiveMap(
              query: () => db.ref('rooms/${widget.roomId}'),
              builder: (context, data, err, retry) {
                final room = asMap(data);
                if (room.isEmpty) return const SizedBox.shrink();
                return RoomSettingsButton(roomId: widget.roomId, room: room);
              },
            ),
          IconButton(
            key: const ValueKey('ROOM_WALL_BTN'),
            tooltip: 'حيطة الغرفة',
            icon: const Icon(Icons.forum_outlined, color: Colors.white),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => WallScreen(
                roomId: widget.roomId,
                roomName: widget.roomName,
                uid: widget.uid,
                prof: widget.prof,
              ),
            )),
          ),
          IconButton(
            tooltip: 'ألعاب الغرفة',
            icon: const Icon(Icons.sports_esports, color: Colors.white),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => OnlineGamesPanel(
                roomId: widget.roomId,
                roomName: widget.roomName,
                uid: widget.uid,
                myName: s(widget.prof['name']),
              ),
            )),
          ),
          LiveMap(
            query: () => db.ref('presence/${widget.roomId}'),
            builder: (context, data, err, retry) {
              final n = data == null
                  ? 0
                  : data.values
                      .map((v) => s(asMap(v)['uid']))
                      .where((x) => x.isNotEmpty)
                      .toSet()
                      .length;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  child: Text('$n متصل',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12)),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          VoiceBar(
            roomId: widget.roomId,
            me: widget.uid,
            myName: s(widget.prof['name']),
          ),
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
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  _checkMentions(data);
                  _newMessageSound(data);
                  if (_scroll.hasClients && keys.length != _lastCount) {
                    _lastCount = keys.length;
                    _scroll.jumpTo(_scroll.position.maxScrollExtent);
                  }
                });
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  itemCount: keys.length,
                  itemBuilder: (context, idx) {
                    final m = asMap(data[keys[idx]]);
                    final mk = keys[idx];
                    _visibleKeys = keys;
                    _mineByKey[mk] = s(m['uid']) == widget.uid;
                    final bubble = _Bubble(
                        nameKey: _nameKeys.putIfAbsent(mk, () => GlobalKey()),
                        m: m,
                        mine: s(m['uid']) == widget.uid,
                        roomId: widget.roomId,
                        uid: widget.uid,
                        onNameTap: _insertMention,
                        mentioned: _mentioned.contains(keys[idx]));
                    if (!isStaff(s(widget.prof['role']))) return bubble;
                    return GestureDetector(
                      onLongPress: () => _deleteMsg(
                          keys[idx], s(m['name']).isEmpty ? 'عضو' : s(m['name'])),
                      child: bubble,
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
                  IconButton(
                    key: _attachBtnKey,
                    onPressed: _sending ? null : _showAttach,
                    icon: const Icon(Icons.attach_file, color: kMuted),
                    tooltip: 'ابعت مرفق',
                  ),
                  Expanded(
                    child: TextField(
                      key: _fieldKey,
                      controller: _input,
                      focusNode: _inputFocus,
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
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [kAccent2, kAccent],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      key: _sendBtnKey,
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send, size: 20, color: Colors.white),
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
  const _Bubble(
      {required this.m,
      required this.mine,
      required this.roomId,
      required this.uid,
      this.onNameTap,
      this.nameKey,
      this.mentioned = false});
  final Map<String, dynamic> m;
  final bool mine;
  final String roomId;
  final String uid;
  final void Function(String handle)? onNameTap;
  final Key? nameKey;
  final bool mentioned;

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
        case 'voice':
          text = '';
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
    // His site's own rule (v87/v90): every message is plain text with the
    // sender's name inline, on the surface, his own included. No filled bubble.
    final nameColor = mentioned ? const Color(0xFFF59E0B) : roleColor(s(m['role']));
    final content = Column(
      crossAxisAlignment:
          mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: GestureDetector(
                key: nameKey,
                onTap: onNameTap == null
                    ? null
                    : () => onNameTap!(s(m['username']).isNotEmpty
                        ? s(m['username'])
                        : s(m['uid'])),
                child: Text(
                  s(m['name']).isEmpty ? 'عضو' : s(m['name']),
                  style: TextStyle(
                      color: nameColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      decoration: TextDecoration.underline,
                      decorationStyle: TextDecorationStyle.dotted),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(hhmm(m['ts']),
                style: const TextStyle(color: kMuted, fontSize: 9.5)),
          ],
        ),
        if (s(m['vid']).isNotEmpty && decodeDataUrl(s(m['vid'])) != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: VideoThumb(data: s(m['vid'])),
          ),
        if (type == 'voice' && s(asMap(m['meta'])['src']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: VoiceNoteBubble(
              src: s(asMap(m['meta'])['src']),
              dur: i(asMap(m['meta'])['dur']),
              mine: mine,
            ),
          ),
        if (s(m['img']).isNotEmpty && decodeDataUrl(s(m['img'])) != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                decodeDataUrl(s(m['img']))!,
                width: 210,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Text('[صورة]', style: TextStyle(color: kMuted)),
              ),
            ),
          ),
        if (text.isNotEmpty && text != '[صورة]' && text != '[فيديو]')
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(text,
                style: const TextStyle(
                    color: kText, fontSize: 13.5, height: 1.62)),
          ),
      ],
    );
    final av = FrameAvatar(
        uid: s(m['uid']), name: s(m['name']), role: s(m['role']), size: 30);
    return Container(
      decoration: mentioned
          ? BoxDecoration(
              color: kAccent.withValues(alpha: 0.10),
              border: Border(
                  right: BorderSide(color: kAccent, width: 2)),
            )
          : null,
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: mine
            ? [
                av,
                const SizedBox(width: 8),
                Expanded(child: content),
              ]
            : [
                Expanded(child: content),
                const SizedBox(width: 8),
                av,
              ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الأعضاء
// ---------------------------------------------------------------------------

class MembersTab extends StatefulWidget {
  const MembersTab({
    super.key,
    required this.uid,
    required this.nameOf,
    required this.me,
    required this.myName,
  });
  final String uid;
  final String Function(String) nameOf;
  final String me;
  final String myName;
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
                  return RectLogger(
                    tag: 'MEMBER_ROW$idx',
                    child: ListTile(
                    leading: FrameAvatar(uid: u, name: name, size: 40),
                    title: DisplayName(
                        uid: u,
                        fallback: name,
                        style: const TextStyle(color: kText)),
                    subtitle: Text('@$name',
                        style: const TextStyle(color: kMuted, fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right, color: kMuted),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfileScreen(
                          uid: u,
                          fallbackName: name,
                          me: widget.me,
                          myName: widget.myName),
                    )),
                    ),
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
  const ProfileScreen({
    super.key,
    required this.uid,
    required this.fallbackName,
    this.me = '',
    this.myName = '',
    this.roomId = '',
  });
  final String uid;
  final String fallbackName;
  final String me;
  final String myName;
  final String roomId;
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
      'cover',
      'verified',
      'title',
      'createdAt',
      'profLock',
      'xp',
      'frame',
      'gold'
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

  String? _img(dynamic v) {
    final t = s(v).trim();
    return t.startsWith('http') ? t : null;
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
          final cover = _img(u['cover']);
          final verified = u['verified'] == true;
          final created = i(u['createdAt']);
          debugPrint('PROF_NAME $name');
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 130,
                width: double.infinity,
                child: cover == null
                    ? Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [kCard2, kBg],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      )
                    : Image.network(cover,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(color: kCard2)),
              ),
              Transform.translate(
                offset: const Offset(0, -40),
                child: Column(
                  children: [
                    FrameAvatar(
                        uid: widget.uid, name: name, role: role, size: 88, radius: 44),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: kText,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold)),
                        ),
                        if (verified) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.verified, color: Color(0xFF3B82F6), size: 18),
                        ],
                      ],
                    ),
                    if (s(u['title']).isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(s(u['title']),
                          style: const TextStyle(color: kMuted, fontSize: 12)),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: roleColor(role).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(roleLabel(role),
                          style: TextStyle(
                              color: roleColor(role),
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),
                    _LevelChip(xp: i(u['xp'])),
                    if (widget.me.isNotEmpty && widget.uid == widget.me)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.storefront_outlined,
                              size: 16, color: kText),
                          label: const Text('المتجر',
                              style: TextStyle(color: kText, fontSize: 13)),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ShopScreen(
                                me: widget.me,
                                myName: widget.myName,
                                myRole: s(u['role']).isEmpty ? 'member' : s(u['role']),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (widget.me.isNotEmpty && widget.uid != widget.me)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: RectLogger(
                          tag: 'PROF_GIFT_BTN',
                          child: OutlinedButton.icon(
                          icon: const Text('🎁', style: TextStyle(fontSize: 16)),
                          label: const Text('ابعت هدية'),
                          onPressed: () async {
                            var bal = 0;
                            var gld = 0;
                            try {
                              final snap =
                                  await db.ref('users/${widget.me}/coins').get();
                              bal = i(snap.value);
                            } catch (_) {}
                            try {
                              final snap =
                                  await db.ref('users/${widget.me}/gold').get();
                              gld = i(snap.value);
                            } catch (_) {}
                            if (!context.mounted) return;
                            showModalBottomSheet(
                              context: context,
                              backgroundColor: Colors.transparent,
                              isScrollControlled: true,
                              builder: (_) => GiftSheet(
                                me: widget.me,
                                myName: widget.myName,
                                toUid: widget.uid,
                                toName: name,
                                roomId: widget.roomId,
                                balance: bal,
                                gold: gld,
                              ),
                            );
                          },
                        ),
                        ),
                      ),
                    if (widget.me.isNotEmpty && widget.uid != widget.me)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.visibility_off_outlined,
                              size: 16, color: kMuted),
                          label: const Text('صارحني'),
                          onPressed: () => sarihCompose(
                            context,
                            me: widget.me,
                            toUid: widget.uid,
                            toName: name,
                          ),
                        ),
                      ),
                    if (loading)
                      const Padding(
                        padding: EdgeInsets.all(18),
                        child: CircularProgressIndicator(color: kAccent),
                      ),
                    if (locked)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('الملف مقفول',
                            style: TextStyle(color: kMuted, fontSize: 13)),
                      ),
                    if (s(u['bio']).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Card(
                          color: kCard,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(s(u['bio']),
                                style: const TextStyle(color: kText, height: 1.4)),
                          ),
                        ),
                      ),
                    if (u.isNotEmpty && !locked) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: Row(
                          children: [
                            _stat('النقاط', '${i(u['coins'])}'),
                            _stat('الذهب', '${i(u['gold'])}'),
                            _stat('الرسايل', '${i(u['msgCount'])}'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            if (s(u['username']).isNotEmpty)
                              _kv('اسم المستخدم', s(u['username'])),
                            if (created > 0)
                              _kv('عضو من',
                                  '${DateTime.fromMillisecondsSinceEpoch(created).year}'),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(compactNum(value),
                  maxLines: 1,
                  style: const TextStyle(
                      color: kText, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(color: kMuted, fontSize: 11)),
          ],
        ),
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
      query: () => db.ref('dmSeen/$uid'),
      builder: (context, seen, seenErr, seenRetry) => LiveMap(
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
              leading: FrameAvatar(uid: other, name: name, size: 40),
              title: DisplayName(
                  uid: other,
                  fallback: name,
                  style: const TextStyle(color: kText)),
              subtitle: Text(
                s(it['lastText']).isEmpty ? '—' : s(it['lastText']),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kMuted, fontSize: 12),
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(sinceLabel(it['lastTs']),
                      style: const TextStyle(color: kMuted, fontSize: 11)),
                  const SizedBox(height: 4),
                  Builder(builder: (_) {
                    final seenTs = i(seen == null ? null : seen[other]);
                    final last = i(it['lastTs']);
                    final unread = s(it['lastFrom']) != uid &&
                        last > 0 &&
                        (seenTs == 0 || last > seenTs);
                    if (!unread) return const SizedBox.shrink();
                    return Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                          color: kAccent, shape: BoxShape.circle),
                    );
                  }),
                ],
              ),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => DmScreen(me: uid, other: other, title: name),
              )),
            );
          },
        );
      },
      ),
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
  Map<String, dynamic>? _reply;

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
      final msg = <String, dynamic>{
        'uid': widget.me,
        'to': widget.other,
        'text': text,
        'ts': ts,
      };
      if (_reply != null) {
        msg['replyTo'] = {
          'name': s(_reply!['name']),
          'text': s(_reply!['text']),
        };
      }
      await db.ref('dms/$_key/messages').push().set(msg);
      setState(() => _reply = null);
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

  Future<void> _sendImage() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final data = await pickImageData();
      if (data == null) return;
      if (data.startsWith('ERR:')) {
        if (mounted) {
          _snack(context,
              data == 'ERR:big' ? 'الصورة كبيرة — جرّب صورة أصغر' : 'مش عارف أفتح الصورة');
        }
        return;
      }
      final ts = nowMs();
      final msg = <String, dynamic>{
        'uid': widget.me,
        'to': widget.other,
        'type': 'image',
        'text': '[صورة]',
        'img': data,
        'ts': ts,
      };
      await db.ref('dms/$_key/messages').push().set(msg);
      try {
        await db.ref('dmIndex/${widget.me}/${widget.other}').update({
          'other': widget.other,
          'lastText': '[صورة]',
          'lastFrom': widget.me,
          'lastTs': ts,
        });
        await db.ref('dmIndex/${widget.other}/${widget.me}').update({
          'other': widget.me,
          'lastText': '[صورة]',
          'lastFrom': widget.me,
          'lastTs': ts,
        });
      } catch (_) {}
    } catch (e) {
      if (mounted) _snack(context, 'الصورة مبعتتش: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showAttach() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined, color: kAccent),
              title: const Text('صورة', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(c);
                _sendImage();
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: kAccent),
              title: const Text('فيديو', style: TextStyle(color: kText)),
              onTap: () {
                Navigator.pop(c);
                _sendVideo();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendVideo() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final data = await pickVideoData();
      if (data == null) return;
      if (data.startsWith('ERR:')) {
        if (mounted) {
          _snack(context,
              data == 'ERR:big' ? 'الفيديو كبير — جرّب فيديو أقصر' : 'مش عارف أفتح الفيديو');
        }
        return;
      }
      final ts = nowMs();
      final msg = <String, dynamic>{
        'uid': widget.me,
        'to': widget.other,
        'type': 'video',
        'text': '[فيديو]',
        'vid': data,
        'ts': ts,
      };
      await db.ref('dms/$_key/messages').push().set(msg);
      try {
        await db.ref('dmIndex/${widget.me}/${widget.other}').update({
          'other': widget.other,
          'lastText': '[فيديو]',
          'lastFrom': widget.me,
          'lastTs': ts,
        });
        await db.ref('dmIndex/${widget.other}/${widget.me}').update({
          'other': widget.me,
          'lastText': '[فيديو]',
          'lastFrom': widget.me,
          'lastTs': ts,
        });
      } catch (_) {}
    } catch (e) {
      if (mounted) _snack(context, 'الفيديو مبعتش: ${friendlyAuth(e)}');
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
                    final type = s(m['type']).isEmpty ? 'text' : s(m['type']);
                    final meta = asMap(m['meta']);
                    final src = s(meta['src']);
                    final replyTo = asMap(m['replyTo']);
                    Widget inner;
                    final vidData = s(m['vid']).isNotEmpty
                        ? decodeDataUrl(s(m['vid']))
                        : null;
                    final imgData = s(m['img']).isNotEmpty
                        ? decodeDataUrl(s(m['img']))
                        : decodeDataUrl(src);
                    if (vidData != null) {
                      inner = VideoThumb(data: s(m['vid']));
                    } else if (imgData != null) {
                      inner = ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(imgData,
                            width: 200,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Text('[صورة]',
                                style: TextStyle(color: kMuted))),
                      );
                    } else if (type == 'image' && src.isNotEmpty) {
                      inner = ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(src,
                            width: 200,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Text('[صورة]',
                                style: TextStyle(color: kMuted))),
                      );
                    } else if (type == 'voice') {
                      inner = Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.mic, size: 16, color: mine ? Colors.white : kAccent),
                          const SizedBox(width: 6),
                          Text('ريكورد',
                              style: TextStyle(
                                  color: mine ? Colors.white : kText, fontSize: 13)),
                        ],
                      );
                    } else {
                      inner = Text(
                        s(m['text']).isEmpty ? '[مرفق]' : s(m['text']),
                        style: TextStyle(
                            color: mine ? Colors.white : kText, fontSize: 14),
                      );
                    }
                    final bubble = Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      constraints: const BoxConstraints(maxWidth: 280),
                      decoration: BoxDecoration(
                        color: mine ? kAccent : kCard,
                        border: mine
                            ? Border.all(color: Colors.white24)
                            : Border.all(
                                color: kAccent.withValues(alpha: 0.18)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (replyTo.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: mine
                                    ? Colors.black.withValues(alpha: 0.18)
                                    : kCard2,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s(replyTo['name']),
                                      style: TextStyle(
                                          color: mine ? Colors.white : kAccent,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold)),
                                  Text(s(replyTo['text']),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: mine ? Colors.white70 : kMuted,
                                          fontSize: 11)),
                                ],
                              ),
                            ),
                          inner,
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(hhmm(m['ts']),
                                  style: TextStyle(
                                      color: mine ? Colors.white70 : kMuted,
                                      fontSize: 10)),
                              if (mine) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.done_all,
                                    size: 12, color: Colors.white70),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                    final swipe = GestureDetector(
                      onHorizontalDragEnd: (_) => setState(() => _reply = {
                            'name': mine ? 'أنا' : widget.title,
                            'text': s(m['text']).isEmpty ? '[مرفق]' : s(m['text']),
                          }),
                      child: bubble,
                    );
                    if (mine) {
                      return Align(
                          alignment: AlignmentDirectional.centerEnd, child: swipe);
                    }
                    return Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Avatar(uid: widget.other, name: widget.title, size: 26),
                          const SizedBox(width: 6),
                          Flexible(child: swipe),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_reply != null)
            Container(
              color: kCard2,
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  Container(width: 3, height: 30, color: kAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('رد على ${s(_reply!['name'])}',
                            style: const TextStyle(
                                color: kAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.bold)),
                        Text(s(_reply!['text']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: kMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18, color: kMuted),
                    onPressed: () => setState(() => _reply = null),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              color: kCard,
              child: Row(
                children: [
                  IconButton(
                    onPressed: _sending ? null : _showAttach,
                    icon: const Icon(Icons.attach_file, color: kMuted),
                    tooltip: 'ابعت مرفق',
                  ),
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
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [kAccent2, kAccent],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send, size: 20, color: Colors.white),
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
// الإشعارات
// ---------------------------------------------------------------------------

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: LiveMap(
        query: () => db.ref('notifs/$uid'),
        builder: (context, data, err, retry) {
          if (err != null) return _ErrBox(message: err, onRetry: retry);
          if (data == null) {
            return const Center(child: CircularProgressIndicator(color: kAccent));
          }
          final rows = data.entries.map((e) => asMap(e.value)).toList();
          rows.sort((a, b) => i(b['ts']).compareTo(i(a['ts'])));
          if (rows.isEmpty) {
            return const Center(
                child: Text('مفيش إشعارات', style: TextStyle(color: kMuted)));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final n = rows[idx];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s(n['icon']).isEmpty ? '🔔' : s(n['icon']),
                        style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s(n['text']),
                              style: const TextStyle(color: kText, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(sinceLabel(n['ts']),
                              style: const TextStyle(color: kMuted, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ملفي
// ---------------------------------------------------------------------------

final GlobalKey _editProfKey = GlobalKey();

class MeTab extends StatefulWidget {
  const MeTab({super.key, required this.prof, required this.uid});
  final Map<String, dynamic> prof;
  final String uid;

  @override
  State<MeTab> createState() => _MeTabState();
}

class _MeTabState extends State<MeTab> {
  Timer? _t;
  final GlobalKey _shopKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final b = _editProfKey.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) return;
      final o = b.localToGlobal(Offset.zero);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      debugPrint('PROF_EDIT_BTN x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
          'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      final sb = _shopKey.currentContext?.findRenderObject() as RenderBox?;
      if (sb != null && sb.hasSize && sb.size.width > 5) {
        final so = sb.localToGlobal(Offset.zero);
        debugPrint('SHOP_ENTRY x=${(so.dx * dpr).round()} y=${(so.dy * dpr).round()} '
            'w=${(sb.size.width * dpr).round()} h=${(sb.size.height * dpr).round()}');
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prof = widget.prof;
    final uid = widget.uid;
    final name = s(prof['name']).isNotEmpty ? s(prof['name']) : s(prof['username']);
    final role = s(prof['role']).isEmpty ? 'member' : s(prof['role']);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: FrameAvatar(uid: uid, name: name, role: role, size: 80, radius: 40),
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
        if (s(prof['status']).isNotEmpty) ...[
          const SizedBox(height: 6),
          Center(
            child: Text(s(prof['status']),
                textAlign: TextAlign.center,
                style: const TextStyle(color: kMuted, fontSize: 12.5)),
          ),
        ],
        const SizedBox(height: 8),
        Center(child: _LevelChip(xp: i(prof['xp']))),
        const SizedBox(height: 14),
        Center(
          child: FilledButton.icon(
            key: _editProfKey,
            style: FilledButton.styleFrom(backgroundColor: kCard2),
            onPressed: () => showEditProfile(context, uid: uid, prof: prof),
            icon: const Icon(Icons.edit_outlined, size: 16, color: kText),
            label: const Text('تعديل الملف',
                style: TextStyle(color: kText, fontSize: 13)),
          ),
        ),
        const SizedBox(height: 18),
        Card(
          color: kCard,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.stars_outlined, color: kMuted),
                title: const Text('النقاط', style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text(compactNum('${i(prof['coins'])}'),
                    style: const TextStyle(color: kText, fontSize: 15)),
              ),
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined, color: kMuted),
                title: const Text('الذهب', style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text(compactNum('${i(prof['gold'])}'),
                    style: const TextStyle(color: kText, fontSize: 15)),
              ),
              ListTile(
                key: _shopKey,
                leading: const Icon(Icons.storefront_outlined, color: kMuted),
                title: const Text('المتجر — إطارات',
                    style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: const Icon(Icons.chevron_left, color: kMuted),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ShopScreen(me: uid, myName: name, myRole: role),
                )),
              ),
              ListTile(
                leading: const Icon(Icons.forum_outlined, color: kMuted),
                title: const Text('عدد الرسايل',
                    style: TextStyle(color: kMuted, fontSize: 13)),
                trailing: Text(compactNum('${i(prof['msgCount'])}'),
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
          child: Column(
            children: [
              ListTile(
                tileColor: kCard,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.visibility_off_outlined, color: kAccent),
                title: const Text('الرسايل المجهولة',
                    style: TextStyle(color: kText, fontSize: 14)),
                subtitle: const Text('صارحني — اللي حد بعتهولك من غير اسم',
                    style: TextStyle(color: kMuted, fontSize: 11)),
                trailing: const Icon(Icons.chevron_left, color: kMuted),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => SarihScreen(me: uid),
                )),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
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
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text('النسخة $kAppVersion — الصور والفيديو والمايك والرسايل المجهولة',
              style: TextStyle(color: kMuted, fontSize: 11)),
        ),
      ],
    );
  }
}


// ---------------------------------------------------------------------------
// فيديو في الشات
// ---------------------------------------------------------------------------

class VideoThumb extends StatelessWidget {
  const VideoThumb({super.key, required this.data});
  final String data;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => VideoScreen(data: data)),
      ),
      child: Container(
        width: 210,
        height: 140,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Center(
          child: Icon(Icons.play_circle_fill, size: 48, color: Colors.white70),
        ),
      ),
    );
  }
}

class VideoScreen extends StatefulWidget {
  const VideoScreen({super.key, required this.data});
  final String data;

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  VideoPlayerController? _c;
  String? _err;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final bytes = decodeDataUrl(widget.data);
      if (bytes == null) {
        setState(() => _err = 'الفيديو مش مقروء');
        return;
      }
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/clip_${bytes.length}.mp4');
      if (!await f.exists()) await f.writeAsBytes(bytes);
      final c = VideoPlayerController.file(f);
      await c.initialize();
      if (!mounted) return;
      setState(() => _c = c);
      c.play();
    } catch (e) {
      if (mounted) setState(() => _err = 'الفيديو مش راضي يشتغل');
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('فيديو')),
      body: Center(
        child: _err != null
            ? Text(_err!, style: const TextStyle(color: kMuted))
            : _c == null
                ? const CircularProgressIndicator(color: kAccent)
                : AspectRatio(
                    aspectRatio: _c!.value.aspectRatio,
                    child: VideoPlayer(_c!),
                  ),
      ),
      floatingActionButton: _c == null
          ? null
          : FloatingActionButton(
              backgroundColor: kAccent,
              onPressed: () {
                setState(() {
                  _c!.value.isPlaying ? _c!.pause() : _c!.play();
                });
              },
              child: Icon(_c!.value.isPlaying ? Icons.pause : Icons.play_arrow),
            ),
    );
  }
}

class PollsScreen extends StatelessWidget {
  const PollsScreen({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.uid,
    required this.prof,
  });
  final String roomId;
  final String roomName;
  final String uid;
  final Map<String, dynamic> prof;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
        title: Text('استفتاءات $roomName'),
        actions: [
          IconButton(
            key: const ValueKey('POLL_NEW'),
            tooltip: 'استفتاء جديد',
            icon: const Icon(Icons.add),
            onPressed: () async {
              await showCreatePoll(context,
                  roomId: roomId,
                  roomName: roomName,
                  uid: uid,
                  prof: prof);
            },
          ),
        ],
      ),
      body: LiveMap(
        query: () => db.ref('polls/$roomId'),
        builder: (context, data, err, retry) {
          final m = asMap(data);
          if (m.isEmpty) {
            return const Center(
              child: Text('مفيش استفتاءات لسه — اعمل واحد من +',
                  style: TextStyle(color: kMuted)),
            );
          }
          final ids = m.keys.map((k) => s(k)).toList()
            ..sort((a, b) =>
                (i(asMap(m[b])['ts'])).compareTo(i(asMap(m[a])['ts'])));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: ids.length,
            itemBuilder: (context, idx) =>
                PollCard(roomId: roomId, pid: ids[idx], uid: uid),
          );
        },
      ),
    );
  }
}


/// شريحة المستوى — نفس حساب الموقع (40*L*(L-1)) مع شريط تقدم.
class _LevelChip extends StatelessWidget {
  const _LevelChip({required this.xp});
  final int xp;

  @override
  Widget build(BuildContext context) {
    final li = levelInfo(xp);
    return Container(
      width: 230,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kCard2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('المستوى ${li.lvl}',
                  style: const TextStyle(
                      color: kText, fontSize: 12.5, fontWeight: FontWeight.bold)),
              const SizedBox(width: 6),
              Text('· ${titleOfLevel(li.lvl)}',
                  style: const TextStyle(color: kAccent, fontSize: 11.5)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: li.pct / 100,
              minHeight: 5,
              backgroundColor: kCard2,
              valueColor: const AlwaysStoppedAnimation<Color>(kAccent),
            ),
          ),
          const SizedBox(height: 4),
          Text('${li.got} / ${li.need} XP · باقي ${li.remain} للمستوى ${li.lvl + 1}',
              style: const TextStyle(color: kMuted, fontSize: 10)),
        ],
      ),
    );
  }
}
