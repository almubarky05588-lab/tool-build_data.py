import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import '../state/app_state.dart';
import 'mushaf/qcf_words.dart';
import 'widgets/ornament.dart';

/// ملحقات العميل:
///  - «البطاقات»: ١١٤ بطاقة تعريف بسور القرآن — كل قسم من البطاقة صورة مقصوصة من الملف الأصلي
///    (assets/cards/NNN_k.webp) حتى يبقى النص مطابقًا للأصل حرفًا بحرف.
///  - «متشابهات السورة مع نفسها»: مجموعات المواضع (assets/same_surah/groups.json) تُعرض الآيات فيها
///    بخط المصحف من بيانات التطبيق الموثّقة، مع صفحات الملف الأصلي للرجوع إليها.
class Extras {
  Extras._();

  static const _paper = Color(0xFFFFFCF5);
  static const _line = Color(0xFFE6DCC6);

  static String cardPart(int surah, int k) => 'assets/cards/${surah.toString().padLeft(3, '0')}_$k.webp';

  static Map<int, List<Size>>? _cards;
  static Future<Map<int, List<Size>>> cardSizes() async {
    if (_cards != null) return _cards!;
    final raw = jsonDecode(await rootBundle.loadString('assets/cards/cards.json')) as Map<String, dynamic>;
    _cards = {
      for (final e in raw.entries)
        int.parse(e.key): [for (final s in e.value as List) Size((s[0] as num).toDouble(), (s[1] as num).toDouble())],
    };
    return _cards!;
  }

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

  static Map<int, List<SameGroup>>? _groups;
  static Future<Map<int, List<SameGroup>>> groups() async {
    if (_groups != null) return _groups!;
    final raw = jsonDecode(await rootBundle.loadString('assets/same_surah/groups.json')) as List;
    _groups = {
      for (final s in raw)
        s['s'] as int: [
          for (final g in s['g'] as List)
            SameGroup(
              g['t'] as String,
              [
                for (final m in g['m'] as List)
                  SameMember(
                    [for (final k in m[0] as List) k as String],
                    {
                      for (final e in (m[1] as Map<String, dynamic>).entries)
                        for (final i in e.value as List) '${e.key}:$i',
                    },
                  ),
              ],
            ),
        ],
    };
    return _groups!;
  }

  static Future<SameSurahSection?> sectionFor(int surah) async {
    for (final s in await sections()) {
      if (surah >= s.surah && surah <= s.toSurah) return s;
    }
    return null;
  }

  static void openSection(BuildContext context, SameSurahSection s) {
    final native = s.surah == s.toSurah;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => native ? SameSurahScreen(section: s) : SourcePagesScreen(section: s),
    ));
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
                    openSection(context, section);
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

class SameGroup {
  final String title;
  final List<SameMember> members;
  const SameGroup(this.title, this.members);
}

class SameMember {
  final List<String> ayat; // ["2:47"] أو آيات متتالية
  final Set<String> highlight; // "s:a:i"
  const SameMember(this.ayat, this.highlight);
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
              Icon(Icons.chevron_right_rounded, color: c.sub),
            ],
          ),
        ),
      ),
    );
  }
}

AppBar _bar(BuildContext context, String title, {List<Widget>? actions}) {
  final c = AppColorsScope.of(context);
  return AppBar(
    backgroundColor: c.bg,
    surfaceTintColor: Colors.transparent,
    centerTitle: true,
    title: Text(title, style: cairo(17, weight: FontWeight.w700, color: c.greenText)),
    iconTheme: IconThemeData(color: c.greenText),
    actions: actions,
  );
}

/// ترويسة خضراء بنقش خفيف (مشتركة بين البطاقة والمتشابهات).
class _Hero extends StatelessWidget {
  final String kicker;
  final String title;
  final List<String> chips;
  const _Hero({required this.kicker, required this.title, required this.chips});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0E4A3C), Color(0xFF163D33)],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: OrnamentFill(color: const Color(0xFFD6B26B).withValues(alpha: 0.16), fade: 0)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x33D6B26B),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0x66D6B26B)),
                    ),
                    child: Text(kicker, style: cairo(12, weight: FontWeight.w600, color: const Color(0xFFF3E3B5))),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'ArefRuqaa', fontSize: 34, color: Color(0xFFF3E3B5), height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final t in chips)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(t, style: cairo(12, color: Colors.white.withValues(alpha: 0.92))),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _numberBadge(int n, {Color color = const Color(0xFFB8913F), double size = 28}) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.32)),
      child: Text(ar(n), style: cairo(size * 0.47, weight: FontWeight.w700, color: Colors.white)),
    );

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
  late final Future<Map<int, List<Size>>> _sizes = Extras.cardSizes();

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
      body: FutureBuilder<Map<int, List<Size>>>(
        future: _sizes,
        builder: (context, snap) {
          final sizes = snap.data;
          if (sizes == null) return const SizedBox();
          return PageView.builder(
            controller: _ctrl,
            itemCount: 114,
            onPageChanged: (i) => setState(() => _surah = i + 1),
            itemBuilder: (_, i) => _CardView(surah: i + 1, sizes: sizes[i + 1] ?? const []),
          );
        },
      ),
    );
  }
}

class _CardView extends StatelessWidget {
  final int surah;
  final List<Size> sizes;
  const _CardView({required this.surah, required this.sizes});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final info = QuranRepository.instance.surah(surah);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        _Hero(
          kicker: 'البطاقة ${ar(surah)}',
          title: 'سورة ${info.name}',
          chips: ['${ar(info.ayahs)} ${info.ayahs <= 10 && info.ayahs >= 3 ? 'آيات' : 'آية'}', info.place, 'الصفحة ${ar(info.page)}'],
        ),
        const SizedBox(height: 12),
        for (var k = 0; k < sizes.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CardSection(asset: Extras.cardPart(surah, k + 1), size: sizes[k], number: k + 1),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('البطاقة ${ar(surah)} من ١١٤ — اسحب للبطاقة التالية، واضغط أي قسم لتكبيره',
              textAlign: TextAlign.center, style: cairo(11.5, color: c.sub)),
        ),
      ],
    );
  }
}

class _CardSection extends StatelessWidget {
  final String asset;
  final Size size;
  final int number;
  const _CardSection({required this.asset, required this.size, required this.number});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _ZoomImage(asset: asset))),
      child: Container(
        decoration: BoxDecoration(
          color: Extras._paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Extras._line),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
        ),
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _numberBadge(number),
            const SizedBox(width: 8),
            Expanded(
              child: AspectRatio(
                aspectRatio: size.width / size.height,
                child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomImage extends StatelessWidget {
  final String asset;
  const _ZoomImage({required this.asset});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: _bar(context, ''),
      body: InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Extras._paper, borderRadius: BorderRadius.circular(14)),
            child: Image.asset(asset, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

/// متشابهات سورة مع نفسها: مجموعات، وفي كل مجموعة الآيات كاملة بخط المصحف
/// مع تلوين الموضع المتشابه، والضغط على أي آية ينقل إليها في المصحف.
class SameSurahScreen extends StatelessWidget {
  final SameSurahSection section;
  const SameSurahScreen({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final repo = QuranRepository.instance;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: _bar(context, 'متشابهات ${section.label(repo)}', actions: [
        IconButton(
          tooltip: 'الصفحات الأصلية',
          icon: const Icon(Icons.menu_book_rounded),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SourcePagesScreen(section: section))),
        ),
      ]),
      body: FutureBuilder<Map<int, List<SameGroup>>>(
        future: Extras.groups(),
        builder: (context, snap) {
          final all = snap.data;
          if (all == null) return const SizedBox();
          final groups = all[section.surah] ?? const <SameGroup>[];
          final places = groups.fold<int>(0, (n, g) => n + g.members.length);
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
            itemCount: groups.length + 2,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _Hero(
                    kicker: 'متشابهات السورة مع نفسها',
                    title: section.label(repo),
                    chips: ['${ar(groups.length)} مجموعة', '${ar(places)} موضعًا', 'اضغط الآية للانتقال إليها'],
                  ),
                );
              }
              if (i == groups.length + 1) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    'المصدر: «متشابهات القرآن الكريم كاملًا» — تجميع أسرة «تأملات في المتشابهات». '
                    'للاطلاع على الصفحات الأصلية اضغط أيقونة الكتاب في الأعلى.',
                    textAlign: TextAlign.center,
                    style: cairo(11.5, color: c.sub),
                  ),
                );
              }
              return _GroupCard(group: groups[i - 1], index: i - 1);
            },
          );
        },
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final SameGroup group;
  final int index;
  const _GroupCard({required this.group, required this.index});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final repo = QuranRepository.instance;
    final color = c.group(index);
    final first = group.members.first;
    final titleWords = [
      for (final k in first.ayat)
        for (final w in repo.ayahWords[k] ?? const <QWord>[])
          if (w.glyph.isNotEmpty && first.highlight.contains(w.key)) QWord(w.surah, w.ayah, w.index, w.glyph, '', w.page),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(
                  child: titleWords.isEmpty
                      ? Text('مواضع متشابهة', style: cairo(14, weight: FontWeight.w700, color: c.ink))
                      : QcfWords(words: titleWords, highlight: const {}, highlightColor: color, fontSize: 19),
                ),
                const SizedBox(width: 8),
                Text(countPlaces(group.members.length), style: cairo(11.5, weight: FontWeight.w600, color: color)),
              ],
            ),
          ),
          for (var i = 0; i < group.members.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.line, indent: 14, endIndent: 14),
            _MemberRow(member: group.members[i], number: i + 1, color: color),
          ],
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final SameMember member;
  final int number;
  final Color color;
  const _MemberRow({required this.member, required this.number, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = AppColorsScope.of(context);
    final repo = QuranRepository.instance;
    final words = [for (final k in member.ayat) ...?repo.ayahWords[k]];
    if (words.isEmpty) return const SizedBox();
    final first = words.first;
    final last = words.last;
    final page = first.page;
    final ayahLabel = first.ayah == last.ayah ? 'الآية ${ar(first.ayah)}' : 'الآيات ${ar(first.ayah)}–${ar(last.ayah)}';
    return InkWell(
      onTap: () {
        final state = AppScope.of(context);
        Navigator.of(context).popUntil((r) => r.isFirst);
        state.openPage(page, focus: member.ayat.first);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _numberBadge(number, color: const Color(0xFF0E4A3C), size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  QcfWords(words: words, highlight: member.highlight, highlightColor: color, fontSize: 20),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text('$ayahLabel • صفحة ${ar(page)}', style: cairo(11.5, weight: FontWeight.w600, color: c.gold)),
                      const Spacer(),
                      Text('انتقل', style: cairo(11.5, color: c.sub)),
                      Icon(Icons.chevron_right_rounded, size: 18, color: c.sub),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صفحات الملف الأصلي (للرجوع إليها، ولقسم جزء عمّ).
class SourcePagesScreen extends StatelessWidget {
  final SameSurahSection section;
  const SourcePagesScreen({super.key, required this.section});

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
              itemCount: section.pages,
              itemBuilder: (_, i) => InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(section.page(section.from + i), fit: BoxFit.contain),
                  ),
                ),
              ),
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
            FutureBuilder<List<Object>>(
              future: Future.wait([Extras.sections(), Extras.groups()]),
              builder: (ctx, snap) {
                final data = snap.data;
                if (data == null) return const Center(child: CircularProgressIndicator());
                final list = data[0] as List<SameSurahSection>;
                final groups = data[1] as Map<int, List<SameGroup>>;
                return ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (final s in list)
                      _Row(
                        number: s.surah,
                        title: s.label(repo),
                        trailing: s.surah == s.toSurah ? '${ar(groups[s.surah]?.length ?? 0)} مجموعة' : '${ar(s.pages)} ص',
                        onTap: () => Extras.openSection(ctx, s),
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
            Icon(Icons.chevron_right_rounded, color: c.sub),
          ],
        ),
      ),
    );
  }
}
