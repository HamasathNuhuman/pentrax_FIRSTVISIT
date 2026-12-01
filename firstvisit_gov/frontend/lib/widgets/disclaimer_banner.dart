import 'package:flutter/material.dart';
import '../core/theme.dart';

class DisclaimerBanner extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool warningStyle;

  const DisclaimerBanner({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.warningStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = warningStyle ? CivicTheme.statusWarningBg : CivicTheme.softBlueBg;
    final border = warningStyle
        ? CivicTheme.statusWarning.withValues(alpha: 0.35)
        : CivicTheme.primaryBlue.withValues(alpha: 0.2);
    final fg = warningStyle ? const Color(0xFF92400E) : CivicTheme.primaryBlue;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
