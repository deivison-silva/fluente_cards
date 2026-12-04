import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/links/app_links.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLinks implements AppLinks {
  _FakeLinks({this.works = true});

  final bool works;
  final List<String> urls = [];
  final List<(String, String?)> emails = [];

  @override
  Future<bool> openUrl(String url) async {
    urls.add(url);
    return works;
  }

  @override
  Future<bool> sendEmail(String to, {String? subject}) async {
    emails.add((to, subject));
    return works;
  }

  @override
  Future<String?> appVersion() async => '1.8.0';
}

void main() {
  final fixedNow = DateTime(2026, 12, 4, 10);

  Future<void> openAbout(WidgetTester tester, AppLinks links) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        ),
        clock: () => fixedNow,
        links: links,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Licenças'), 300);
    await tester.pumpAndSettle();
  }

  testWidgets('the privacy policy opens in the browser', (tester) async {
    final links = _FakeLinks();
    await openAbout(tester, links);

    await tester.tap(find.text('Política de privacidade'));
    await tester.pumpAndSettle();
    expect(links.urls, [AppInfo.privacyPolicyUrl]);
  });

  testWidgets('without a browser, the address is shown', (tester) async {
    await openAbout(tester, _FakeLinks(works: false));

    await tester.tap(find.text('Política de privacidade'));
    await tester.pumpAndSettle();
    expect(
      find.text('Abra no navegador: ${AppInfo.privacyPolicyUrl}'),
      findsOneWidget,
    );
  });

  testWidgets('contact e-mail carries the version in the subject', (
    tester,
  ) async {
    final links = _FakeLinks();
    await openAbout(tester, links);

    expect(find.textContaining('Versão 1.8.0.'), findsOneWidget);
    await tester.tap(find.text('Fale comigo'));
    await tester.pumpAndSettle();
    expect(links.emails, [(AppInfo.contactEmail, 'Fluent Cards 1.8.0')]);
  });

  testWidgets('without an e-mail app, the address is copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openAbout(tester, _FakeLinks(works: false));

    await tester.tap(find.text('Fale comigo'));
    await tester.pumpAndSettle();
    expect(copied, AppInfo.contactEmail);
    expect(
      find.text('E-mail copiado: ${AppInfo.contactEmail}'),
      findsOneWidget,
    );
  });
}
