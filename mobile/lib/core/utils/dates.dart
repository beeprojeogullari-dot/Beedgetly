import 'package:intl/intl.dart';

final dateFormatTr = DateFormat('dd.MM.yyyy', 'tr');
final monthFormatTr = DateFormat('MMMM yyyy', 'tr');
final weekdayFormatTr = DateFormat('E', 'tr');

String formatDateTr(DateTime date) => dateFormatTr.format(date);

String formatMonthTr(DateTime date) => monthFormatTr.format(date);

String formatWeekdayTr(DateTime date) => weekdayFormatTr.format(date);

String formatIsoDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

DateTime parseIsoDate(String value) {
  final parts = value.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
