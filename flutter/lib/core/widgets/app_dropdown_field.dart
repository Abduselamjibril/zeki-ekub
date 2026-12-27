import 'package:flutter/material.dart';

class AppDropdownOption<T> {
  const AppDropdownOption({required this.value, required this.label});

  final T value;
  final String label;
}

class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final List<AppDropdownOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final selectedLabel = options
        .where((o) => o.value == value)
        .map((o) => o.label)
        .firstOrNull;

    return PopupMenuButton<T>(
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 200, maxHeight: 280),
      onSelected: onChanged,
      itemBuilder: (_) => options
          .map(
            (opt) => PopupMenuItem<T>(
              value: opt.value,
              child: Text(opt.label, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        isEmpty: selectedLabel == null,
        child: Text(
          selectedLabel ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
