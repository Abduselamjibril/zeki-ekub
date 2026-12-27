import 'package:flutter/material.dart';

class DialogErrorBanner extends StatelessWidget {
  const DialogErrorBanner(this.error, {super.key});

  final String? error;

  @override
  Widget build(BuildContext context) {
    if (error == null || error!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFCE8E6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF28B82)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFC5221F), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error!,
              style: const TextStyle(color: Color(0xFFC5221F), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
