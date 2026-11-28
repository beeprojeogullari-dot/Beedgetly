import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/depth_button.dart';
import 'legal_texts.dart';

/// Kayıttan önce gösterilir; `true` yalnızca "Okudum, onaylıyorum" işaretlenip "Devam et"e basılınca döner.
Future<bool> showPrivacyNoticeSheet(BuildContext context) async {
  final accepted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const PrivacyNoticeSheet(),
  );
  return accepted ?? false;
}

class PrivacyNoticeSheet extends StatefulWidget {
  const PrivacyNoticeSheet({super.key});

  @override
  State<PrivacyNoticeSheet> createState() => _PrivacyNoticeSheetState();
}

class _PrivacyNoticeSheetState extends State<PrivacyNoticeSheet> {
  bool _read = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.9,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 12, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(privacyNoticeTitle, style: text.headlineSmall)),
                IconButton(
                  tooltip: 'Kapat',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Scrollbar(
                child: ListView.separated(
                  padding: const EdgeInsets.only(right: 12),
                  itemCount: privacyNoticeBody.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => Text(
                    privacyNoticeBody[i],
                    style: text.bodyMedium?.copyWith(color: colors.textPrimary, height: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CheckboxListTile(
                    value: _read,
                    onChanged: (v) => setState(() => _read = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Okudum, onaylıyorum'),
                  ),
                  const SizedBox(height: 8),
                  DepthButton(
                    label: 'Devam et',
                    expand: true,
                    onPressed: _read ? () => Navigator.of(context).pop(true) : null,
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
