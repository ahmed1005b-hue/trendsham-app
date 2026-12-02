import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/size_advice.dart';
import '../services/api_exception.dart';

/// يحفظ الطول والوزن (والجنس اختيارياً) ويرجع الاقتراح الجديد إن وُجد.
typedef SaveMeasurements = Future<SizeAdvice?> Function(
    int heightCm, int weightKg, String? gender);

/// صندوق "المقاس المقترح إلك" في صفحة قطعة اللبس (نفس صندوق الموقع).
class SizeAdviceBox extends StatelessWidget {
  final SizeAdvice advice;
  final SaveMeasurements onSave;
  final VoidCallback onLogin;

  const SizeAdviceBox({
    super.key,
    required this.advice,
    required this.onSave,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('size-advice'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: advice.needsLogin
          ? _row(
              context,
              const AppText('سجّل دخولك لنقترح عليك مقاسك على هذه القطعة.',
                  style: TextStyle(fontSize: 13)),
              TextButton(onPressed: onLogin, child: const AppText('دخول')),
            )
          : advice.isOk
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row(
                      context,
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          const AppText('المقاس المقترح إلك:',
                              style: TextStyle(fontSize: 13)),
                          Text(advice.size!,
                              key: const Key('size-advice-size'),
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary)),
                        ],
                      ),
                      TextButton(
                        key: const Key('size-advice-edit'),
                        onPressed: () => showMeasurementsSheet(context,
                            advice: advice, onSave: onSave),
                        child: const AppText('تعديل'),
                      ),
                    ),
                    for (final note in advice.notes)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: AppText(note,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                      ),
                  ],
                )
              : _row(
                  context,
                  const AppText(
                      'اعرف مقاسك: اكتب طولك ووزنك مرة وحدة، ونقترح عليك المقاس على كل قطعة لبس.',
                      style: TextStyle(fontSize: 13)),
                  FilledButton.tonal(
                    key: const Key('size-advice-start'),
                    onPressed: () => showMeasurementsSheet(context,
                        advice: advice, onSave: onSave),
                    child: const AppText('اقترح مقاسي'),
                  ),
                ),
    );
  }

  Widget _row(BuildContext context, Widget text, Widget action) {
    return Row(
      children: [
        const Icon(Icons.straighten, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(child: text),
        action,
      ],
    );
  }
}

/// نافذة الطول والوزن (من صفحة القطعة أو من الملف الشخصي).
Future<void> showMeasurementsSheet(
  BuildContext context, {
  SizeAdvice? advice,
  int? heightCm,
  int? weightKg,
  bool askGender = true,
  required SaveMeasurements onSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _MeasurementsForm(
        heightCm: heightCm ?? advice?.heightCm,
        weightKg: weightKg ?? advice?.weightKg,
        askGender: askGender,
        onSave: onSave,
      ),
    ),
  );
}

class _MeasurementsForm extends StatefulWidget {
  final int? heightCm;
  final int? weightKg;
  final bool askGender;
  final SaveMeasurements onSave;

  const _MeasurementsForm({
    this.heightCm,
    this.weightKg,
    required this.askGender,
    required this.onSave,
  });

  @override
  State<_MeasurementsForm> createState() => _MeasurementsFormState();
}

class _MeasurementsFormState extends State<_MeasurementsForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _height =
      TextEditingController(text: widget.heightCm?.toString() ?? '');
  late final TextEditingController _weight =
      TextEditingController(text: widget.weightKg?.toString() ?? '');
  String? _gender;
  bool _saving = false;

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  String? _check(String? value, int min, int max, String message) {
    final n = int.tryParse((value ?? '').trim());
    return n == null || n < min || n > max ? context.tr(message) : null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(int.parse(_height.text.trim()),
          int.parse(_weight.text.trim()), _gender);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppText('مقاساتي',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const AppText(
                  'اكتب طولك ووزنك مرة وحدة، ونقترح عليك المقاس على كل قطعة لبس. الاقتراح بيتحسّن من المرتجعات اللي سببها المقاس.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('measure-height'),
                      controller: _height,
                      keyboardType: TextInputType.number,
                      decoration:
                          InputDecoration(labelText: context.tr('الطول (سم)')),
                      validator: (v) => _check(
                          v, 100, 230, 'اكتب طولك بالسنتيمتر، بين 100 و230.'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('measure-weight'),
                      controller: _weight,
                      keyboardType: TextInputType.number,
                      decoration:
                          InputDecoration(labelText: context.tr('الوزن (كغ)')),
                      validator: (v) =>
                          _check(v, 25, 250, 'اكتب وزنك بالكيلو، بين 25 و250.'),
                    ),
                  ),
                ],
              ),
              if (widget.askGender) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const AppText('الجنس (اختياري)',
                        style: TextStyle(fontSize: 13)),
                    for (final g in const ['male', 'female'])
                      ChoiceChip(
                        label: AppText(g == 'male' ? 'ذكر' : 'أنثى'),
                        selected: _gender == g,
                        onSelected: (s) =>
                            setState(() => _gender = s ? g : null),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('measure-save'),
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const AppText('حفظ مقاساتي'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
