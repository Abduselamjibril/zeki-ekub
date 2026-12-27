import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';

class StatusBadge extends ConsumerWidget {
  const StatusBadge(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (bg, fg) = _colorsFor(status);
    final label = s.isAm ? _amLabel(status) : status.replaceAll('_', ' ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _amLabel(String raw) {
    switch (raw.toUpperCase()) {
      case 'ACTIVE':
        return 'ንቁ';
      case 'INACTIVE':
        return 'የታገደ';
      case 'DRAFT':
        return 'ረቂቅ';
      case 'COMPLETED':
        return 'ተጠናቋል';
      case 'COMPLETED — PAYOUT UNPAID':
        return 'ተጠናቋል — ክፍያ አልተፈጸመም';
      case 'PAID':
        return 'ተከፍሏል';
      case 'UNPAID':
        return 'ያልተከፈለ';
      case 'OVERDUE':
        return 'ጊዜው ያለፈበት';
      case 'PENDING':
      case 'PENDING_VERIFICATION':
        return 'ማረጋገጫ በመጠባበቅ ላይ';
      case 'PENDING_COLLECTOR_DECISION':
        return 'የሰብሳቢ ውሳኔ በመጠባበቅ ላይ';
      case 'PENDING_MEMBER_APPROVAL':
        return 'የአባል ፈቃድ በመጠባበቅ ላይ';
      case 'APPROVED':
        return 'ጸድቋል';
      case 'REJECTED':
        return 'ውድቅ ተደርጓል';
      case 'AGREED':
        return 'ስምምነት ተደርጓል';
      case 'DRAW_REQUIRED':
        return 'እጣ ያስፈልጋል';
      case 'DRAW_COMPLETE':
        return 'እጣው ተጠናቋል';
      case 'WON':
        return 'አሸንፏል';
      case 'NOT_CLAIMED':
        return 'አልተጠየቀም';
      case 'WAITING_FOR_PAYMENTS':
        return 'ክፍያ በመጠባበቅ ላይ';
      case 'APPROVED_WAITING_FOR_PAYMENTS':
        return 'ጸድቋል • ክፍያ ይጠብቃል';
      case 'BLOCKED_EMPTY_POOL':
        return 'ምንም ብቁ አባል የለም';
      case 'AWAITING_RECIPIENT_CONFIRMATION':
        return 'የተቀባይ ማረጋገጫ ይጠብቃል';
      case 'DISPUTED':
        return 'አለመግባባት';
      case 'RESOLUTION_RECORDED':
        return 'መፍትሄ ተመዝግቧል';
      case 'CONFIRMED':
        return 'ተረጋግጧል';
      case 'NOT_PAID':
        return 'አልተከፈለም';
      case 'DISBURSED':
        return 'ተሰጥቷል';
      case 'NONE':
        return 'የለም';
      default:
        return raw.replaceAll('_', ' ');
    }
  }

  (Color, Color) _colorsFor(String s) {
    switch (s.toUpperCase()) {
      case 'PAID':
      case 'APPROVED':
      case 'CONFIRMED':
      case 'ACTIVE':
      case 'COMPLETED':
      case 'AGREED':
      case 'DRAW_COMPLETE':
      case 'WON':
        return (const Color(0xFFE6F4EA), const Color(0xFF137333));
      case 'OVERDUE':
      case 'REJECTED':
      case 'DISPUTED':
      case 'BLOCKED_EMPTY_POOL':
        return (const Color(0xFFFCE8E6), const Color(0xFFC5221F));
      case 'PENDING':
      case 'PENDING_VERIFICATION':
      case 'PENDING_COLLECTOR_DECISION':
      case 'PENDING_MEMBER_APPROVAL':
      case 'AWAITING_RECIPIENT_CONFIRMATION':
      case 'WAITING_FOR_PAYMENTS':
      case 'APPROVED_WAITING_FOR_PAYMENTS':
      case 'DRAW_REQUIRED':
      case 'RESOLUTION_RECORDED':
      case 'NOT_PAID':
        return (const Color(0xFFFEF7E0), const Color(0xFFB06000));
      default:
        return (Colors.grey.shade200, Colors.grey.shade800);
    }
  }
}
