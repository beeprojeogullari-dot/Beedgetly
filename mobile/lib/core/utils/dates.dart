import 'package:intl/intl.dart';

final dateFormatTr = DateFormat('dd.MM.yyyy', 'tr');

String formatDateTr(DateTime date) => dateFormatTr.format(date);
