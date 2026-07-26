import 'package:flutter/services.dart';

/// En web el navegador decide si permite el sonido; este aviso breve también
/// respeta el modo silencioso del teléfono.
void playKitchenAlert() {
  SystemSound.play(SystemSoundType.alert);
}
