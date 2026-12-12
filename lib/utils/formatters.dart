import 'package:intl/intl.dart';

/// Formatting helpers for currency, dates, and compact numbers.
class Formatters {
  Formatters._();

  static final NumberFormat _currency = NumberFormat.currency(
    symbol: '\$',
    decimalDigits: 2,
  );

  static final DateFormat _dateTime = DateFormat('MMM dd, yyyy • hh:mm a');
  static final DateFormat _shortDate = DateFormat('MMM dd, yyyy');

  static String currency(double amount) => _currency.format(amount);

  static String dateTime(DateTime date) => _dateTime.format(date.toLocal());

  static String shortDate(DateTime date) => _shortDate.format(date.toLocal());
}
