import 'package:flutter/material.dart';

import 'store.dart';

/// Har add-entry dialog ke top par calendar/date select.
/// Default wohi date jo screen par khuli hai; badal kar purani ya
/// aane wali date ki entry usi date mein save hoti hai.
class EntryDateField extends StatelessWidget {
  const EntryDateField({
    super.key,
    required this.date,
    required this.onChanged,
  });

  final String date; // yyyy-MM-dd
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () async {
        final initial = DateTime.tryParse(date) ?? DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(2024),
          lastDate: DateTime(2035),
        );
        if (picked != null) onChanged(dateKey(picked));
      },
      icon: const Icon(Icons.calendar_month),
      label: Text('Date / تاریخ: $date'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 48),
        alignment: Alignment.centerLeft,
      ),
    );
  }
}
