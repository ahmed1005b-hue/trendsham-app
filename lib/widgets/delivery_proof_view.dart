import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/delivery_proof.dart';
import '../utils/image_picker_helper.dart';

/// رمز الاستلام في صفحة طلب الزبون: يعطيه لمن يسلّمه الطرد.
class DeliveryCodeBox extends StatelessWidget {
  final String code;

  const DeliveryCodeBox({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('delivery-code'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const AppText('رمز الاستلام:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(width: 8),
                  Text(code,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                          fontSize: 20,
                          letterSpacing: 4,
                          fontWeight: FontWeight.bold)),
                ]),
                const AppText('اعطِه لمن يسلّمك الطرد، وبس لما تستلمه بإيدك.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// إثبات تسليم طرد مُسلَّم: الطريقة والوقت، وصورة الطرد إن وُجدت.
class DeliveryProofView extends StatelessWidget {
  final DeliveryProofInfo proof;

  const DeliveryProofView({super.key, required this.proof});

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('delivery-proof'),
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.verified, size: 16, color: AppColors.emerald),
            const SizedBox(width: 4),
            const AppText('إثبات التسليم:', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Expanded(
                child: AppText(proof.label,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600))),
          ]),
          if (proof.at != null)
            Text(DateFormat('yyyy-MM-dd HH:mm').format(proof.at!),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          if (proof.photoUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(
                      child: InteractiveViewer(
                          child: Image.network(proof.photoUrl!))),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(proof.photoUrl!,
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ما يرسله البائع لإثبات التسليم: رمز الزبون أو صورة الطرد.
class DeliveryProofInput {
  final String? code;
  final XFile? photo;

  const DeliveryProofInput({this.code, this.photo});
}

/// يطلب من البائع إثبات التسليم قبل "تم التسليم". null = تراجع.
Future<DeliveryProofInput?> askDeliveryProof(BuildContext context,
        {Future<XFile?> Function()? takePhoto}) =>
    showDialog<DeliveryProofInput>(
      context: context,
      builder: (_) => _DeliveryProofDialog(takePhoto: takePhoto),
    );

class _DeliveryProofDialog extends StatefulWidget {
  final Future<XFile?> Function()? takePhoto;

  const _DeliveryProofDialog({this.takePhoto});

  @override
  State<_DeliveryProofDialog> createState() => _DeliveryProofDialogState();
}

class _DeliveryProofDialogState extends State<_DeliveryProofDialog> {
  final _code = TextEditingController();
  XFile? _photo;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  bool get _ready => _code.text.trim().length == 4 || _photo != null;

  Future<void> _capture() async {
    final XFile? photo;
    if (widget.takePhoto != null) {
      photo = await widget.takePhoto!();
    } else {
      final result =
          await ImagePickerHelper.pickSingle(source: ImageSource.camera);
      if (!mounted) return;
      if (result.errors.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(result.errors.first)));
      }
      photo = result.accepted.isEmpty ? null : result.accepted.first;
    }
    if (mounted && photo != null) setState(() => _photo = photo);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('إثبات التسليم'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppText(
              'لإثبات التسليم: اكتب رمز الاستلام اللي مع الزبون، أو صوّر الطرد عند التسليم.',
              style: TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('delivery-code-input'),
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 4,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
                labelText: context.tr('رمز الاستلام من الزبون')),
          ),
          OutlinedButton.icon(
            key: const Key('delivery-photo-button'),
            onPressed: _capture,
            icon: Icon(_photo == null ? Icons.photo_camera : Icons.check_circle,
                color: _photo == null ? null : AppColors.emerald),
            label: AppText(_photo == null
                ? 'أو صوّر الطرد عند التسليم'
                : 'تم تصوير الطرد'),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('تراجع')),
        FilledButton(
          key: const Key('delivery-proof-confirm'),
          onPressed: _ready
              ? () => Navigator.pop(
                  context,
                  DeliveryProofInput(
                      code: _code.text.trim().length == 4
                          ? _code.text.trim()
                          : null,
                      photo: _photo))
              : null,
          child: const AppText('تم التسليم'),
        ),
      ],
    );
  }
}
