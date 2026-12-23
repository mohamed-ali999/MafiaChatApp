import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'main.dart'
    show db, s, i, asMap, nowMs, kAccent, kCard, kCard2, kText, kMuted,
        DisplayName, Avatar, isStaff;

/// Same ICE servers the site uses.
const Map<String, dynamic> _rtcConfig = {
  'iceServers': [
    {
      'urls': ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302']
    },
    {
      'urls': [
        'turn:global.relay.metered.ca:80',
        'turn:global.relay.metered.ca:80?transport=tcp',
        'turn:global.relay.metered.ca:443',
        'turns:global.relay.metered.ca:443?transport=tcp'
      ],
      'username': '96b589bea5e4c0041fce0136',
      'credential': '3JvqakLWH4xCne5V'
    }
  ]
};

/// Mic seats for a room, with real WebRTC audio between everyone on mic.
/// Node shapes match the site: mics/{room}/{seat} = uid and
/// signal/{room}/{uidA__uidB}/{offer|answer|ice/{uid}}.

/// فايربيز بيرجّع عقدة الكراسي أحياناً List (مفاتيح رقمية) مش Map،
/// فبنطبّعها لماب بمفاتيح نصية زي "1" و"2" و"3".
Map<String, dynamic> micSeatsMap(dynamic v) {
  final out = <String, dynamic>{};
  if (v is Map) {
    v.forEach((k, x) {
      if (x != null) out['$k'] = x;
    });
  } else if (v is List) {
    for (var i = 0; i < v.length; i++) {
      if (v[i] != null) out['$i'] = v[i];
    }
  }
  return out;
}

/// خطاف عام عشان أمر /مايك يقدر يقعدك على أول كرسي فاضي (زي الموقع).
Future<void> Function()? voiceJoinFirstFree;

class VoiceBar extends StatefulWidget {
  const VoiceBar({
    super.key,
    required this.roomId,
    required this.me,
    required this.myName,
  });
  final String roomId;
  final String me;
  final String myName;

  @override
  State<VoiceBar> createState() => _VoiceBarState();
}

class _VoiceBarState extends State<VoiceBar> {
  StreamSubscription<DatabaseEvent>? _micSub;
  Map<String, dynamic> _mics = <String, dynamic>{};
  int _seats = 3;
  int? _mySeat;
  bool _muted = false;
  bool _staffMuted = false;
  bool _busy = false;
  String _myRole = '';
  final Map<int, GlobalKey> _seatKeys = <int, GlobalKey>{};
  final GlobalKey _micBtnKey = GlobalKey();
  StreamSubscription<DatabaseEvent>? _muteSub;
  Timer? _statsTimer;
  String _lastStats = '';
  MediaStream? _local;
  final Map<String, RTCPeerConnection> _peers = <String, RTCPeerConnection>{};
  final Map<String, StreamSubscription<DatabaseEvent>> _sig =
      <String, StreamSubscription<DatabaseEvent>>{};

  @override
  void initState() {
    voiceJoinFirstFree = _joinFirstFree;
    super.initState();
    _loadSeatCount();
    db.ref('users/${widget.me}/role').get().then((v) {
      if (mounted) setState(() => _myRole = s(v.value));
    }).catchError((_) {});
    _muteSub = db.ref('voiceMute/${widget.roomId}/${widget.me}').onValue.listen((e) {
      final v = e.snapshot.value;
      final on = v == true || s(v) == 'true' || s(v) == '1';
      if (!mounted) return;
      setState(() => _staffMuted = on);
      if (on) {
        for (final t in _local?.getAudioTracks() ?? const []) {
          t.enabled = false;
        }
        setState(() => _muted = true);
      }
    }, onError: (_) {});
    _statsTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _logStats();
      _logRects();
    });
    _micSub = db.ref('mics/${widget.roomId}').onValue.listen((e) {
      try {
        // ignore: avoid_print
        print('MIC_MICS_RAW ${e.snapshot.value}');
      } catch (err) {
        // ignore: avoid_print
        print('MIC_MICS_THROW $err');
      }
      final v = micSeatsMap(e.snapshot.value);
      // ignore: avoid_print
      print('MIC_MICS n=${v.length} keys=${v.keys.join(",")}');
      if (!mounted) return;
      setState(() {
        _mics = v;
        final mine = v.entries
            .where((x) => s(asMap(x.value)['uid']) == widget.me)
            .map((x) => int.tryParse(x.key))
            .whereType<int>()
            .toList();
        _mySeat = mine.isEmpty ? null : mine.first;
      });
      _syncPeers();
    }, onError: (Object err) {
      // ignore: avoid_print
      print('MIC_MICS_ERR $err');
    });
  }

  void _logRects() {
    if (!mounted) return;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    void one(GlobalKey? k, String tag) {
      if (k == null) return;
      final b = k.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) return;
      final o = b.localToGlobal(Offset.zero);
      debugPrint('$tag x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
          'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
    }

    for (var n = 1; n <= _seats; n++) {
      one(_seatKeys[n], 'MIC_SEAT$n');
    }
    one(_micBtnKey, 'MIC_BTN');
  }

  Future<void> _loadSeatCount() async {
    try {
      final snap = await db.ref('rooms/${widget.roomId}/maxMics').get();
      final n = i(snap.value);
      if (!mounted) return;
      setState(() => _seats = n > 0 ? (n > 8 ? 8 : n) : 3);
    } catch (_) {}
  }

  void _logStats() {
    for (final e in _peers.entries) {
      final pc = e.value;
      final st = pc.connectionState;
      pc.getStats().then((stats) {
        var inBytes = 0;
        var level = 0.0;
        for (final r in stats) {
          if (r.type == 'inbound-rtp' && (r.values['kind'] == 'audio' || r.values['mediaType'] == 'audio')) {
            final b = r.values['bytesReceived'];
            if (b is int && b > inBytes) inBytes = b;
            final l = r.values['audioLevel'];
            if (l is num) level = l.toDouble();
          }
        }
        final line = 'MIC_STATS peer=${e.key} state=$st in_bytes=$inBytes level=${level.toStringAsFixed(3)}';
        if (line != _lastStats) {
          _lastStats = line;
          debugPrint(line);
        }
      }).catchError((_) {});
    }
  }

  Future<void> _staffAction(String uid, String action) async {
    if (!isStaff(_myRole)) return;
    try {
      if (action == 'mute') {
        await db.ref('voiceMute/${widget.roomId}/$uid').set(true);
      } else if (action == 'unmute') {
        await db.ref('voiceMute/${widget.roomId}/$uid').remove();
      } else if (action == 'drop') {
        final seat = _mics.entries
          .where((x) => s(asMap(x.value)['uid']) == uid)
          .map((x) => x.key)
          .toList();
        for (final k in seat) {
          await db.ref('mics/${widget.roomId}/$k').remove();
        }
      }
    } catch (_) {}
  }

  void _seatMenu(int seat, String uid) {
    if (uid.isEmpty || uid == widget.me || !isStaff(_myRole)) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.mic_off, color: kAccent),
              title: const Text('اكتم صوته'),
              onTap: () {
                Navigator.pop(ctx);
                _staffAction(uid, 'mute');
              },
            ),
            ListTile(
              leading: const Icon(Icons.mic, color: kAccent),
              title: const Text('شغّل صوته'),
              onTap: () {
                Navigator.pop(ctx);
                _staffAction(uid, 'unmute');
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Color(0xFFF87171)),
              title: const Text('شيله من المايك'),
              onTap: () {
                Navigator.pop(ctx);
                _staffAction(uid, 'drop');
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _joinFirstFree() async {
    for (var n = 1; n <= _seats; n++) {
      final row = _mics['$n'];
      final m = asMap(row);
      if (m.isEmpty && s(row).isEmpty) {
        await _join(n);
        return;
      }
    }
    debugPrint('CMD_MIC_FULL');
  }

  @override
  void dispose() {
    if (identical(voiceJoinFirstFree, _joinFirstFree)) {
      voiceJoinFirstFree = null;
    }
    _statsTimer?.cancel();
    _muteSub?.cancel();
    _micSub?.cancel();
    for (final x in _sig.values) {
      x.cancel();
    }
    for (final p in _peers.values) {
      p.close();
    }
    _local?.getTracks().forEach((t) => t.stop());
    _local?.dispose();
    super.dispose();
  }

  String _pair(String other) {
    final l = [widget.me, other]..sort();
    return '${l[0]}__${l[1]}';
  }

  void _syncPeers() {
    if (_local == null) return;
    // كراسي المايك في الموقع أوبجكت {uid,name,ts} مش نص، فبنقرا uid جواه
    final uids = _mics.values
        .map((v) {
          final m = asMap(v);
          return m.isEmpty ? s(v) : s(m['uid']);
        })
        .where((u) => u.isNotEmpty && u != widget.me)
        .toSet();
    for (final u in uids) {
      if (!_peers.containsKey(u)) _connect(u);
    }
    for (final u in _peers.keys.toList()) {
      if (!uids.contains(u)) _close(u);
    }
  }

  Future<void> _connect(String other) async {
    final local = _local;
    if (local == null) return;
    final pair = _pair(other);
    final offerer = widget.me.compareTo(other) < 0;
    RTCPeerConnection pc;
    try {
      pc = await createPeerConnection(_rtcConfig);
    } catch (_) {
      return;
    }
    _peers[other] = pc;
    for (final t in local.getTracks()) {
      try {
        await pc.addTrack(t, local);
      } catch (_) {}
    }
    pc.onIceCandidate = (c) {
      if (c.candidate == null) return;
      db.ref('signal/${widget.roomId}/$pair/ice/${widget.me}').push().set({
        'from': widget.me,
        'cand': c.toMap(),
        'ts': nowMs(),
      }).catchError((_) {});
    };

    _sig['sig_$other'] =
        db.ref('signal/${widget.roomId}/$pair').onValue.listen((e) async {
      final v = asMap(e.snapshot.value);
      try {
        if (offerer) {
          final sdp = asMap(asMap(v['answer'])['sdp']);
          if (sdp.isNotEmpty &&
              pc.signalingState !=
                  RTCSignalingState.RTCSignalingStateStable) {
            await pc.setRemoteDescription(
                RTCSessionDescription(s(sdp['sdp']), s(sdp['type'])));
          }
        } else {
          final sdp = asMap(asMap(v['offer'])['sdp']);
          if (sdp.isNotEmpty && pc.getRemoteDescription() == null) {
            await pc.setRemoteDescription(
                RTCSessionDescription(s(sdp['sdp']), s(sdp['type'])));
            final a = await pc.createAnswer();
            await pc.setLocalDescription(a);
            await db.ref('signal/${widget.roomId}/$pair/answer').set({
              'from': widget.me,
              'sdp': {'type': 'answer', 'sdp': a.sdp},
              'ts': nowMs(),
            });
          }
        }
      } catch (_) {}
    }, onError: (_) {});

    _sig['ice_$other'] =
        db.ref('signal/${widget.roomId}/$pair/ice/$other').onValue.listen((e) async {
      final m = asMap(e.snapshot.value);
      for (final row in m.values) {
        final cand = asMap(asMap(row)['cand']);
        if (cand.isEmpty) continue;
        try {
          await pc.addCandidate(RTCIceCandidate(
            s(cand['candidate']),
            s(cand['sdpMid']),
            i(cand['sdpMLineIndex']),
          ));
        } catch (_) {}
      }
    }, onError: (_) {});

    if (offerer) {
      try {
        final o = await pc.createOffer();
        await pc.setLocalDescription(o);
        await db.ref('signal/${widget.roomId}/$pair/offer').set({
          'from': widget.me,
          'sdp': {'type': 'offer', 'sdp': o.sdp},
          'ts': nowMs(),
        });
      } catch (_) {}
    }
  }

  Future<void> _close(String other) async {
    await _sig.remove('sig_$other')?.cancel();
    await _sig.remove('ice_$other')?.cancel();
    final pc = _peers.remove(other);
    try {
      await pc?.close();
    } catch (_) {}
    final pair = _pair(other);
    try {
      await db.ref('signal/${widget.roomId}/$pair').remove();
    } catch (_) {}
  }

  Future<void> _join(int seat) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      debugPrint('MIC_GUM_START');
      _local = await navigator.mediaDevices
          .getUserMedia({
            'audio': true,
            'video': false,
          })
          .timeout(const Duration(seconds: 12), onTimeout: () {
        debugPrint('MIC_GUM_TIMEOUT');
        throw 'timeout';
      });
      final ref = db.ref('mics/${widget.roomId}/$seat');
      await ref.set(<String, dynamic>{
        'uid': widget.me,
        'name': widget.myName.isEmpty ? 'عضو' : widget.myName,
        'ts': nowMs(),
      });
      try {
        await ref.onDisconnect().remove();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _mySeat = seat;
        _muted = false;
      });
      debugPrint('MIC_JOIN seat=$seat uid=${widget.me}');
      // قراءة مباشرة لكراسي المايك بعد القعدة، عشان الاتصال بالناس
      // مايعتمدش على المستمع لوحده
      try {
        // ignore: avoid_print
        print('MIC_MICS_GET_START ${widget.roomId}');
        final snap = await db
            .ref('mics/${widget.roomId}')
            .get()
            .timeout(const Duration(seconds: 8));
        final v = micSeatsMap(snap.value);
        // ignore: avoid_print
        print('MIC_MICS_GET n=${v.length} keys=${v.keys.join(",")}');
        if (mounted) setState(() => _mics = v);
      } catch (err) {
        // ignore: avoid_print
        print('MIC_MICS_GET_ERR $err');
      }
      _syncPeers();
    } catch (e) {
      debugPrint('MIC_ERR ${e.toString().substring(0, e.toString().length > 140 ? 140 : e.toString().length)}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('مش عارف أفتح المايك — اتأكد من إذن المايك'),
          backgroundColor: kCard2,
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    final seat = _mySeat;
    for (final u in _peers.keys.toList()) {
      await _close(u);
    }
    _local?.getTracks().forEach((t) => t.stop());
    await _local?.dispose();
    _local = null;
    if (seat != null) {
      final ref = db.ref('mics/${widget.roomId}/$seat');
      try {
        await ref.onDisconnect().cancel();
      } catch (_) {}
      try {
        await ref.remove();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _mySeat = null;
        _muted = false;
      });
      debugPrint('MIC_LEAVE seat=$seat uid=${widget.me}');
    }
  }

  void _toggleMute() {
    final l = _local;
    if (l == null) return;
    final on = !_muted;
    for (final t in l.getAudioTracks()) {
      t.enabled = !on;
    }
    setState(() => _muted = on);
    debugPrint('MIC_MUTE on=${on ? 1 : 0} seat=${_mySeat ?? 0}');
  }

  Widget _ctl({Key? key, required IconData icon, required Color color, VoidCallback? onTap, String? tip}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: kCard2,
        shape: const CircleBorder(),
        child: InkWell(
          key: key,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Tooltip(
            message: tip ?? '',
            child: SizedBox(
              width: 30,
              height: 30,
              child: Icon(icon, size: 16, color: color),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seats = List.generate(_seats, (k) => k + 1);
    // نفس ترتيب وشكل بار المايك في الموقع: كراسي في صف أفقي، كل كرسي دايرة
    // 54 والصورة الرمزية جواها والاسم تحتها ورقم الكرسي تحته، وتحتها شريط أزرار صغير.
    return Container(
      color: kCard,
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 84,
            child: seats.length <= 4
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final n in seats)
                        _seatChip(
                            n,
                            s(asMap(_mics['$n'])['uid']).isNotEmpty
                                ? s(asMap(_mics['$n'])['uid'])
                                : (n == _mySeat ? widget.me : '')),
                    ],
                  )
                : ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    children: [
                      for (final n in seats)
                        _seatChip(
                            n,
                            s(asMap(_mics['$n'])['uid']).isNotEmpty
                                ? s(asMap(_mics['$n'])['uid'])
                                : (n == _mySeat ? widget.me : '')),
                    ],
                  ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_mySeat != null)
                _ctl(
                  key: _micBtnKey,
                  icon: _muted ? Icons.mic_off : Icons.mic,
                  color: _muted ? const Color(0xFFFF6B6B) : kAccent,
                  onTap: _toggleMute,
                  tip: _muted ? 'شغّل المايك' : 'اكتم',
                ),
              if (_staffMuted)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('مكتّم من الإدارة',
                      style: TextStyle(color: Color(0xFFF87171), fontSize: 10.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _seatChip(int seat, String uid) {
    final mine = uid == widget.me;
    final empty = uid.isEmpty;
    final label = empty ? '' : (mine ? 'إنت' : '');
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: InkWell(
        key: _seatKeys.putIfAbsent(seat, () => GlobalKey()),
        borderRadius: BorderRadius.circular(10),
        onTap: _busy
            ? null
            : () {
                debugPrint('MIC_TAP seat=$seat empty=$empty mine=$mine mySeat=${_mySeat ?? 0}');
                if (mine) {
                  _leave();
                } else if (empty && _mySeat == null) {
                  _join(seat);
                } else if (!empty) {
                  _seatMenu(seat, uid);
                }
              },
        onLongPress: () => _seatMenu(seat, uid),
        child: SizedBox(
          width: 60,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // نفس نسبة الموقع: الدايرة حوالي ٤٥٪ من ارتفاع الشريط
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: empty ? const Color(0xFFF1ECFF) : null,
                  gradient: empty
                      ? null
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                        ),
                  border: Border.all(
                    color: empty
                        ? const Color(0xFFE3DCF3)
                        : const Color(0xFF7C3AED),
                    width: 1.5,
                  ),
                ),
                child: empty
                    ? const Icon(Icons.mic_none,
                        size: 19, color: Color(0xFF7C3AED))
                    : ClipOval(child: Avatar(uid: uid, name: uid, size: 36)),
              ),
              const SizedBox(height: 2),
              if (!empty)
                SizedBox(
                  height: 12,
                  child: label.isNotEmpty
                      ? Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: kText,
                              fontSize: 10,
                              fontWeight: FontWeight.w700))
                      : DisplayName(
                          uid: uid,
                          fallback: uid,
                          maxLines: 1,
                          style: const TextStyle(
                              color: kText,
                              fontSize: 10,
                              fontWeight: FontWeight.w700),
                        ),
                ),
              Text('$seat',
                  style: const TextStyle(
                      color: kMuted, fontSize: 9, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
