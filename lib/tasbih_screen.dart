import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'l10n.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widgets/app_background.dart';

enum _Mode { guided, single, free }

const _phrases = [
  ('SubhanAllah', 'سُبْحَانَ اللَّهِ', 'Glory be to Allah'),
  ('Alhamdulillah', 'الْحَمْدُ لِلَّهِ', 'Praise be to Allah'),
  ('Allahu Akbar', 'اللَّهُ أَكْبَرُ', 'Allah is the Greatest'),
  ('Astaghfirullah', 'أَسْتَغْفِرُ اللَّهَ', 'I seek Allah’s forgiveness'),
  (
    'La ilaha illa Allah',
    'لَا إِلَٰهَ إِلَّا اللَّهُ',
    'There is no deity worthy of worship except Allah',
  ),
];

typedef _Preset = ({_Mode mode, int phrase, int target});

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  static const _key = 'tasbihSession';
  static const _customKey = 'tasbihCustomDhikr';
  static const _hapticChannel = MethodChannel('salat_time/dhikr_haptics');
  List<String> _customPhrases = [];
  int get _phraseCount => _phrases.length + _customPhrases.length;
  SharedPreferences? _prefs;
  _Preset _preset = (mode: _Mode.guided, phrase: 0, target: 33);
  int _total = 0;
  int _undoFloor = 0;
  bool? _arabic;
  bool _haptics = true;
  Timer? _completionTimer;
  (int, int, int)? _completedStep;

  bool get _rtl =>
      _arabic ??
      View.of(context).platformDispatcher.locale.languageCode == 'ar';
  String t(String en, String ar) => _rtl ? ar : en;
  String n(int number) =>
      _rtl
          ? String.fromCharCodes(
            number.toString().codeUnits.map((digit) => digit + 0x630),
          )
          : number.toString();
  int get _cycle => _preset.mode == _Mode.guided ? 100 : _preset.target;
  int get _rounds => _preset.mode == _Mode.free ? 0 : _total ~/ _cycle;

  (int phrase, int count, int target) _progress(int total) {
    switch (_preset.mode) {
      case _Mode.free:
        return (_preset.phrase, total, 0);
      case _Mode.single:
        return (_preset.phrase, total % _preset.target, _preset.target);
      case _Mode.guided:
        final offset = total % 100;
        if (offset < 33) return (0, offset, 33);
        if (offset < 66) return (1, offset - 33, 33);
        return (2, offset - 66, 34);
    }
  }

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _arabic = savedLanguage(prefs) == 'ar';
      _customPhrases = prefs.getStringList(_customKey) ?? [];
      _haptics = prefs.getBool('tasbihHaptics') ?? true;
      try {
        final data =
            jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
        final mode = _Mode.values.asNameMap()[data['mode']] ?? _Mode.guided;
        final phrase = (data['phrase'] as int? ?? 0).clamp(0, _phraseCount - 1);
        final target = (data['target'] as int? ?? 33).clamp(1, 9999);
        final total = data['total'] as int? ?? 0;
        final floor = data['undoFloor'] as int? ?? 0;
        _preset = (mode: mode, phrase: phrase, target: target);
        _total = math.max(0, total);
        _undoFloor = floor.clamp(0, _total);
      } on FormatException {
        // Start a fresh session if its saved data is unreadable.
      } on TypeError {
        // Start a fresh session if its saved data has an unexpected type.
      }
    });
  }

  void _save() {
    unawaited(
      _prefs!.setString(
        _key,
        jsonEncode({
          'mode': _preset.mode.name,
          'phrase': _preset.phrase,
          'target': _preset.target,
          'total': _total,
          'undoFloor': _undoFloor,
        }),
      ),
    );
  }

  void _clearCompletion() {
    _completionTimer?.cancel();
    _completedStep = null;
  }

  @override
  void dispose() {
    _completionTimer?.cancel();
    super.dispose();
  }

  void _count() {
    final (phrase, count, target) = _progress(_total);
    final completed = target > 0 && count + 1 == target;
    setState(() {
      _clearCompletion();
      _total++;
      if (completed) _completedStep = (phrase, target, target);
    });
    _save();
    if (_haptics) unawaited(_pulse(completed));
    if (completed) {
      _completionTimer = Timer(const Duration(milliseconds: 750), () {
        if (mounted) setState(_clearCompletion);
      });
    }
  }

  Future<void> _pulse(bool completed) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _hapticChannel.invokeMethod<void>('pulse', completed);
        return;
      } on MissingPluginException {
        // Fall back when there is no native Android host.
      } on PlatformException {
        // Fall back if Android rejects the vibration request.
      }
    }
    await (completed
        ? HapticFeedback.heavyImpact()
        : HapticFeedback.selectionClick());
  }

  void _undo() {
    if (_total <= _undoFloor) return;
    setState(() {
      _clearCompletion();
      _total--;
    });
    _save();
  }

  Future<bool> _confirm(String title, String body, String action) async {
    return await showDialog<bool>(
          context: context,
          builder:
              (context) => Directionality(
                textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
                child: AlertDialog(
                  icon: const Icon(Icons.restart_alt),
                  title: Text(title),
                  content: Text(body),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(t('Cancel', 'إلغاء')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(action),
                    ),
                  ],
                ),
              ),
        ) ??
        false;
  }

  Future<void> _reset() async {
    final confirmed = await _confirm(
      t('Reset the counter?', 'إعادة ضبط العداد؟'),
      _preset.mode == _Mode.free
          ? t(
            'Your free count will return to zero.',
            'سيعود العدّ الحر إلى الصفر.',
          )
          : t(
            'Start this round again. Completed rounds are kept.',
            'ابدأ هذه الدورة من جديد. ستبقى الدورات المكتملة محفوظة.',
          ),
      t('Reset', 'إعادة ضبط'),
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _clearCompletion();
      _total = _rounds * _cycle;
      _undoFloor = _total;
    });
    _save();
  }

  Future<int?> _customTarget(int previous) async {
    final form = GlobalKey<FormState>();
    int? number;
    return showDialog<int>(
      context: context,
      builder:
          (context) => Directionality(
            textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
            child: AlertDialog(
              title: Text(t('Custom target', 'هدف مخصص')),
              content: Form(
                key: form,
                child: TextFormField(
                  autofocus: true,
                  initialValue: previous > 0 ? n(previous) : '',
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: t('Repetitions', 'عدد التكرارات'),
                  ),
                  validator: (text) {
                    final normalized = text?.trim().replaceAllMapped(
                      RegExp('[٠-٩۰-۹]'),
                      (match) {
                        final digit = match[0]!.codeUnitAt(0);
                        return (digit - (digit >= 0x6f0 ? 0x6f0 : 0x660))
                            .toString();
                      },
                    );
                    number = int.tryParse(normalized ?? '');
                    return number != null && number! >= 1 && number! <= 9999
                        ? null
                        : t(
                          'Enter a number from 1 to 9999.',
                          'أدخل رقماً من ١ إلى ٩٩٩٩.',
                        );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('Cancel', 'إلغاء')),
                ),
                FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(context, number);
                    }
                  },
                  child: Text(t('Apply', 'تطبيق')),
                ),
              ],
            ),
          ),
    );
  }

  Future<int?> _addCustomDhikr() async {
    final form = GlobalKey<FormState>();
    String? entered;
    final value = await showDialog<String>(
      context: context,
      builder:
          (context) => Directionality(
            textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
            child: AlertDialog(
              title: Text(t('Add custom dhikr', 'إضافة ذكر مخصص')),
              content: Form(
                key: form,
                child: TextFormField(
                  autofocus: true,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: t('Dhikr phrase', 'نص الذكر'),
                  ),
                  validator: (value) {
                    return value == null || value.trim().isEmpty
                        ? t('Enter a dhikr phrase.', 'أدخل نص الذكر.')
                        : null;
                  },
                  onSaved: (value) => entered = value!.trim(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('Cancel', 'إلغاء')),
                ),
                FilledButton(
                  onPressed: () {
                    if (!form.currentState!.validate()) return;
                    form.currentState!.save();
                    Navigator.pop(context, entered);
                  },
                  child: Text(t('Save dhikr', 'حفظ الذكر')),
                ),
              ],
            ),
          ),
    );
    if (!mounted || value == null) return null;
    var index = _customPhrases.indexOf(value);
    if (index < 0) {
      index = _customPhrases.length;
      _customPhrases = [..._customPhrases, value];
      await _prefs!.setStringList(_customKey, _customPhrases);
    }
    return _phrases.length + index;
  }

  Future<void> _choosePreset() async {
    var mode = _preset.mode;
    var phrase = _preset.phrase;
    var target = _preset.target;
    final selected = await showModalBottomSheet<_Preset>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder:
          (context) => Directionality(
            textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
            child: StatefulBuilder(
              builder: (context, update) {
                return SafeArea(
                  child: FractionallySizedBox(
                    heightFactor: 0.83,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            t('Choose dhikr', 'اختر الذكر'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: ListView(
                              children: [
                                for (final option in _Mode.values)
                                  Card(
                                    clipBehavior: Clip.antiAlias,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        ListTile(
                                          selected: option == mode,
                                          leading: Icon(
                                            option == mode
                                                ? Icons.check_circle
                                                : Icons.radio_button_unchecked,
                                          ),
                                          onTap:
                                              () => update(() => mode = option),
                                          title: Text(_modeLabel(option)),
                                          subtitle:
                                              option == _Mode.free
                                                  ? Text(
                                                    t(
                                                      'Count without a target',
                                                      'عدّ بدون هدف',
                                                    ),
                                                  )
                                                  : null,
                                        ),
                                        if (option == _Mode.guided &&
                                            option == mode)
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              12,
                                              0,
                                              12,
                                              12,
                                            ),
                                            child: Wrap(
                                              spacing: 8,
                                              runSpacing: 4,
                                              children: [
                                                for (int i = 0; i < 3; i++)
                                                  Chip(
                                                    label: Text(
                                                      '${_phraseName(i)} ×${n(i == 2 ? 34 : 33)}',
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        if (option == _Mode.single &&
                                            option == mode)
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              12,
                                              0,
                                              12,
                                              12,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                  spacing: 8,
                                                  children: [
                                                    for (
                                                      int i = 0;
                                                      i < _phraseCount;
                                                      i++
                                                    )
                                                      ChoiceChip(
                                                        label: Text(
                                                          _phraseName(i),
                                                        ),
                                                        selected: phrase == i,
                                                        onSelected:
                                                            (_) => update(
                                                              () => phrase = i,
                                                            ),
                                                      ),
                                                    ActionChip(
                                                      avatar: const Icon(
                                                        Icons.add,
                                                      ),
                                                      label: Text(
                                                        t(
                                                          'Add custom dhikr',
                                                          'إضافة ذكر مخصص',
                                                        ),
                                                      ),
                                                      onPressed: () async {
                                                        final index =
                                                            await _addCustomDhikr();
                                                        if (index != null &&
                                                            context.mounted) {
                                                          update(
                                                            () =>
                                                                phrase = index,
                                                          );
                                                        }
                                                      },
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Wrap(
                                                  spacing: 8,
                                                  children: [
                                                    for (final value in [
                                                      33,
                                                      99,
                                                    ])
                                                      ChoiceChip(
                                                        label: Text(n(value)),
                                                        selected:
                                                            target == value,
                                                        onSelected:
                                                            (_) => update(
                                                              () =>
                                                                  target =
                                                                      value,
                                                            ),
                                                      ),
                                                    ActionChip(
                                                      label: Text(
                                                        target == 33 ||
                                                                target == 99
                                                            ? t(
                                                              'Custom',
                                                              'مخصص',
                                                            )
                                                            : t(
                                                              'Custom ${n(target)}',
                                                              'مخصص ${n(target)}',
                                                            ),
                                                      ),
                                                      onPressed: () async {
                                                        final value =
                                                            await _customTarget(
                                                              target,
                                                            );
                                                        if (value != null &&
                                                            context.mounted) {
                                                          update(
                                                            () =>
                                                                target = value,
                                                          );
                                                        }
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed:
                                () => Navigator.pop(context, (
                                  mode: mode,
                                  phrase: phrase,
                                  target: target,
                                )),
                            child: Text(t('Apply & resume', 'تطبيق ومتابعة')),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
    );
    if (!mounted || selected == null || selected == _preset) return;
    if (_total > 0) {
      final confirmed = await _confirm(
        t('Start a new session?', 'بدء جلسة جديدة؟'),
        t(
          'Changing the preset clears the current session and its rounds.',
          'سيؤدي تغيير الذكر إلى مسح الجلسة الحالية ودوراتها.',
        ),
        t('Start new session', 'بدء جلسة جديدة'),
      );
      if (!mounted || !confirmed) return;
    }
    setState(() {
      _clearCompletion();
      _preset = selected;
      _total = 0;
      _undoFloor = 0;
    });
    _save();
  }

  String _phraseName(int index) =>
      index >= _phrases.length
          ? _customPhrases[index - _phrases.length]
          : _rtl
          ? _phrases[index].$2
          : _phrases[index].$1;

  String _modeLabel(_Mode mode) => switch (mode) {
    _Mode.guided => t('After-prayer dhikr', 'أذكار بعد الصلاة'),
    _Mode.single => t('Single dhikr', 'ذكر واحد'),
    _Mode.free => t('Free count', 'العدّ الحر'),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final gold =
        theme.brightness == Brightness.dark
            ? colors.onSecondaryContainer
            : colors.secondaryContainer;
    final (phrase, count, target) = _completedStep ?? _progress(_total);
    final guided = _preset.mode == _Mode.guided;
    final free = _preset.mode == _Mode.free;
    final step =
        guided
            ? t('Step ${n(phrase + 1)} of 3', 'الخطوة ${n(phrase + 1)} من ٣')
            : '';
    final countLabel = target == 0 ? n(count) : '${n(count)} / ${n(target)}';
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('Tasbih', 'التسبيح')),
          actions: [
            IconButton(
              tooltip:
                  _haptics
                      ? t('Turn haptics off', 'إيقاف الاهتزاز')
                      : t('Turn haptics on', 'تشغيل الاهتزاز'),
              icon: Icon(_haptics ? Icons.vibration : Icons.mobile_off),
              onPressed:
                  _prefs == null
                      ? null
                      : () {
                        setState(() => _haptics = !_haptics);
                        unawaited(_prefs!.setBool('tasbihHaptics', _haptics));
                      },
            ),
            IconButton(
              tooltip: t('Switch to Arabic', 'التبديل إلى الإنجليزية'),
              icon: const Icon(Icons.translate),
              onPressed:
                  _prefs == null
                      ? null
                      : () {
                        final arabic = !_rtl;
                        setState(() => _arabic = arabic);
                        unawaited(setAppLanguage(arabic ? 'ar' : 'en'));
                      },
            ),
          ],
        ),
        body:
            _prefs == null
                ? const Center(child: CircularProgressIndicator())
                : AppBackground(
                  child: SafeArea(
                    child: Column(
                      children: [
                        Expanded(
                          child: Semantics(
                            button: true,
                            liveRegion: true,
                            label: t('Tap to count', 'اضغط للعدّ'),
                            value:
                                '${free ? "" : "${_phraseName(phrase)}, "}$countLabel'
                                '${free ? "" : ", ${t('Rounds completed', 'الدورات المكتملة')} ${n(_rounds)}"}',
                            onTap: _count,
                            excludeSemantics: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              excludeFromSemantics: true,
                              onTap: _count,
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final diameter = math.min(
                                    304.0,
                                    constraints.maxWidth - 40,
                                  );
                                  return SingleChildScrollView(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      12,
                                      16,
                                      16,
                                    ),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: math.max(
                                          0,
                                          constraints.maxHeight - 28,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Wrap(
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              Chip(
                                                label: Text(
                                                  guided
                                                      ? '${_modeLabel(_preset.mode)} · $step'
                                                      : _modeLabel(
                                                        _preset.mode,
                                                      ),
                                                ),
                                              ),
                                              if (!free)
                                                Chip(
                                                  label: Text(
                                                    t(
                                                      'Rounds completed · ${n(_rounds)}',
                                                      'الدورات المكتملة · ${n(_rounds)}',
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          if (!free)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 12,
                                                  ),
                                              child: Column(
                                                children: [
                                                  Text(
                                                    phrase >= _phrases.length
                                                        ? _phraseName(phrase)
                                                        : _phrases[phrase].$2,
                                                    textDirection:
                                                        TextDirection.rtl,
                                                    textAlign: TextAlign.center,
                                                    style: theme
                                                        .textTheme
                                                        .displaySmall
                                                        ?.copyWith(
                                                          color: colors.primary,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                  if (!_rtl &&
                                                      phrase <
                                                          _phrases.length) ...[
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      _phrases[phrase].$1,
                                                      style:
                                                          theme
                                                              .textTheme
                                                              .titleLarge,
                                                    ),
                                                    Text(
                                                      _phrases[phrase].$3,
                                                      style:
                                                          theme
                                                              .textTheme
                                                              .bodyMedium,
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          Center(
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              width: diameter,
                                              height: diameter,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: RadialGradient(
                                                  colors: [
                                                    colors.primaryContainer,
                                                    Color.lerp(
                                                      colors.primaryContainer,
                                                      colors.shadow,
                                                      0.52,
                                                    )!,
                                                  ],
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: (_completedStep ==
                                                                null
                                                            ? colors.shadow
                                                            : gold)
                                                        .withValues(
                                                          alpha: 0.35,
                                                        ),
                                                    blurRadius: 26,
                                                    offset: const Offset(0, 8),
                                                  ),
                                                ],
                                              ),
                                              child: CustomPaint(
                                                painter:
                                                    free
                                                        ? null
                                                        : _BeadRing(
                                                          gold,
                                                          count / target,
                                                        ),
                                                child: Center(
                                                  child: Padding(
                                                    padding: EdgeInsets.all(
                                                      diameter * 0.14,
                                                    ),
                                                    child: FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            countLabel,
                                                            textDirection:
                                                                TextDirection
                                                                    .ltr,
                                                            style: theme
                                                                .textTheme
                                                                .displayLarge
                                                                ?.copyWith(
                                                                  color: gold,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  fontFeatures:
                                                                      const [
                                                                        FontFeature.tabularFigures(),
                                                                      ],
                                                                ),
                                                          ),
                                                          const SizedBox(
                                                            height: 8,
                                                          ),
                                                          Text(
                                                            t(
                                                              'Tap to count',
                                                              'اضغط للعدّ',
                                                            ),
                                                            style: TextStyle(
                                                              color:
                                                                  colors
                                                                      .onPrimaryContainer,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 12,
                                            ),
                                            child: Text(
                                              _completedStep == null
                                                  ? ''
                                                  : guided && phrase < 2
                                                  ? t(
                                                    'Step complete',
                                                    'اكتملت الخطوة',
                                                  )
                                                  : t(
                                                    'Round complete',
                                                    'اكتملت الدورة',
                                                  ),
                                              textAlign: TextAlign.center,
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                    color: colors.secondary,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 8,
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                children: [
                                  TextButton.icon(
                                    onPressed:
                                        _total > _undoFloor ? _undo : null,
                                    icon: const Icon(Icons.undo),
                                    label: Text(t('Undo', 'تراجع')),
                                  ),
                                  FilledButton.icon(
                                    onPressed: _choosePreset,
                                    icon: const Icon(Icons.list),
                                    label: Text('ذكر'),
                                  ),
                                  TextButton.icon(
                                    onPressed:
                                        _total > _undoFloor ? _reset : null,
                                    icon: const Icon(Icons.restart_alt),
                                    label: Text(t('Reset', 'إعادة ضبط')),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
      ),
    );
  }
}

class _BeadRing extends CustomPainter {
  const _BeadRing(this.color, this.progress);
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 9;
    final track = Rect.fromCircle(center: center, radius: radius);
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
    canvas.drawCircle(
      center,
      radius,
      paint..color = color.withValues(alpha: 0.18),
    );
    if (progress > 0) {
      canvas.drawArc(
        track,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        paint..color = color,
      );
    }
    paint.style = PaintingStyle.fill;
    for (var i = 0; i < 33; i++) {
      final angle = 2 * math.pi * i / 33 - math.pi / 2;
      final dot =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 11);
      canvas.drawCircle(
        dot,
        2.4,
        paint..color = color.withValues(alpha: i / 33 < progress ? 1 : 0.24),
      );
    }
  }

  @override
  bool shouldRepaint(_BeadRing oldDelegate) =>
      progress != oldDelegate.progress || color != oldDelegate.color;
}
