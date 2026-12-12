import 'package:flutter/material.dart';

import '../../audio/recitation.dart';
import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/quran_repository.dart';

/// زر الاستماع في شريط المصحف العلوي.
class ListenButton extends StatelessWidget {
  final int page;
  const ListenButton({super.key, required this.page});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final rec = Recitation.instance;
    return ListenableBuilder(
      listenable: rec,
      builder: (context, _) => Tooltip(
        message: 'استماع',
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => rec.active ? rec.toggle() : showListenSheet(context, page),
          child: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: rec.active ? c.green : c.paper,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: rec.active ? c.green : c.line),
            ),
            child: Icon(
              rec.active && rec.playing ? Icons.pause_rounded : Icons.headphones_rounded,
              size: 20,
              color: rec.active ? Colors.white : c.greenText,
            ),
          ),
        ),
      ),
    );
  }
}

/// نافذة بدء الاستماع: القارئ والتكرار ونقطة البداية.
Future<void> showListenSheet(BuildContext context, int page, {String? fromAyah}) {
  final c = AppColorsScope.of(context);
  final rec = Recitation.instance;
  final repo = QuranRepository.instance;
  final surah = repo.surahForPage(page);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: c.paper,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => ListenableBuilder(
      listenable: rec,
      builder: (ctx, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 12),
              Text('الاستماع', textAlign: TextAlign.center, style: cairo(17, weight: FontWeight.w700, color: c.greenText)),
              const SizedBox(height: 14),
              Text('القارئ', style: cairo(13, weight: FontWeight.w600, color: c.sub)),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final r in Recitation.reciters) ...[
                    Expanded(
                      child: _Choice(
                        label: r.name,
                        selected: rec.reciter.id == r.id,
                        onTap: () => rec.setReciter(r),
                      ),
                    ),
                    if (r != Recitation.reciters.last) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Text('تكرار كل آية', style: cairo(13, weight: FontWeight.w600, color: c.sub)),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final n in const [1, 2, 3, 5, 10]) ...[
                    Expanded(
                      child: _Choice(
                        label: n == 1 ? 'مرة' : '${ar(n)} مرات',
                        selected: rec.repeat == n,
                        onTap: () => rec.setRepeat(n),
                      ),
                    ),
                    if (n != 10) const SizedBox(width: 6),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              if (fromAyah != null)
                _StartButton(
                  label: 'من ${repo.memberLabel([fromAyah])}',
                  onTap: () {
                    final p = fromAyah.split(':');
                    Navigator.of(ctx).pop();
                    rec.playFrom(int.parse(p[0]), int.parse(p[1]));
                  },
                ),
              _StartButton(
                label: 'من أول الصفحة ${ar(page)}',
                onTap: () {
                  Navigator.of(ctx).pop();
                  rec.playPage(page);
                },
              ),
              _StartButton(
                label: 'من أول سورة ${surah.name}',
                outlined: true,
                onTap: () {
                  Navigator.of(ctx).pop();
                  rec.playFrom(surah.number, 1);
                },
              ),
              const SizedBox(height: 4),
              Text('التلاوة تعمل عبر الإنترنت (مكتبة EveryAyah)',
                  textAlign: TextAlign.center, style: cairo(11, color: c.sub)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.green : c.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? c.green : c.line),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              style: cairo(13, weight: FontWeight.w600, color: selected ? Colors.white : c.ink)),
        ),
      ),
    );
  }
}

class _StartButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool outlined;
  const _StartButton({required this.label, required this.onTap, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: outlined ? c.bg : c.green,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.play_arrow_rounded, color: outlined ? c.greenText : Colors.white),
                const SizedBox(width: 6),
                Text(label, style: cairo(14, weight: FontWeight.w700, color: outlined ? c.greenText : Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شريط التشغيل أسفل المصحف أثناء التلاوة.
class AudioBar extends StatelessWidget {
  const AudioBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final rec = Recitation.instance;
    final repo = QuranRepository.instance;
    return ListenableBuilder(
      listenable: rec,
      builder: (context, _) {
        if (!rec.active) return const SizedBox.shrink();
        final label = rec.error ??
            (rec.ayahKey == null
                ? 'البسملة — سورة ${repo.surah(rec.surah!).name}'
                : repo.memberLabel([rec.ayahKey!]));
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: c.green,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: rec.stop,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                tooltip: 'إيقاف',
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(rec.reciter.name,
                        style: cairo(11.5, color: Colors.white.withValues(alpha: 0.8))),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: cairo(13.5, weight: FontWeight.w700, color: Colors.white)),
                  ],
                ),
              ),
              IconButton(
                onPressed: rec.previous,
                icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
                tooltip: 'الآية السابقة',
              ),
              rec.loading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
                    )
                  : IconButton(
                      onPressed: rec.toggle,
                      icon: Icon(rec.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white, size: 30),
                    ),
              IconButton(
                onPressed: rec.next,
                icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
                tooltip: 'الآية التالية',
              ),
            ],
          ),
        );
      },
    );
  }
}
