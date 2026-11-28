import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/auth_scaffold.dart';
import 'legal_texts.dart';
import 'privacy_notice_sheet.dart';

/// Kayıt sırasında istenen onaylar. Ticari elektronik ileti izni isteğe bağlıdır.
class ConsentChoices {
  const ConsentChoices({this.explicitConsent = false, this.terms = false, this.commercial = false});

  final bool explicitConsent;
  final bool terms;
  final bool commercial;

  bool get requiredAccepted => explicitConsent && terms;

  ConsentChoices copyWith({bool? explicitConsent, bool? terms, bool? commercial}) => ConsentChoices(
        explicitConsent: explicitConsent ?? this.explicitConsent,
        terms: terms ?? this.terms,
        commercial: commercial ?? this.commercial,
      );
}

/// Zorunlu kutular işaretli değilse uyarır; işaretliyse Aydınlatma Metni onayını ister.
Future<bool> confirmRegistrationConsents(BuildContext context, ConsentChoices choices) async {
  if (!choices.requiredAccepted) {
    showMessage(context, 'Devam etmek için Açık Rıza Metni ve Kullanım Koşulları onaylanmalı.');
    return false;
  }
  return showPrivacyNoticeSheet(context);
}

class ConsentChecklist extends StatelessWidget {
  const ConsentChecklist({super.key, required this.value, required this.onChanged});

  final ConsentChoices value;
  final ValueChanged<ConsentChoices> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConsentCheckbox(
          value: value.explicitConsent,
          onChanged: (v) => onChanged(value.copyWith(explicitConsent: v)),
          linkText: 'Açık Rıza Metni',
          suffix: "'ni okudum, onaylıyorum.",
          url: explicitConsentUrl,
        ),
        ConsentCheckbox(
          value: value.terms,
          onChanged: (v) => onChanged(value.copyWith(terms: v)),
          linkText: 'Kullanım Koşulları ve Gizlilik Politikası',
          suffix: "'nı kabul ediyorum.",
          url: termsUrl,
        ),
        ConsentCheckbox(
          value: value.commercial,
          onChanged: (v) => onChanged(value.copyWith(commercial: v)),
          linkText: 'Ticari Elektronik İleti',
          suffix: ' gönderilmesine izin veriyorum. (İsteğe bağlı)',
          url: commercialMessagesUrl,
        ),
      ],
    );
  }
}

/// Sola yaslı onay kutusu; [linkText] mavi, altı çizili ve tıklanabilir gösterilir.
class ConsentCheckbox extends StatefulWidget {
  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.linkText,
    required this.suffix,
    this.url = '',
    this.onLinkTap,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String linkText;
  final String suffix;
  final String url;
  final VoidCallback? onLinkTap;

  @override
  State<ConsentCheckbox> createState() => _ConsentCheckboxState();
}

class _ConsentCheckboxState extends State<ConsentCheckbox> {
  late final TapGestureRecognizer _linkTap = TapGestureRecognizer()..onTap = _openLink;

  void _openLink() {
    if (widget.url.isEmpty) return;
    widget.onLinkTap?.call();
  }

  @override
  void dispose() {
    _linkTap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.textPrimary);
    return InkWell(
      onTap: () => widget.onChanged(!widget.value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Checkbox(
              value: widget.value,
              onChanged: (v) => widget.onChanged(v ?? false),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: style,
                  children: [
                    TextSpan(
                      text: widget.linkText,
                      recognizer: _linkTap,
                      style: TextStyle(
                        color: colors.link,
                        decoration: TextDecoration.underline,
                        decorationColor: colors.link,
                      ),
                    ),
                    TextSpan(text: widget.suffix),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
