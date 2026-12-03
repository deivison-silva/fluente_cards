import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:flutter/material.dart';

/// What to tell the user about each [VoiceStatus], and how to fix it.
abstract final class VoiceHelp {
  static String title(VoiceStatus status) => switch (status) {
    VoiceStatus.ready => 'Voz em inglês pronta',
    VoiceStatus.needsDownload => 'Voz em inglês não instalada',
    VoiceStatus.noEngine => 'Celular sem leitor de voz',
    VoiceStatus.unknown => 'Não deu pra checar a voz',
  };

  static String detail(VoiceStatus status) => switch (status) {
    VoiceStatus.ready => 'Funciona offline.',
    VoiceStatus.needsDownload =>
      'Baixe o pacote de inglês (uma vez só, depois funciona offline).',
    VoiceStatus.noEngine =>
      'Instale o "Serviços de fala do Google", gratuito e offline.',
    VoiceStatus.unknown =>
      'Confira nas configurações de texto para voz se há inglês instalado.',
  };

  static String action(VoiceStatus status) => switch (status) {
    VoiceStatus.ready => 'Configurar voz',
    VoiceStatus.needsDownload => 'Baixar voz em inglês',
    VoiceStatus.noEngine => 'Instalar leitor de voz',
    VoiceStatus.unknown => 'Abrir configurações',
  };

  static const String reviewWarning = 'Seu celular está sem voz em inglês.';

  /// Opens the fix for [status]; when the phone refuses every screen, says
  /// where to go by hand instead.
  static Future<void> openSetup(
    ScaffoldMessengerState? messenger,
    CardSpeaker speaker,
    VoiceStatus status,
  ) async {
    final opened = await speaker.openVoiceSetup(status);
    if (opened || messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Não consegui abrir sozinho. Abra Configurações e procure por '
            '"Texto para voz".',
          ),
          duration: Duration(seconds: 6),
        ),
      );
  }
}
