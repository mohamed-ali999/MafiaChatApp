import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'main.dart' show kAccent, kCard2, kMuted, kText;

/// ريكورد صوتي في الشات — نفس شكل الموقع:
/// type = voice، والـ meta فيه src (data URL base64) و dur و mime.
/// الموقع بيسجل audio/webm من المتصفح؛ التطبيق بيسجل m4a (aacLc) والطرفين
/// بيشغّلوا بعض لأن المشغّل أندرويد بيفك الاتنين.
/// زر تشغيل ريكورد داخل رسالة.
class VoiceNoteBubble extends StatefulWidget {
  const VoiceNoteBubble({super.key, required this.src, required this.dur, this.mine = false});
  final String src;
  final int dur;
  final bool mine;

  @override
  State<VoiceNoteBubble> createState() => _VoiceNoteBubbleState();
}

class _VoiceNoteBubbleState extends State<VoiceNoteBubble> {
  final GlobalKey _playKey = GlobalKey();
  Timer? _rectTimer;
  VideoPlayerController? _c;
  bool _busy = false;
  bool _playing = false;
  double _pos = 0;
  String _err = '';
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _rectTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final b = _playKey.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) return;
      final o = b.localToGlobal(Offset.zero);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      debugPrint('VOICE_PLAYBTN x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
          'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
    });
  }

  @override
  void dispose() {
    _rectTimer?.cancel();
    _tick?.cancel();
    _c?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_busy) return;
    if (_playing) {
      await _c?.pause();
      setState(() => _playing = false);
      return;
    }
    setState(() => _busy = true);
    try {
      if (_c == null) {
        final src = widget.src;
        File? f;
        if (src.startsWith('data:')) {
          final i = src.indexOf('base64,');
          if (i < 0) throw 'bad data url';
          final bytes = base64Decode(src.substring(i + 7));
          final dir = await getTemporaryDirectory();
          f = File('${dir.path}/vn_play_${src.hashCode}.m4a');
          await f.writeAsBytes(bytes, flush: true);
        }
        final c = f != null
            ? VideoPlayerController.file(f)
            : VideoPlayerController.networkUrl(Uri.parse(src));
        await c.initialize();
        _c = c;
        c.addListener(() {
          if (!mounted) return;
          final p = c.value.position.inMilliseconds.toDouble();
          final t = c.value.duration.inMilliseconds.toDouble();
          setState(() {
            _pos = t <= 0 ? 0 : (p / t).clamp(0.0, 1.0);
            _playing = c.value.isPlaying;
          });
        });
      }
      await _c!.seekTo(Duration.zero);
      await _c!.play();
      debugPrint('VOICE_PLAY start dur=${_c!.value.duration.inMilliseconds}');
      setState(() => _playing = true);
    } catch (e) {
      debugPrint('VOICE_PLAY_ERR $e');
      setState(() => _err = 'مش عارف أشغّل الريكورد');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _fmt(int sec) {
    final m = sec ~/ 60;
    final s2 = sec % 60;
    return '$m:${s2.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final dur = widget.dur <= 0 ? 1 : widget.dur;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          key: _playKey,
          onTap: _toggle,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kCard2,
              borderRadius: BorderRadius.circular(20),
            ),
            child: _busy
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: kAccent),
                  )
                : Icon(_playing ? Icons.pause : Icons.play_arrow,
                    size: 20, color: kAccent),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              height: 6,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _pos,
                  minHeight: 6,
                  backgroundColor: kCard2,
                  valueColor: const AlwaysStoppedAnimation<Color>(kAccent),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(_err.isEmpty ? _fmt(dur) : _err,
                style: TextStyle(
                    color: _err.isEmpty ? kMuted : const Color(0xFFF87171),
                    fontSize: 10.5)),
          ],
        ),
      ],
    );
  }
}

/// شريط تسجيل ظاهر فوق صندوق الكتابة.
class RecordingBar extends StatelessWidget {
  const RecordingBar({super.key, required this.seconds, required this.onCancel, required this.onStop});
  final int seconds;
  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kCard2,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.fiber_manual_record, color: Color(0xFFF87171), size: 14),
          const SizedBox(width: 8),
          Text('بيسجل… ${seconds}s',
              style: const TextStyle(color: kText, fontSize: 12.5)),
          const Spacer(),
          TextButton(
            onPressed: onCancel,
            child: const Text('إلغاء', style: TextStyle(color: kMuted)),
          ),
          const SizedBox(width: 4),
          FilledButton(
            onPressed: onStop,
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            child: const Text('ابعت'),
          ),
        ],
      ),
    );
  }
}
