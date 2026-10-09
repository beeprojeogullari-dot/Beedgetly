import 'package:flutter/material.dart';

/// Icon keys accepted by the API. Must match `backend/app/core/category_icons.py`.
const categoryIconKeys = [
  'shopping_bag',
  'restaurant',
  'directions_bus',
  'movie',
  'home',
  'medical_services',
  'receipt_long',
  'more_horiz',
  'payments',
  'work',
  'trending_up',
  'shopping_cart',
  'local_cafe',
  'fitness_center',
  'school',
  'pets',
  'flight',
  'phone_iphone',
  'card_giftcard',
  'savings',
  'category',
  'star',
  'bolt',
  'favorite',
  'local_grocery_store',
  'directions_car',
  'child_care',
  'sports_esports',
  'smoking_rooms',
  'local_bar',
  'casino',
  'lunch_dining',
];

IconData categoryIcon(String key) {
  return switch (key) {
    'shopping_bag' => Icons.shopping_bag_outlined,
    'restaurant' => Icons.restaurant_outlined,
    'directions_bus' => Icons.directions_bus_outlined,
    'movie' => Icons.movie_outlined,
    'home' => Icons.home_outlined,
    'medical_services' => Icons.medical_services_outlined,
    'receipt_long' => Icons.receipt_long_outlined,
    'more_horiz' => Icons.more_horiz,
    'payments' => Icons.payments_outlined,
    'work' => Icons.work_outline,
    'trending_up' => Icons.trending_up,
    'shopping_cart' => Icons.shopping_cart_outlined,
    'local_cafe' => Icons.local_cafe_outlined,
    'fitness_center' => Icons.fitness_center_outlined,
    'school' => Icons.school_outlined,
    'pets' => Icons.pets_outlined,
    'flight' => Icons.flight_outlined,
    'phone_iphone' => Icons.phone_iphone,
    'card_giftcard' => Icons.card_giftcard_outlined,
    'savings' => Icons.savings_outlined,
    'star' => Icons.star_outline,
    'bolt' => Icons.bolt_outlined,
    'favorite' => Icons.favorite_outline,
    'local_grocery_store' => Icons.local_grocery_store_outlined,
    'directions_car' => Icons.directions_car_outlined,
    'child_care' => Icons.child_care_outlined,
    'sports_esports' => Icons.sports_esports_outlined,
    'smoking_rooms' => Icons.smoking_rooms,
    'local_bar' => Icons.local_bar,
    'casino' => Icons.casino_outlined,
    'lunch_dining' => Icons.lunch_dining,
    _ => Icons.category_outlined,
  };
}

List<Color> categoryColorChoices({
  required Color income,
  required Color expense,
  required Color warning,
  required Color primary,
  required Color primaryDim,
  required Color muted,
}) {
  return [
    primary,
    primaryDim,
    income,
    expense,
    warning,
    Color.lerp(primary, income, 0.45)!,
    Color.lerp(expense, warning, 0.4)!,
    muted,
  ];
}

String colorToHex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

Color colorFromHex(String hex) {
  final value = int.parse(hex.replaceFirst('#', ''), radix: 16);
  return Color(0xFF000000 | value);
}
