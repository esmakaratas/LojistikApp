class Sabitler {
  static const double varsayilanYakitTuketimi = 35.0; // L/100km (TIR)
  static const double varsayilanYakitFiyati = 47.0; // TL/L
  static const double varsayilanOtoyolMaliyeti = 2.5; // TL/km tahmini

  static const double karSkoruKarAgirligi = 0.6;
  static const double karSkoruSapmaAgirligi = 0.2;
  static const double karSkoruRiskAgirligi = 0.2;
  static const double varsayilanRiskKatsayisi = 1.0;

  static const List<String> aracTipleri = ['TIR', 'Kamyon', 'Kamyonet'];

  static const List<double> tonajSecenekleri = [1, 3, 5, 10, 15, 20, 25, 30];

  static const List<String> sehirler = [
    'Adana', 'Adıyaman', 'Afyonkarahisar', 'Ağrı', 'Aksaray', 'Amasya',
    'Ankara', 'Antalya', 'Ardahan', 'Artvin', 'Aydın', 'Balıkesir',
    'Bartın', 'Batman', 'Bayburt', 'Bilecik', 'Bingöl', 'Bitlis',
    'Bolu', 'Burdur', 'Bursa', 'Çanakkale', 'Çankırı', 'Çorum',
    'Denizli', 'Diyarbakır', 'Düzce', 'Edirne', 'Elazığ', 'Erzincan',
    'Erzurum', 'Eskişehir', 'Gaziantep', 'Giresun', 'Gümüşhane',
    'Hakkari', 'Hatay', 'Iğdır', 'Isparta', 'İstanbul', 'İzmir',
    'Kahramanmaraş', 'Karabük', 'Karaman', 'Kars', 'Kastamonu',
    'Kayseri', 'Kırıkkale', 'Kırklareli', 'Kırşehir', 'Kilis',
    'Kocaeli', 'Konya', 'Kütahya', 'Malatya', 'Manisa', 'Mardin',
    'Mersin', 'Muğla', 'Muş', 'Nevşehir', 'Niğde', 'Ordu', 'Osmaniye',
    'Rize', 'Sakarya', 'Samsun', 'Şanlıurfa', 'Siirt', 'Sinop',
    'Sivas', 'Şırnak', 'Tekirdağ', 'Tokat', 'Trabzon', 'Tunceli',
    'Uşak', 'Van', 'Yalova', 'Yozgat', 'Zonguldak',
  ];
}
