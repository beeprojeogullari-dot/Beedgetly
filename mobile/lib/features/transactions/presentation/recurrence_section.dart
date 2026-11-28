import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../fixed_expenses/data/fixed_expense_models.dart';

/// February allows 29 so a yearly item can fall on the leap day.
int daysInMonth(int month) => const [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1];

int _clampDay(int day, int maxDay) => day < 1 ? 1 : (day > maxDay ? maxDay : day);

bool recurrenceDefaultOn({required String kind, String? categoryName, bool isSystem = false}) {
  return kind == 'income' && isSystem && categoryName == 'Maaş';
}

class RecurrenceSelection {
  const RecurrenceSelection({
    required this.enabled,
    required this.frequency,
    required this.dueDay,
    required this.dueMonth,
    required this.dueWeekday,
  });

  final bool enabled;
  final String frequency;
  final int dueDay;
  final int dueMonth;
  final int dueWeekday;

  Map<String, dynamic>? toJson() {
    if (!enabled) return null;
    return {
      'frequency': frequency,
      if (frequency != 'weekly') 'due_day': dueDay,
      if (frequency == 'yearly') 'due_month': dueMonth,
      if (frequency == 'weekly') 'due_weekday': dueWeekday,
    };
  }
}

class ScheduleValue {
  const ScheduleValue({
    required this.frequency,
    required this.dueDay,
    required this.dueMonth,
    required this.dueWeekday,
  });

  final String frequency;
  final int dueDay;
  final int dueMonth;
  final int dueWeekday;
}

class ScheduleFields extends StatelessWidget {
  const ScheduleFields({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ScheduleValue value;
  final ValueChanged<ScheduleValue> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final maxDay = value.frequency == 'yearly' ? daysInMonth(value.dueMonth) : 31;
    final dueDay = _clampDay(value.dueDay, maxDay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          style: SegmentedButton.styleFrom(side: BorderSide(color: colors.textPrimary)),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'weekly', label: Text('Haftalık')),
            ButtonSegment(value: 'monthly', label: Text('Aylık')),
            ButtonSegment(value: 'yearly', label: Text('Yıllık')),
          ],
          selected: {value.frequency},
          onSelectionChanged: (selected) => onChanged(
            ScheduleValue(
              frequency: selected.first,
              dueDay: dueDay,
              dueMonth: value.dueMonth,
              dueWeekday: value.dueWeekday,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (value.frequency == 'weekly')
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < turkishWeekdays.length; index++)
                ChoiceChip(
                  label: Text(turkishWeekdays[index]),
                  selected: value.dueWeekday == index + 1,
                  onSelected: (_) => onChanged(
                    ScheduleValue(
                      frequency: value.frequency,
                      dueDay: dueDay,
                      dueMonth: value.dueMonth,
                      dueWeekday: index + 1,
                    ),
                  ),
                ),
            ],
          )
        else ...[
          if (value.frequency == 'yearly') ...[
            DropdownButtonFormField<int>(
              key: ValueKey('month-${value.dueMonth}'),
              initialValue: value.dueMonth,
              decoration: const InputDecoration(labelText: 'Ay'),
              items: [
                for (var month = 1; month <= 12; month++)
                  DropdownMenuItem(value: month, child: Text(turkishMonths[month - 1])),
              ],
              onChanged: (month) {
                if (month == null) return;
                onChanged(
                  ScheduleValue(
                    frequency: value.frequency,
                    dueDay: _clampDay(dueDay, daysInMonth(month)),
                    dueMonth: month,
                    dueWeekday: value.dueWeekday,
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
          ],
          DropdownButtonFormField<int>(
            key: ValueKey('day-$maxDay-$dueDay'),
            initialValue: dueDay,
            decoration: const InputDecoration(labelText: 'Gün'),
            items: [
              for (var day = 1; day <= maxDay; day++) DropdownMenuItem(value: day, child: Text('$day')),
            ],
            onChanged: (day) {
              if (day == null) return;
              onChanged(
                ScheduleValue(
                  frequency: value.frequency,
                  dueDay: day,
                  dueMonth: value.dueMonth,
                  dueWeekday: value.dueWeekday,
                ),
              );
            },
          ),
          if (maxDay >= 31) ...[
            const SizedBox(height: 8),
            Text(
              '31. gün, o ay yoksa ayın son gününe kayar.',
              style: TextStyle(color: colors.textMuted, fontSize: 13),
            ),
          ],
        ],
      ],
    );
  }
}

class RecurrenceSection extends StatefulWidget {
  const RecurrenceSection({
    super.key,
    required this.kind,
    required this.categoryName,
    required this.categoryIsSystem,
    required this.date,
  });

  final String kind;
  final String? categoryName;
  final bool categoryIsSystem;
  final DateTime date;

  @override
  State<RecurrenceSection> createState() => RecurrenceSectionState();
}

class RecurrenceSectionState extends State<RecurrenceSection> {
  bool _enabled = false;
  bool _touched = false;
  late String _frequency = 'monthly';
  late int _dueDay = widget.date.day;
  late int _dueMonth = widget.date.month;
  late int _dueWeekday = widget.date.weekday;

  RecurrenceSelection get selection => RecurrenceSelection(
        enabled: _enabled,
        frequency: _frequency,
        dueDay: _dueDay,
        dueMonth: _dueMonth,
        dueWeekday: _dueWeekday,
      );

  @override
  void initState() {
    super.initState();
    _applyDefault();
  }

  @override
  void didUpdateWidget(RecurrenceSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_touched &&
        (oldWidget.kind != widget.kind ||
            oldWidget.categoryName != widget.categoryName ||
            oldWidget.categoryIsSystem != widget.categoryIsSystem)) {
      setState(_applyDefault);
    }
    if (oldWidget.date != widget.date && !_touched) {
      setState(() {
        _dueDay = widget.date.day;
        _dueMonth = widget.date.month;
        _dueWeekday = widget.date.weekday;
      });
    }
  }

  void _applyDefault() {
    final salary = recurrenceDefaultOn(
      kind: widget.kind,
      categoryName: widget.categoryName,
      isSystem: widget.categoryIsSystem,
    );
    _enabled = salary;
    if (salary) _frequency = 'monthly';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Düzenli işlem'),
          value: _enabled,
          onChanged: (value) => setState(() {
            _touched = true;
            _enabled = value;
          }),
        ),
        if (_enabled) ...[
          const SizedBox(height: 8),
          ScheduleFields(
            value: ScheduleValue(
              frequency: _frequency,
              dueDay: _dueDay,
              dueMonth: _dueMonth,
              dueWeekday: _dueWeekday,
            ),
            onChanged: (value) => setState(() {
              _touched = true;
              _frequency = value.frequency;
              _dueDay = value.dueDay;
              _dueMonth = value.dueMonth;
              _dueWeekday = value.dueWeekday;
            }),
          ),
        ],
      ],
    );
  }
}
