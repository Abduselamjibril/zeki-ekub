import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ActionTickerItem {
  const ActionTickerItem({
    required this.title,
    required this.subtitle,
    required this.route,
    this.isUrgent = false,
  });

  final String title;
  final String subtitle;
  final String route;
  final bool isUrgent;
}

class ActionTickerBanner extends StatefulWidget {
  const ActionTickerBanner({super.key, required this.items});

  final List<ActionTickerItem> items;

  @override
  State<ActionTickerBanner> createState() => _ActionTickerBannerState();
}

class _ActionTickerBannerState extends State<ActionTickerBanner> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ActionTickerBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.items.length) {
      _index = 0;
    }
    if (oldWidget.items.length != widget.items.length) {
      _timer?.cancel();
      _startTimer();
    }
  }

  void _startTimer() {
    if (widget.items.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.items.isEmpty) return;
      setState(() => _index = (_index + 1) % widget.items.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final item = widget.items[_index % widget.items.length];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? (item.isUrgent ? const Color(0xFF3A1A1A) : const Color(0xFF332912))
        : (item.isUrgent ? const Color(0xFFFCE8E6) : const Color(0xFFFEF7E0));
    final border = isDark
        ? (item.isUrgent ? const Color(0xFF8C3630) : const Color(0xFF8A6B1C))
        : (item.isUrgent ? const Color(0xFFF28B82) : const Color(0xFFFDD663));
    final accent = isDark
        ? (item.isUrgent ? const Color(0xFFFF8A80) : const Color(0xFFFFD54F))
        : (item.isUrgent ? const Color(0xFFC5221F) : const Color(0xFFB06000));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push(item.route),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Row(
                key: ValueKey('${item.title}_${item.route}_$_index'),
                children: [
                  Icon(
                    item.isUrgent ? Icons.gpp_maybe_outlined : Icons.campaign_outlined,
                    color: accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          item.subtitle,
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (widget.items.length > 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${(_index % widget.items.length) + 1}/${widget.items.length}',
                        style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600),
                      ),
                    ),
                  Icon(Icons.arrow_forward_ios, size: 14, color: accent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
