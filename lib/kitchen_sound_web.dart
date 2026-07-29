import 'package:web/web.dart' as web;

web.AudioContext? _audioContext;

/// Debe ejecutarse durante una interacción del usuario para que Chrome móvil
/// permita reproducir posteriormente las alertas automáticas.
void prepareKitchenAlert() {
  final context = _audioContext ??= web.AudioContext();
  context.resume();
}

/// Genera una campanita breve sin descargar archivos de audio.
void playKitchenAlert() {
  final context = _audioContext ??= web.AudioContext();
  context.resume();
  final now = context.currentTime;

  for (final note in <(double, double)>[(880, 0), (1320, 0.16)]) {
    final oscillator = context.createOscillator();
    final gain = context.createGain();
    final start = now + note.$2;
    oscillator.frequency.setValueAtTime(note.$1, start);
    gain.gain.setValueAtTime(0.0001, start);
    gain.gain.exponentialRampToValueAtTime(0.20, start + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.55);
    oscillator.connect(gain);
    gain.connect(context.destination);
    oscillator.start(start);
    oscillator.stop(start + 0.56);
  }
}
