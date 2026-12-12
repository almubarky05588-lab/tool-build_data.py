import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran_repository.dart';
import '../state/app_state.dart';

/// قارئ: ملفات آية آية من مكتبة EveryAyah.
class Reciter {
  final String id;
  final String name;
  final String folder;
  const Reciter(this.id, this.name, this.folder);

  String url(int surah, int ayah) =>
      'https://everyayah.com/data/$folder/${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';
}

/// تشغيل التلاوة آية آية مع إبراز الآية المقروءة وتقليب الصفحات معها.
class Recitation extends ChangeNotifier {
  Recitation._();
  static final Recitation instance = Recitation._();

  static const reciters = [
    Reciter('akhdar', 'إبراهيم الأخضر', 'Ibrahim_Akhdar_32kbps'),
    Reciter('ghamdi', 'سعد الغامدي', 'Ghamadi_40kbps'),
  ];

  static const _kReciter = 'reciter';
  static const _kRepeat = 'repeat';

  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _sub;
  StreamSubscription<int?>? _idxSub;
  AppState? _app;

  Reciter reciter = reciters.first;

  /// عدد مرات تكرار كل آية (للحفظ).
  int repeat = 1;

  /// قائمة التشغيل الحالية: آيات سورة واحدة متتالية (مع البسملة والتكرار)،
  /// تُحمَّل مسبقًا فتنتقل الآيات بلا توقف ولا علامة تحميل.
  List<({int s, int a, bool basmala})> _items = const [];

  int? surah;
  int? ayah;
  bool _basmala = false;
  bool playing = false;
  bool loading = false;
  String? error;

  bool get active => surah != null;
  String? get ayahKey => (surah == null || ayah == null || _basmala) ? null : '$surah:$ayah';

  Future<void> init(AppState app) async {
    _app = app;
    final p = await SharedPreferences.getInstance();
    final id = p.getString(_kReciter);
    reciter = reciters.firstWhere((r) => r.id == id, orElse: () => reciters.first);
    repeat = (p.getInt(_kRepeat) ?? 1).clamp(1, 10);
    _sub ??= _player.playerStateStream.listen(_onState);
    _idxSub ??= _player.currentIndexStream.listen(_onIndex);
    // التلاوة تستمر عند الخروج من التطبيق أو قفل الشاشة
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
    } catch (_) {}
  }

  Future<void> setReciter(Reciter r) async {
    reciter = r;
    (await SharedPreferences.getInstance()).setString(_kReciter, r.id);
    notifyListeners();
    if (active && ayah != null) await playFrom(surah!, ayah!);
  }

  Future<void> setRepeat(int n) async {
    repeat = n.clamp(1, 10);
    (await SharedPreferences.getInstance()).setInt(_kRepeat, repeat);
    notifyListeners();
    if (active && ayah != null) await playFrom(surah!, ayah!);
  }

  /// يبدأ من آية معيّنة ويكمل حتى آخر المصحف.
  Future<void> playFrom(int s, int a) async {
    final n = QuranRepository.instance.surah(s).ayahs;
    final items = <({int s, int a, bool basmala})>[
      if (a == 1 && s != 1 && s != 9) (s: s, a: 1, basmala: true),
      for (var i = a; i <= n; i++)
        for (var k = 0; k < repeat; k++) (s: s, a: i, basmala: false),
    ];
    _items = items;
    surah = s;
    ayah = a;
    _basmala = items.first.basmala;
    error = null;
    loading = true;
    notifyListeners();
    _followPage();
    try {
      await _player.setAudioSources(
        [
          for (final it in items)
            AudioSource.uri(Uri.parse(it.basmala ? reciter.url(1, 1) : reciter.url(it.s, it.a))),
        ],
        initialIndex: 0,
        preload: true,
      );
      unawaited(_player.play());
    } catch (e) {
      error = 'تعذّر تشغيل التلاوة — تأكد من الاتصال بالإنترنت';
      playing = false;
      loading = false;
      notifyListeners();
    }
  }

  /// يبدأ من أول آية في الصفحة.
  Future<void> playPage(int pageNo) async {
    final page = QuranRepository.instance.page(pageNo);
    for (final l in page.lines) {
      if (l.words.isNotEmpty) {
        final w = l.words.first;
        return playFrom(w.surah, w.ayah);
      }
    }
  }

  Future<void> toggle() async {
    if (!active) return;
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> stop() async {
    await _player.stop();
    surah = null;
    ayah = null;
    _items = const [];
    playing = false;
    loading = false;
    _app?.setAudioAyah(null);
    notifyListeners();
  }

  Future<void> next() async {
    if (!active) return;
    final i = _player.currentIndex ?? 0;
    for (var j = i + 1; j < _items.length; j++) {
      if (_items[j].a != _items[i].a || _items[j].basmala != _items[i].basmala) {
        await _player.seek(Duration.zero, index: j);
        return;
      }
    }
    if (surah! < 114) await playFrom(surah! + 1, 1);
  }

  Future<void> previous() async {
    if (!active) return;
    final i = _player.currentIndex ?? 0;
    // أول تكرار للآية السابقة
    final cur = _items[i];
    var j = i;
    while (j > 0 && _items[j - 1].a == cur.a && !_items[j - 1].basmala) {
      j--;
    }
    if (j > 0) {
      final prevA = _items[j - 1];
      var k = j - 1;
      while (k > 0 && _items[k - 1].a == prevA.a && _items[k - 1].basmala == prevA.basmala) {
        k--;
      }
      await _player.seek(Duration.zero, index: k);
    } else if (surah! > 1) {
      await playFrom(surah! - 1, QuranRepository.instance.surah(surah! - 1).ayahs);
    }
  }

  void _onIndex(int? i) {
    if (i == null || i >= _items.length || !active) return;
    final it = _items[i];
    surah = it.s;
    ayah = it.a;
    _basmala = it.basmala;
    _followPage();
    notifyListeners();
  }

  void _followPage() {
    final app = _app;
    if (app == null || surah == null) return;
    final key = '$surah:$ayah';
    app.setAudioAyah(_basmala ? null : key);
    final page = QuranRepository.instance.pageOfAyah(key);
    if (page != app.currentPage) app.openPage(page, focus: app.focusAyah);
  }

  void _onState(PlayerState st) {
    playing = st.playing;
    loading = st.processingState == ProcessingState.loading;
    if (st.processingState == ProcessingState.completed && active) {
      // نهاية السورة: ننتقل للسورة التالية
      final s = surah!;
      if (s < 114) {
        playFrom(s + 1, 1);
      } else {
        stop();
      }
    }
    notifyListeners();
  }
}
