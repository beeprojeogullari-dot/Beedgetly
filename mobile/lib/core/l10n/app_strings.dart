class AppStrings {
  static const currencyName = 'coin';
  static const appName = 'Beedgetly';

  /// Display form of [currencyName], with the first letter capitalized.
  static String get currencyTitle {
    if (currencyName.isEmpty) return currencyName;
    return '${currencyName[0].toUpperCase()}${currencyName.substring(1)}';
  }
}
