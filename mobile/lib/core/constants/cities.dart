/// 81 il; backend `app/core/cities.py` ile aynı yazımlar.
const cities = [
  'Adana', 'Adıyaman', 'Afyonkarahisar', 'Ağrı', 'Aksaray', 'Amasya', 'Ankara', 'Antalya',
  'Ardahan', 'Artvin', 'Aydın', 'Balıkesir', 'Bartın', 'Batman', 'Bayburt', 'Bilecik',
  'Bingöl', 'Bitlis', 'Bolu', 'Burdur', 'Bursa', 'Çanakkale', 'Çankırı', 'Çorum', 'Denizli',
  'Diyarbakır', 'Düzce', 'Edirne', 'Elazığ', 'Erzincan', 'Erzurum', 'Eskişehir', 'Gaziantep',
  'Giresun', 'Gümüşhane', 'Hakkari', 'Hatay', 'Iğdır', 'Isparta', 'İstanbul', 'İzmir',
  'Kahramanmaraş', 'Karabük', 'Karaman', 'Kars', 'Kastamonu', 'Kayseri', 'Kilis', 'Kırıkkale',
  'Kırklareli', 'Kırşehir', 'Kocaeli', 'Konya', 'Kütahya', 'Malatya', 'Manisa', 'Mardin',
  'Mersin', 'Muğla', 'Muş', 'Nevşehir', 'Niğde', 'Ordu', 'Osmaniye', 'Rize', 'Sakarya',
  'Samsun', 'Şanlıurfa', 'Siirt', 'Sinop', 'Şırnak', 'Sivas', 'Tekirdağ', 'Tokat', 'Trabzon',
  'Tunceli', 'Uşak', 'Van', 'Yalova', 'Yozgat', 'Zonguldak',
];

const occupationSuggestions = [
  'Öğrenci', 'Öğretmen', 'Mühendis', 'Yazılım Geliştirici', 'Doktor', 'Hemşire', 'Avukat',
  'Muhasebeci', 'Memur', 'Esnaf', 'Serbest Çalışan', 'Satış Temsilcisi', 'Tasarımcı',
  'İşçi', 'Şoför', 'Aşçı', 'Emekli', 'Ev Hanımı / Ev Erkeği', 'Akademisyen', 'Polis',
  'Asker', 'Eczacı', 'Mimar', 'Bankacı', 'Girişimci', 'Çalışmıyor',
];

/// Türkçe kurallarına göre küçük harfe çevirir (İ→i, I→ı).
String lowerTr(String value) =>
    value.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
