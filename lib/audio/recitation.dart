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
  AppState? _app;

  Reciter reciter = reciters.first;

  /// عدد مرات تكرار كل آية (للحفظ).
  int repeat = 1;

  int? surah;
  int? ayah;
  bool _basmala = false; // نقرأ البسملة قبل أول آية من السورة
  int _done = 0; // مرات قراءة الآية الحالية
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
    if (active) await _load();
  }

  Future<void> setRepeat(int n) async {
    repeat = n.clamp(1, 10);
    (await SharedPreferences.getInstance()).setInt(_kRepeat, repeat);
    notifyListeners();
  }

  /// يبدأ من آية معيّنة.
  Future<void> playFrom(int s, int a) async {
    surah = s;
    ayah = a;
    _done = 0;
    _basmala = a == 1 && s != 1 && s != 9;
    await _load();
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
    playing = false;
    loading = false;
    _app?.setAudioAyah(null);
    notifyListeners();
  }

  Future<void> next() async {
    if (!active) return;
    _done = 0;
    _advance();
    await _load();
  }

  Future<void> previous() async {
    if (!active) return;
    _done = 0;
    final s = surah!, a = ayah!;
    if (a > 1) {
      ayah = a - 1;
    } else if (s > 1) {
      surah = s - 1;
      ayah = QuranRepository.instance.surah(s - 1).ayahs;
    }
    _basmala = false;
    await _load();
  }

  /// ينتقل للآية التالية. يرجع false عند نهاية المصحف.
  bool _advance() {
    if (_basmala) {
      _basmala = false;
      return true;
    }
    final repo = QuranRepository.instance;
    final s = surah!, a = ayah!;
    if (a < repo.surah(s).ayahs) {
      ayah = a + 1;
      return true;
    }
    if (s < 114) {
      surah = s + 1;
      ayah = 1;
      _basmala = surah != 9;
      return true;
    }
    return false;
  }

  Future<void> _load() async {
    final s = surah, a = ayah;
    if (s == null || a == null) return;
    loading = true;
    error = null;
    notifyListeners();
    _followPage();
    try {
      // البسملة قبل السور: تلاوة الآية الأولى من الفاتحة
      final url = _basmala ? reciter.url(1, 1) : reciter.url(s, a);
      await _player.setUrl(url);
      unawaited(_player.play());
    } catch (e) {
      error = 'تعذّر تشغيل التلاوة — تأكد من الاتصال بالإنترنت';
      playing = false;
      loading = false;
      notifyListeners();
    }
  }

  void _followPage() {
    final app = _app;
    final key = _basmala ? '$surah:1' : '$surah:$ayah';
    if (app == null) return;
    app.setAudioAyah(_basmala ? null : key);
    final page = QuranRepository.instance.pageOfAyah(key);
    if (page != app.currentPage) app.openPage(page, focus: app.focusAyah);
  }

  void _onState(PlayerState st) {
    playing = st.playing;
    loading = st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering;
    if (st.processingState == ProcessingState.completed && active) {
      if (!_basmala) _done++;
      if (!_basmala && _done < repeat) {
        _player.seek(Duration.zero);
        _player.play();
      } else {
        _done = 0;
        if (_advance()) {
          _load();
        } else {
          stop();
        }
      }
    }
    notifyListeners();
  }
}
