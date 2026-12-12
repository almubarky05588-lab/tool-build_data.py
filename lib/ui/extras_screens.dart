import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/quran_repository.dart';

/// ملحقات العميل:
///  - «البطاقات»: ١١٤ بطاقة تعريف بسور القرآن (د. ياسر بن إسماعيل راضي) — assets/cards/NNN.webp
///  - «متشابهات السورة مع نفسها» (تجميع أسرة «تأملات في المتشابهات») — assets/same_surah/NNN.webp
class Extras {
  Extras._();

  static String card(int surah) => 'assets/cards/${surah.toString().padLeft(3, '0')}.webp';

  static List<SameSurahSection>? _sections;

  static Future<List<SameSurahSection>> sections() async {
    if (_sections != null) return _sections!;
    final raw = jsonDecode(await rootBundle.loadString('assets/same_surah/index.json')) as Map<String, dynamic>;
    _sections = [
      for (final s in raw['sections'] as List)
        SameSurahSection(
          surah: s['s'] as int,
          toSurah: (s['to_s'] as int?) ?? s['s'] as int,
          title: s['title'] as String?,
          from: s['from'] as int,
          to: s['to'] as int,
        ),
    ];
    return _sections!;
  }

  static Future<SameSurahSection?> sectionFor(int surah) async {
    for (final s in await sections()) {
      if (surah >= s.surah && surah <= s.toSurah) return s;
    }
    return null;
  }

  /// نافذة تظهر بالضغط على ترويسة السورة في المصحف.
  static Future<void> showSurahExtras(BuildContext context, int surah) async {
    final c = AppColorsScope.of(context);
    final section = await sectionFor(surah);
    if (!context.mounted) return;
    final name = QuranRepository.instance.surah(surah).name;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              Text('سورة $name', style: cairo(17, weight: FontWeight.w700, color: c.greenText)),
              const SizedBox(height: 12),
              _SheetTile(
                icon: Icons.style_rounded,
                title: 'بطاقة السورة',
                subtitle: 'آياتها، معنى اسمها، مقصدها، فضلها، ومناسباتها',
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => SurahCardScreen(surah: surah)));
                },
              ),
              if (section != null) ...[
                const SizedBox(height: 8),
                _SheetTile(
                  icon: Icons.compare_arrows_rounded,
                  title: section.title == null ? 'متشابهات سورة $name مع نفسها' : 'متشابهات ${section.title}',
                  subtitle: 'المواضع المتشابهة داخل السورة نفسها',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SameSurahScreen(section: section)));
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SameSurahSection {
  final int surah;
  final int toSurah;
  final String? title;
  final int from;
  final int to;
  const SameSurahSection({required this.surah, required this.toSurah, this.title, required this.from, required this.to});

  String label(QuranRepository repo) => title ?? 'سورة ${repo.surah(surah).name}';
  int get pages => to - from + 1;
  String page(int pdfPage) => 'assets/same_surah/${pdfPage.toString().padLeft(3, '0')}.webp';
}

class _SheetTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _SheetTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    return Material(
      color: c.bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(color: c.gold.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: c.gold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: cairo(14.5, weight: FontWeight.w700, color: c.ink)),
                    Text(subtitle, style: cairo(12, color: c.sub)),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: c.sub),
            ],
          ),
        ),
      ),
    );
  }
}

/// صورة صفحة قابلة للتكبير.
class _ZoomPage extends StatelessWidget {
  final String asset;
  const _ZoomPage({required this.asset});

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 1,
      maxScale: 4,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 3))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            ),
          ),
        ),
      ),
    );
  }
}

AppBar _bar(BuildContext context, String title) {
  final c = AppColorsScope.of(context);
  return AppBar(
    backgroundColor: c.bg,
    surfaceTintColor: Colors.transparent,
    centerTitle: true,
    title: Text(title, style: cairo(17, weight: FontWeight.w700, color: c.greenText)),
    iconTheme: IconThemeData(color: c.greenText),
  );
}

/// بطاقة سورة واحدة، مع التقليب بين البطاقات.
class SurahCardScreen extends StatefulWidget {
  final int surah;
  const SurahCardScreen({super.key, required this.surah});

  @override
  State<SurahCardScreen> createState() => _SurahCardScreenState();
}

class _SurahCardScreenState extends State<SurahCardScreen> {
  late final PageController _ctrl = PageController(initialPage: widget.surah - 1);
  late int _surah = widget.surah;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final repo = QuranRepository.instance;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: _bar(context, 'بطاقة سورة ${repo.surah(_surah).name}'),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _ctrl,
              reverse: true,
              itemCount: 114,
              onPageChanged: (i) => setState(() => _surah = i + 1),
              itemBuilder: (_, i) => _ZoomPage(asset: Extras.card(i + 1)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14, top: 4),
            child: Text('البطاقة ${ar(_surah)} من ١١٤ — اسحب للبطاقة التالية',
                style: cairo(12, color: c.sub)),
          ),
        ],
      ),
    );
  }
}

/// صفحات متشابهات سورة واحدة مع نفسها.
class SameSurahScreen extends StatelessWidget {
  final SameSurahSection section;
  const SameSurahScreen({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final repo = QuranRepository.instance;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: _bar(context, 'متشابهات ${section.label(repo)}'),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              reverse: true,
              itemCount: section.pages,
              itemBuilder: (_, i) => _ZoomPage(asset: section.page(section.from + i)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14, top: 4),
            child: Text(
              section.pages > 1 ? '${ar(section.pages)} صفحات — اسحب للتالية، وكبّر بإصبعين' : 'كبّر بإصبعين',
              style: cairo(12, color: c.sub),
            ),
          ),
        ],
      ),
    );
  }
}

/// فهرس الملحقات: البطاقات ومتشابهات السورة مع نفسها.
class ExtrasIndexScreen extends StatelessWidget {
  final int initialTab;
  const ExtrasIndexScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final repo = QuranRepository.instance;
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.bg,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          iconTheme: IconThemeData(color: c.greenText),
          title: Text('الملحقات', style: cairo(17, weight: FontWeight.w700, color: c.greenText)),
          bottom: TabBar(
            labelStyle: cairo(14, weight: FontWeight.w700),
            unselectedLabelStyle: cairo(14),
            labelColor: c.greenText,
            unselectedLabelColor: c.sub,
            indicatorColor: c.gold,
            tabs: const [Tab(text: 'بطاقات السور'), Tab(text: 'متشابهات السورة')],
          ),
        ),
        body: TabBarView(
          children: [
            ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: 114,
              itemBuilder: (ctx, i) => _Row(
                number: i + 1,
                title: 'سورة ${repo.surah(i + 1).name}',
                onTap: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => SurahCardScreen(surah: i + 1))),
              ),
            ),
            FutureBuilder<List<SameSurahSection>>(
              future: Extras.sections(),
              builder: (ctx, snap) {
                final list = snap.data;
                if (list == null) return const Center(child: CircularProgressIndicator());
                return ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (final s in list)
                      _Row(
                        number: s.surah,
                        title: s.label(repo),
                        trailing: '${ar(s.pages)} ص',
                        onTap: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => SameSurahScreen(section: s))),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: Text(
                        'المصدر: «متشابهات القرآن الكريم كاملًا» — تجميع أسرة «تأملات في المتشابهات».',
                        textAlign: TextAlign.center,
                        style: cairo(11.5, color: c.sub),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final int number;
  final String title;
  final String? trailing;
  final VoidCallback onTap;
  const _Row({required this.number, required this.title, this.trailing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.gold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: Text(ar(number), style: cairo(13, weight: FontWeight.w700, color: c.gold)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: cairo(15, weight: FontWeight.w600, color: c.ink))),
            if (trailing != null) Text(trailing!, style: cairo(12, color: c.sub)),
            Icon(Icons.chevron_left_rounded, color: c.sub),
          ],
        ),
      ),
    );
  }
}
