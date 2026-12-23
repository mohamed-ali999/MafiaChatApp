import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'main.dart' show db, kCard, kCard2, kBg, kAccent, kText, kMuted, s, RectLogger;

/// يوتيوب جوه التطبيق — بحث زي الموقع (نفس البروكسي) وتشغيل في مشغل مدمج.
/// الـWebView هنا محصور في شاشة المشغل بس (embed)، مش أساس التطبيق.
const String _kProxyDefault = 'https://mafia-ai.max62076207.workers.dev';

Future<String> _proxy() async {
  try {
    final a = await db.ref('settings/aiProxy').get();
    final v = s(a.value).trim();
    if (v.isNotEmpty) return v;
  } catch (_) {}
  try {
    final b = await db.ref('settings/ai/proxy').get();
    final v = s(b.value).trim();
    if (v.isNotEmpty) return v;
  } catch (_) {}
  return _kProxyDefault;
}

class YtItem {
  YtItem(this.vid, this.title, this.channel, this.thumb);
  final String vid;
  final String title;
  final String channel;
  final String thumb;
}

Future<List<YtItem>> ytSearch(String q) async {
  final base = (await _proxy()).replaceAll(RegExp(r'/+$'), '');
  final uri = Uri.parse('$base/ytsearch?n=8&q=${Uri.encodeComponent(q)}');
  final res = await WebViewCompat.httpGet(uri);
  final out = <YtItem>[];
  if (res == null) return out;
  try {
    final j = jsonDecode(res);
    final items = (j is Map && j['items'] is List) ? j['items'] as List : const [];
    for (final it in items) {
      if (it is! Map) continue;
      final vid = s(it['id']);
      if (vid.isEmpty) continue;
      out.add(YtItem(
        vid,
        s(it['title']),
        s(it['channel']),
        s(it['thumb']).isEmpty ? 'https://i.ytimg.com/vi/$vid/mqdefault.jpg' : s(it['thumb']),
      ));
    }
  } catch (_) {}
  return out;
}

/// شيت البحث — زي شيت اليوتيوب في الموقع.
Future<void> showYoutubeSheet(BuildContext context, {String roomName = ''}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kCard,
    builder: (_) => const _YtSheet(),
  );
}

class _YtSheet extends StatefulWidget {
  const _YtSheet();
  @override
  State<_YtSheet> createState() => _YtSheetState();
}

class _YtSheetState extends State<_YtSheet> {
  final _q = TextEditingController();
  bool _busy = false;
  String _err = '';
  List<YtItem> _items = const [];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final q = _q.text.trim();
    if (q.length < 2) {
      setState(() => _err = 'اكتب كلمة للبحث');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final r = await ytSearch(q);
      if (!mounted) return;
      setState(() {
        _items = r;
        _busy = false;
        if (r.isEmpty) _err = 'مفيش نتايج — جرّب كلمة تانية';
      });
      debugPrint('YT_SEARCH q=$q n=${r.length}');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = 'البحث مشتغلش';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text('يوتيوب',
                  style: TextStyle(color: kText, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: RectLogger(
                      tag: 'YT_FIELD',
                      child: TextField(
                      controller: _q,
                      style: const TextStyle(color: kText),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _go(),
                      decoration: InputDecoration(
                        hintText: 'دوّر على أغنية أو فيديو',
                        hintStyle: const TextStyle(color: kMuted, fontSize: 13),
                        filled: true,
                        fillColor: kCard2,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  RectLogger(
                    tag: 'YT_SEARCH_BTN',
                    child: IconButton(
                      onPressed: _busy ? null : _go,
                      icon: const Icon(Icons.search, color: kAccent),
                    ),
                  ),
                ],
              ),
            ),
            if (_err.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_err,
                    style: const TextStyle(color: Color(0xFFF87171), fontSize: 12)),
              ),
            if (_busy) const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kAccent)),
            ),
            SizedBox(
              height: 320,
              child: ListView.builder(
                itemCount: _items.length,
                itemBuilder: (context, i) {
                  final it = _items[i];
                  return RectLogger(
                    tag: 'YT_ROW$i',
                    child: ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.network(it.thumb, width: 64, height: 40, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                              width: 64, height: 40, color: kCard2,
                              child: const Icon(Icons.play_arrow, color: kMuted))),
                    ),
                    title: Text(it.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kText, fontSize: 13)),
                    subtitle: Text(it.channel,
                        style: const TextStyle(color: kMuted, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => YoutubePlayerScreen(vid: it.vid, title: it.title),
                      ));
                    },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// المشغل نفسه — WebView على صفحة embed بس.
class YoutubePlayerScreen extends StatefulWidget {
  const YoutubePlayerScreen({super.key, required this.vid, this.title = ''});
  final String vid;
  final String title;

  @override
  State<YoutubePlayerScreen> createState() => _YoutubePlayerScreenState();
}

class _YoutubePlayerScreenState extends State<YoutubePlayerScreen> {
  late final WebViewController _c;
  bool _muted = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final url = 'https://www.youtube.com/embed/${Uri.encodeComponent(widget.vid)}'
        '?autoplay=1&playsinline=1&rel=0';
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kBg)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (!mounted) return;
          setState(() => _ready = true);
          debugPrint('YT_PLAYER_READY vid=${widget.vid}');
        },
        onWebResourceError: (e) {
          debugPrint('YT_PLAYER_ERR ${e.description}');
        },
      ))
      ..loadRequest(Uri.parse(url));
    debugPrint('YT_PLAYER_OPEN vid=${widget.vid}');
  }

  Future<void> _toggleMute() async {
    setState(() => _muted = !_muted);
    try {
      await _c.runJavaScript('''
        (function(){
          var v=document.querySelector('video');
          if(v){ v.muted=${_muted ? 'true' : 'false'}; }
        })();
      ''');
      debugPrint('YT_MUTE ${_muted ? 1 : 0}');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: Text(widget.title.isEmpty ? 'يوتيوب' : widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14)),
        actions: [
          IconButton(
            onPressed: _ready ? _toggleMute : null,
            icon: Icon(_muted ? Icons.volume_off : Icons.volume_up, color: kText),
          ),
        ],
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: WebViewWidget(controller: _c),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('المشغل جوه التطبيق — الفيديو بيفضل شغال وإنت في الغرفة.',
                style: TextStyle(color: kMuted, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }
}

/// طلب HTTP بسيط من غير أي حزمة إضافية (بنجيب البروكسي بالـWebView نفسه).
class WebViewCompat {
  static Future<String?> httpGet(Uri uri) async {
    // بنستخدم طلب من داخل صفحة blank عشان نتجنب مشاكل CORS.
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted);
    await c.loadHtmlString('<html><body>proxy</body></html>');
    try {
      final r = await c.runJavaScriptReturningResult('''
        (async function(){
          try {
            const r = await fetch(${jsonEncode(uri.toString())}, {cache:'no-store'});
            if(!r.ok) return '';
            return await r.text();
          } catch(e) { return ''; }
        })();
      ''');
      final t = r.toString();
      final unq = t.startsWith('"') && t.endsWith('"') ? jsonDecode(t) as String : t;
      return unq.isEmpty ? null : unq;
    } catch (_) {
      return null;
    }
  }
}
