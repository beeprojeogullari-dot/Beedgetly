import '../../../core/utils/money.dart';

class Me {
  const Me({
    required this.id,
    required this.username,
    required this.email,
    required this.profileCompleted,
    required this.coins,
  });

  final String id;
  final String username;
  final String email;
  final bool profileCompleted;
  final int coins;

  factory Me.fromJson(Map<String, dynamic> json) => Me(
        id: json['id'] as String,
        username: json['username'] as String,
        email: json['email'] as String,
        profileCompleted: json['profile_completed'] as bool,
        coins: json['coins'] as int,
      );
}

enum Gender {
  female('female', 'Kadın'),
  male('male', 'Erkek'),
  preferNot('prefer_not', 'Belirtmek istemiyorum');

  const Gender(this.api, this.label);
  final String api;
  final String label;

  static Gender fromApi(String value) => values.firstWhere((g) => g.api == value);
}

enum Education {
  primary('primary', 'İlköğretim'),
  highSchool('high_school', 'Lise'),
  associate('associate', 'Ön Lisans'),
  bachelor('bachelor', 'Lisans'),
  master('master', 'Yüksek Lisans'),
  doctorate('doctorate', 'Doktora');

  const Education(this.api, this.label);
  final String api;
  final String label;

  static Education fromApi(String value) => values.firstWhere((e) => e.api == value);
}

class UserProfile {
  const UserProfile({
    required this.monthlyIncome,
    required this.occupation,
    required this.gender,
    required this.education,
    required this.age,
    required this.city,
    this.title,
  });

  final Money monthlyIncome;
  final String occupation;
  final Gender gender;
  final Education education;
  final String? title;
  final int age;
  final String city;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        monthlyIncome: Money.fromApi(json['monthly_income'] as Object),
        occupation: json['occupation'] as String,
        gender: Gender.fromApi(json['gender'] as String),
        education: Education.fromApi(json['education'] as String),
        title: json['title'] as String?,
        age: json['age'] as int,
        city: json['city'] as String,
      );

  Map<String, dynamic> toJson() => {
        'monthly_income': monthlyIncome.toApi(),
        'occupation': occupation,
        'gender': gender.api,
        'education': education.api,
        'title': title,
        'age': age,
        'city': city,
      };
}

class UsernameAvailability {
  const UsernameAvailability({required this.valid, required this.available});

  final bool valid;
  final bool available;

  factory UsernameAvailability.fromJson(Map<String, dynamic> json) => UsernameAvailability(
        valid: json['valid'] as bool,
        available: json['available'] as bool,
      );
}
