import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../university.dart';
import '../university_cubit.dart';

/// İl ve üniversite seçimi. İlk açılışta tam ekran gösterilir; sonradan
/// ana sayfadaki "üniversiteyi değiştir" düğmesiyle tekrar açılır.
///
/// Akış: il seç → İstanbul ise üniversite listesi, değilse "yakında" mesajı.
class UniversityPickerPage extends StatefulWidget {
  /// Ana sayfadan açıldıysa true: kapat düğmesi görünür, seçimden sonra geri döner.
  final bool isChange;

  const UniversityPickerPage({super.key, this.isChange = false});

  @override
  State<UniversityPickerPage> createState() => _UniversityPickerPageState();
}

class _UniversityPickerPageState extends State<UniversityPickerPage> {
  String? _city;
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Değiştirirken mevcut üniversitenin ilinden başla.
    _city = context.read<UniversityCubit>().state.university?.city;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<InstitutionColors>()!;
    final city = _city;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: city != null
            ? IconButton(
                tooltip: 'İl seçimine dön',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => setState(() {
                  _city = null;
                  _query = '';
                }),
              )
            : widget.isChange
            ? IconButton(
                tooltip: 'Kapat',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: city == null
                ? _buildCityStep(colors)
                : Universities.supportedCities.contains(city)
                ? _buildUniversityStep(city, colors)
                : _buildComingSoon(city, colors),
          ),
        ),
      ),
    );
  }

  Widget _header(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildCityStep(InstitutionColors colors) {
    final q = _trLower(_query.trim());
    final supported = Universities.supportedCities;
    final matches = turkishCities
        .where((c) => q.isEmpty || _trLower(c).contains(q))
        .toList();
    // Arama yokken menüsü olan iller en üstte ayrı gösterilir.
    final rows = <Widget>[
      if (q.isEmpty) ...[
        _sectionLabel('Menüsü olan iller'),
        for (final c in matches.where(supported.contains))
          _cityTile(c, true, colors),
        _sectionLabel('Diğer iller'),
        for (final c in matches.where((c) => !supported.contains(c)))
          _cityTile(c, false, colors),
      ] else
        for (final c in matches) _cityTile(c, supported.contains(c), colors),
      if (matches.isEmpty)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Bu isimde il yok.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header('Hangi ildesin?', 'Okulunun bulunduğu ili seç.'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'İl ara',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: rows,
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: Colors.grey,
      ),
    ),
  );

  Widget _cityTile(String city, bool isSupported, InstitutionColors colors) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(
        city,
        style: TextStyle(
          fontWeight: isSupported ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      trailing: isSupported
          ? Icon(Icons.chevron_right_rounded, color: colors.campusPrimary)
          : const Text(
              'Yakında',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
      onTap: () => setState(() => _city = city),
    );
  }

  /// Türkçe küçük harf: "İSTANBUL" → "istanbul", "IĞDIR" → "ığdır".
  static String _trLower(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  Widget _buildUniversityStep(String city, InstitutionColors colors) {
    final current = context.read<UniversityCubit>().state.university;
    final universities = Universities.inCity(city);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(
          'Üniversiteni seç',
          '$city • ${universities.length} üniversite. KYK $city menüsü '
              'de yanında gösterilir.',
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            itemCount: universities.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final u = universities[index];
              final isCurrent = u == current;
              return Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: isCurrent
                      ? BorderSide(color: colors.campusPrimary, width: 1.5)
                      : BorderSide.none,
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colors.campusContainer,
                    foregroundColor: colors.campusPrimary,
                    child: Text(
                      u.shortName.characters.first,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Text(
                    u.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    u.isManual
                        ? 'Aylık PDF\'ten elle giriliyor'
                        : 'Otomatik güncelleniyor',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: isCurrent
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: colors.campusPrimary,
                        )
                      : null,
                  onTap: () => _select(u),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildComingSoon(String city, InstitutionColors colors) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            size: 48,
            color: colors.campusPrimary,
          ),
          const SizedBox(height: 16),
          Text(
            '$city ileride eklenecek',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Şimdilik sadece İstanbul\'daki üniversitelerin menüleri var.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => setState(() {
              _city = null;
              _query = '';
            }),
            child: const Text('Başka il seç'),
          ),
        ],
      ),
    );
  }

  Future<void> _select(University university) async {
    await context.read<UniversityCubit>().select(university);
    if (widget.isChange && mounted) Navigator.of(context).pop();
  }
}
