import 'package:campus_connect/backend/on_device/on_device_translation.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/text/latin_language.dart';
import 'package:campus_connect/features/translation/models/translation.dart';
import 'package:campus_connect/shared/models/content.dart';
import 'package:flutter_test/flutter_test.dart';

TranslationRequest request(
  String text,
  AppLanguage target, [
  AppLanguage? source,
]) => TranslationRequest(
  const ContentRef(ContentType.message, 'm1'),
  target,
  text: text,
  source: source,
);

void main() {
  test('recognises the language of ordinary student posts', () {
    const samples = {
      AppLanguage.en: [
        'Does anyone know a good restaurant near campus?',
        'Hello everyone!',
        'Selling my bike, 200 yuan',
        'thanks',
        'Library tonight?',
      ],
      AppLanguage.fr: [
        'Quelqu’un veut réviser à la bibliothèque ce soir ?',
        'Bonjour tout le monde',
        'Merci beaucoup',
        'Où est la cantine ?',
        'Je vends mon vélo, 200 yuans',
      ],
      AppLanguage.es: [
        '¿Alguien vende una bicicleta usada?',
        'Hola a todos',
        'Muchas gracias',
        'Donde está la biblioteca',
        'Necesito ayuda con la tarea de mañana',
      ],
      AppLanguage.pt: [
        'Oi! Você pode me ajudar com a lição de casa amanhã?',
        'Olá pessoal',
        'Muito obrigado',
        'Onde fica a biblioteca?',
        'Alguém quer jogar futebol hoje?',
      ],
      AppLanguage.ar: ['هل يعرف أحد مطعماً جيداً؟'],
      AppLanguage.zh: ['明天下午三点在图书馆门口见面'],
    };
    for (final MapEntry(key: language, value: texts) in samples.entries) {
      for (final text in texts) {
        expect(detectLanguage(text), language, reason: text);
      }
    }
  });

  test('admits when it cannot tell', () {
    expect(detectLanguage('USX 2027'), isNull);
    expect(detectLanguage('👍👍'), isNull);
  });

  test('uses the known language, else the detected one', () async {
    final calls = <(String, String)>[];
    final provider = OnDeviceTranslationProvider((text, from, to) async {
      calls.add((from, to));
      return 'ok';
    });
    final result = await provider.translate(
      request('Bonjour tout le monde', AppLanguage.zh),
    );
    expect(result.source, AppLanguage.fr);
    expect(result.engine, OnDeviceTranslationProvider.engine);
    await provider.translate(request('OK', AppLanguage.ar, AppLanguage.pt));
    expect(calls, [('fr', 'zh'), ('pt', 'ar')]);
  });

  test('does not start the engine for the reader’s own language', () async {
    final provider = OnDeviceTranslationProvider(
      (_, _, _) => fail('the engine was started'),
    );
    final result = await provider.translate(
      request('Hello everyone, how are you?', AppLanguage.en),
    );
    expect(result.alreadyInTarget, isTrue);
  });

  test('engine problems become an ordinary translation failure', () async {
    final failure = throwsA(
      isA<AppFailure>().having(
        (f) => f.code,
        'code',
        FailureCode.translationUnavailable,
      ),
    );
    Future<Translation> run(RunTranslator engine) =>
        OnDeviceTranslationProvider(engine)
            .translate(request('Hello everyone', AppLanguage.fr));
    await expectLater(run((_, _, _) async => throw 'no network'), failure);
    await expectLater(run((_, _, _) async => '  '), failure);
    await expectLater(
      OnDeviceTranslationProvider((_, _, _) async => 'x')
          .translate(request('USX 2027', AppLanguage.fr)),
      failure,
    );
  });
}
