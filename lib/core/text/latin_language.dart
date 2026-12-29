import '../localization/app_language.dart';
import 'text_language.dart';

/// Frequent short words. Words shared by two languages count for both, so only
/// the words that tell them apart decide.
final _words = {
  AppLanguage.en:
      'the a an and or is are am was were be been i you he she we they it my '
              'your his her our their this that these those of to in on at for '
              'with from by as if not no yes do does did have has had can could '
              'will would should what when where who why how there here anyone '
              'someone everyone any some all more very just so but about up out '
              'me us them please thanks thank hello hi hey good morning night '
              'today tomorrow tonight see get go want need know help sorry ok '
              'okay new free near let lets got its dont im'
          .split(' '),
  AppLanguage.fr:
      'le la les un une des et ou est sont suis es était être je tu il elle on '
              'nous vous ils elles mon ma mes ton ta tes son sa ses notre votre '
              'ce cette ces de du au aux en dans sur pour avec sans par pas ne '
              'non oui que qui quoi quand où comment pourquoi quelqu qu ai as a '
              'avez avons ont peux peut pouvez veux veut voulez plus très mais '
              'donc si bonjour salut bonsoir merci bien bon bonne aujourd hui '
              'demain soir matin moi toi lui leur ça cela d l j c n s m t y tout '
              'tous toute monde fait faire voir aller besoin désolé chez'
          .split(' '),
  AppLanguage.es:
      'el la los las un una unos unas y o es son soy eres está están estoy ser '
              'yo tú él ella nosotros ustedes ellos mi mis tu tus su sus este '
              'esta estos estas eso esto de del al en con por para sin no sí que '
              'qué quién cuándo dónde cómo como cuando donde hay he ha han tengo '
              'tiene tienes puedo puede puedes quiero quiere quieres más muy pero '
              'si hola gracias bueno buena buenos buenas días tardes noches hoy '
              'mañana alguien todos todo me te le lo nos aquí favor bien ayuda '
              'necesito cerca vamos amigo amigos a mucho mucha muchos muchas'
          .split(' '),
  AppLanguage.pt:
      'o a os as um uma uns umas e ou é são sou está estão estou ser eu tu ele '
              'ela nós vocês você eles meu minha meus minhas teu seu sua seus '
              'suas este esta isso isto de do da dos das no na nos nas ao em com '
              'por para sem não sim que quem quando onde como tem tenho têm '
              'posso pode quero quer mais muito mas se olá oi obrigado obrigada '
              'bom boa dia tarde noite hoje amanhã alguém todos tudo me te lhe '
              'aqui favor bem ajuda ajudar preciso perto vamos amigo amigos até '
              'muita muitos muitas pessoal'
          .split(' '),
}.map((language, words) => MapEntry(language, words.toSet()));

/// Letters that only some of the four languages use.
final _letters = {
  AppLanguage.fr: RegExp('[èêëîïûùœæ]'),
  AppLanguage.es: RegExp('[ñ¿¡]'),
  AppLanguage.pt: RegExp('[ãõ]'),
};

final _word = RegExp(r'\p{L}+', unicode: true);

/// Best guess among all six languages, without a network request. Null when
/// the text gives no evidence, or equally good evidence for two languages.
AppLanguage? detectLanguage(String text) {
  if (detectByScript(text) case final language?) return language;
  final lower = text.toLowerCase();
  final words = [for (final m in _word.allMatches(lower)) m[0]!];
  final scores = {
    for (final MapEntry(key: language, value: known) in _words.entries)
      language:
          words.where(known.contains).length +
          2 * (_letters[language]?.allMatches(lower).length ?? 0),
  };
  final ranked = scores.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  if (ranked[0].value == ranked[1].value) return null;
  return ranked[0].key;
}
