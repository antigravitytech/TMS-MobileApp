/// A language offered in Settings › Language.
///
/// [native] and [greeting] are written in the language itself and stay as
/// data. [english] is a catalog key under `language.names` so the English
/// name follows the active locale.
class AppLanguage {
  const AppLanguage(this.code, this.native, this.greeting, {this.english});
  final String code, native, greeting;
  final String? english;
}

/// Languages from the web workspace, in its order.
const appLanguages = [
  AppLanguage('en', 'English', 'Welcome back'),
  AppLanguage('ha', 'Hausa', 'Barka da zuwa'),
  AppLanguage('yo', 'Èdè Yorùbá', 'Ẹ káàbọ̀', english: 'yoruba'),
  AppLanguage('ig', 'Asụsụ Igbo', 'Nnọọ', english: 'igbo'),
  AppLanguage('pcm', 'Naijá', 'How far, you don land', english: 'pidgin'),
  AppLanguage('ff', 'Fulfulde', 'Jam waali'),
  AppLanguage('kr', 'Kanuri', 'Wushe wushe'),
  AppLanguage('tiv', 'Tiv', 'M sugh u'),
  AppLanguage('efi', 'Efịk', 'Amedi', english: 'efik'),
  AppLanguage('ibb', 'Ibibio', 'Amedi'),
  AppLanguage('bin', 'Ẹ̀dó', 'Kóyo', english: 'edo'),
  AppLanguage('urh', 'Urhobo', 'Migwo'),
  AppLanguage('ijc', 'Izon', 'Doo', english: 'ijaw'),
  AppLanguage('nup', 'Nupe', 'Kubẹla'),
  AppLanguage('idu', 'Idoma', 'Abọ'),
  AppLanguage('kcg', 'Tyap', 'A̱ lyia'),
  AppLanguage('gbr', 'Gbagyi', 'Wawu'),
];
