import '../../core/localization/app_language.dart';

/// DEVELOPMENT ONLY. Invented text with hand-written translations, so the
/// translation interface can be tried without a server.
class FixtureText {
  const FixtureText(
    this.source, {
    required this.en,
    required this.fr,
    required this.ar,
    required this.zh,
    required this.es,
    required this.pt,
  });

  final AppLanguage source;
  final String en, fr, ar, zh, es, pt;

  String get original => into(source);

  String into(AppLanguage language) => switch (language) {
    AppLanguage.en => en,
    AppLanguage.fr => fr,
    AppLanguage.ar => ar,
    AppLanguage.zh => zh,
    AppLanguage.es => es,
    AppLanguage.pt => pt,
  };
}

abstract final class FixtureTexts {
  static const restaurant = FixtureText(
    AppLanguage.en,
    en: 'Does anyone know a good restaurant near campus?',
    fr: 'Quelqu’un connaît un bon restaurant près du campus ?',
    ar: 'هل يعرف أحد مطعمًا جيدًا بالقرب من الحرم الجامعي؟',
    zh: '有人知道校园附近有什么好餐厅吗?',
    es: '¿Alguien conoce un buen restaurante cerca del campus?',
    pt: 'Alguém conhece um bom restaurante perto do campus?',
  );
  static const football = FixtureText(
    AppLanguage.fr,
    en: 'We are looking for two players for Saturday’s football match.',
    fr: 'Nous cherchons deux joueurs pour le match de football de samedi.',
    ar: 'نبحث عن لاعبَين لمباراة كرة القدم يوم السبت.',
    zh: '我们正在为周六的足球比赛找两名球员。',
    es: 'Buscamos dos jugadores para el partido de fútbol del sábado.',
    pt: 'Procuramos dois jogadores para a partida de futebol de sábado.',
  );
  static const library = FixtureText(
    AppLanguage.ar,
    en: 'Is the library open until 10 pm during exams?',
    fr: 'La bibliothèque est-elle ouverte jusqu’à 22 h pendant les examens ?',
    ar: 'هل تبقى المكتبة مفتوحة حتى الساعة 10 مساءً خلال فترة الامتحانات؟',
    zh: '考试期间图书馆开放到晚上10点吗?',
    es: '¿La biblioteca está abierta hasta las 22:00 durante los exámenes?',
    pt: 'A biblioteca fica aberta até as 22h durante as provas?',
  );
  static const exchange = FixtureText(
    AppLanguage.zh,
    en: 'I would like to find a language partner. I can teach you Chinese!',
    fr: 'Je cherche un partenaire linguistique. Je peux vous apprendre le chinois !',
    ar: 'أبحث عن شريك لتبادل اللغات. يمكنني أن أعلّمك الصينية!',
    zh: '想找一个语言伙伴,我可以教你中文!',
    es: 'Busco un compañero de idiomas. ¡Puedo enseñarte chino!',
    pt: 'Procuro um parceiro de idiomas. Posso ensinar chinês para você!',
  );
  static const music = FixtureText(
    AppLanguage.es,
    en: 'Tonight there is live music by the lake at 7.',
    fr: 'Ce soir, il y a de la musique live au bord du lac à 19 h.',
    ar: 'الليلة موسيقى حية بجانب البحيرة في الساعة السابعة.',
    zh: '今晚7点湖边有现场音乐。',
    es: 'Esta noche hay música en vivo junto al lago a las 7.',
    pt: 'Hoje à noite tem música ao vivo à beira do lago às 7.',
  );
  static const bicycle = FixtureText(
    AppLanguage.pt,
    en: 'Someone left a blue bicycle in front of building 3.',
    fr: 'Quelqu’un a laissé un vélo bleu devant le bâtiment 3.',
    ar: 'ترك أحدهم دراجة زرقاء أمام المبنى 3.',
    zh: '有人把一辆蓝色自行车落在了3号楼前。',
    es: 'Alguien dejó una bicicleta azul delante del edificio 3.',
    pt: 'Alguém deixou uma bicicleta azul em frente ao prédio 3.',
  );
  static const noodles = FixtureText(
    AppLanguage.zh,
    en: 'The noodle shop at the south gate is great.',
    fr: 'Le restaurant de nouilles à la porte sud est excellent.',
    ar: 'مطعم النودلز عند البوابة الجنوبية رائع.',
    zh: '南门的面馆很好吃。',
    es: 'El local de fideos de la puerta sur es muy bueno.',
    pt: 'A casa de macarrão no portão sul é ótima.',
  );
  static const thanks = FixtureText(
    AppLanguage.en,
    en: 'Thank you, I will try it tomorrow.',
    fr: 'Merci, je l’essaierai demain.',
    ar: 'شكرًا لك، سأجربه غدًا.',
    zh: '谢谢,我明天去试试。',
    es: 'Gracias, lo probaré mañana.',
    pt: 'Obrigado, vou experimentar amanhã.',
  );
  static const homesick = FixtureText(
    AppLanguage.fr,
    en: 'It is my first semester and I feel a bit alone. Is that normal?',
    fr: 'C’est mon premier semestre et je me sens un peu seul. Est-ce normal ?',
    ar: 'هذا فصلي الدراسي الأول وأشعر ببعض الوحدة. هل هذا طبيعي؟',
    zh: '这是我的第一个学期,我觉得有点孤单。这正常吗?',
    es: 'Es mi primer semestre y me siento un poco solo. ¿Es normal?',
    pt: 'É meu primeiro semestre e me sinto um pouco sozinho. Isso é normal?',
  );
  static const normal = FixtureText(
    AppLanguage.ar,
    en: 'Completely normal. It gets better after the first month.',
    fr: 'Tout à fait normal. Ça va mieux après le premier mois.',
    ar: 'طبيعي تمامًا. يتحسن الأمر بعد الشهر الأول.',
    zh: '完全正常。第一个月过后就会好起来。',
    es: 'Completamente normal. Mejora después del primer mes.',
    pt: 'Completamente normal. Melhora depois do primeiro mês.',
  );
  static const study = FixtureText(
    AppLanguage.pt,
    en: 'Hi! Do you want to study together this week?',
    fr: 'Salut ! Tu veux qu’on étudie ensemble cette semaine ?',
    ar: 'مرحبًا! هل تريد أن ندرس معًا هذا الأسبوع؟',
    zh: '你好!这周想一起学习吗?',
    es: '¡Hola! ¿Quieres estudiar juntos esta semana?',
    pt: 'Oi! Você quer estudar junto esta semana?',
  );
  static const biography = FixtureText(
    AppLanguage.es,
    en: 'Computer science student. I like football and photography.',
    fr: 'Étudiant en informatique. J’aime le football et la photographie.',
    ar: 'طالب علوم حاسوب. أحب كرة القدم والتصوير.',
    zh: '计算机科学专业学生,喜欢足球和摄影。',
    es: 'Estudiante de informática. Me gustan el fútbol y la fotografía.',
    pt: 'Estudante de ciência da computação. Gosto de futebol e fotografia.',
  );

  static const all = [
    restaurant, football, library, exchange, music, bicycle, //
    noodles, thanks, homesick, normal, study, biography,
  ];
}
