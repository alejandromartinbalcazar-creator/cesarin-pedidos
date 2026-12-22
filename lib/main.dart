import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'catalog.dart';
import 'design_system.dart';
import 'firebase_options.dart';
import 'reload_stub.dart' if (dart.library.html) 'reload_web.dart';
import 'kitchen_sound_stub.dart'
    if (dart.library.html) 'kitchen_sound_web.dart';
import 'open_url_stub.dart' if (dart.library.html) 'open_url_web.dart';
import 'pdf_download_stub.dart' if (dart.library.html) 'pdf_download_web.dart';

final soles =
    NumberFormat.currency(locale: 'es_PE', symbol: 'S/ ', decimalDigits: 2);
final dateTimeFormat = DateFormat('dd/MM · HH:mm', 'es_PE');
final appTextScale = ValueNotifier<double>(1.15);
final profilePhotoRefresh =
    ValueNotifier<int>(DateTime.now().millisecondsSinceEpoch);
const appVersion = 'v0.9.10 · 08 ago 2026';
const avatarOptions = ['🧔', '👨', '👨‍🍳', '👨‍💼', '👨‍🎓', '👩', '👩‍🍳'];

const versionNotes = <VersionNote>[
  VersionNote(
    version: 'v0.9.10',
    date: '08 ago 2026',
    changes: [
      'Los pedidos programados ahora se presentan como Recordatorio de pedido, con acceso visible desde el inicio.',
      'El recordatorio pide definir fecha y hora antes de poder guardarse.',
    ],
  ),
  VersionNote(
    version: 'v0.9.9',
    date: '08 ago 2026',
    changes: [
      'Gerencia ahora se organiza por Operación, Administración y Análisis.',
      'Se agregó el registro exclusivo de demanda no atendida para planificar mejor la producción.',
    ],
  ),
  VersionNote(
    version: 'v0.9.8',
    date: '07 ago 2026',
    changes: [
      'Gerencia puede modificar precios, nombres, categorías y descripciones del catálogo.',
      'Los productos se desactivan sin borrar las ventas ni las métricas históricas.',
    ],
  ),
  VersionNote(
    version: 'v0.9.7',
    date: '29 jul 2026',
    changes: [
      'Se agregó historial de correcciones: quién editó, cuándo y qué productos cambió.',
      'Gerencia ahora revisa el detalle completo y confirma antes de eliminar un pedido.',
    ],
  ),
  VersionNote(
    version: 'v0.9.6',
    date: '28 jul 2026',
    changes: [
      'El cobro en efectivo registra monto recibido y vuelto entregado.',
      'El detalle conserva el registro de un cobro previo si Gerencia reabre el pedido.',
      'El acceso directo de la app se identifica como App Cesarín.',
    ],
  ),
  VersionNote(
    version: 'v0.9.5',
    date: '28 jul 2026',
    changes: [
      'El mapa de calor muestra días sin ventas en blanco y permite cambiar de año.',
    ],
  ),
  VersionNote(
    version: 'v0.9.4',
    date: '28 jul 2026',
    changes: [
      'Se mejoraron los íconos visuales de las categorías de productos.',
    ],
  ),
  VersionNote(
    version: 'v0.9.3',
    date: '28 jul 2026',
    changes: [
      'Los tamales de chancho y pollo pasaron a costar S/ 6.00.',
      'Cocina recibió mejoras para las alertas de nuevos pedidos.',
    ],
  ),
  VersionNote(
    version: 'v0.9.2',
    date: '27 jul 2026',
    changes: [
      'El botón Atrás de Android vuelve a categorías sin perder el pedido en curso.',
    ],
  ),
  VersionNote(
    version: 'v0.9.1',
    date: '27 jul 2026',
    changes: [
      'El menú de productos se organizó en categorías visuales y búsqueda inteligente.',
    ],
  ),
  VersionNote(
    version: 'v0.9.0',
    date: '27 jul 2026',
    changes: [
      'Se agregó Porción de chicharrón y filtros para ordenar los pedidos.',
      'Se mejoró el acceso directo a las vistas según los roles del usuario.',
    ],
  ),
];

class VersionNote {
  const VersionNote(
      {required this.version, required this.date, required this.changes});

  final String version;
  final String date;
  final List<String> changes;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_PE');
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  ErrorWidget.builder = (details) => Material(
      child: Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                  'Ocurrió un error.\n${details.exceptionAsString()}\n$appVersion',
                  textAlign: TextAlign.center))));
  runApp(const CesarinApp());
}

const bootstrapManagerEmail = 'alejandromartinbalcazar@gmail.com';
const sheetsUrl =
    'https://docs.google.com/spreadsheets/d/1asP1lHkTWa24-RdbUDogZa82-qvco9A091DVP2p1AZ4/edit?gid=0#gid=0';

String cacheBustedPhotoUrl(String photoUrl, int refresh) {
  final uri = Uri.tryParse(photoUrl);
  if (uri == null) return photoUrl;
  return uri.replace(
    queryParameters: {...uri.queryParameters, 'cesarin_refresh': '$refresh'},
  ).toString();
}

Future<void> syncGoogleProfile(
  User account, {
  bool reload = true,
  String? providerName,
  String? providerPhotoUrl,
}) async {
  if (reload) await account.reload();
  final freshAccount = FirebaseAuth.instance.currentUser ?? account;
  final reference =
      FirebaseFirestore.instance.collection('users').doc(freshAccount.uid);
  final snapshot = await reference.get();
  if (!snapshot.exists) return;

  final current = snapshot.data()!;
  final name = providerName?.trim().isNotEmpty == true
      ? providerName!.trim()
      : freshAccount.displayName?.trim();
  final photoUrl = providerPhotoUrl?.trim().isNotEmpty == true
      ? providerPhotoUrl!.trim()
      : freshAccount.photoURL?.trim();
  final email = freshAccount.email?.trim().toLowerCase();
  final changes = <String, dynamic>{};

  if (name != null && name.isNotEmpty && current['name'] != name) {
    changes['name'] = name;
  }
  if (photoUrl != null &&
      photoUrl.isNotEmpty &&
      current['photoUrl'] != photoUrl) {
    changes['photoUrl'] = photoUrl;
  }
  if (email != null && email.isNotEmpty && current['email'] != email) {
    changes['email'] = email;
  }
  if (changes.isNotEmpty) {
    changes['profileSyncedAt'] = FieldValue.serverTimestamp();
    await reference.update(changes);
  }
  profilePhotoRefresh.value = DateTime.now().millisecondsSinceEpoch;
}

class LinkTarget {
  static const blank = '_blank';
}

Widget Link(
    {required Uri uri,
    Object? target,
    required Widget Function(BuildContext, VoidCallback?) builder}) {
  final followLink = () {
    openExternalUrl(uri.toString());
  };
  return Builder(builder: (context) => builder(context, followLink));
}

void showVersionHistory(BuildContext context) {
  showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
            title: const Text('Historial de versiones'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Conoce las mejoras que se han incorporado a App Cesarín.'),
                    const SizedBox(height: 12),
                    for (final note in versionNotes) ...[
                      Text('${note.version} · ${note.date}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      for (final change in note.changes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 5),
                                child: Icon(Icons.circle, size: 6),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(change)),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Cerrar')),
            ],
          ));
}

class VersionMonitor extends StatefulWidget {
  const VersionMonitor({super.key, required this.child});
  final Widget child;
  @override
  State<VersionMonitor> createState() => _VersionMonitorState();
}

class _VersionMonitorState extends State<VersionMonitor> {
  Timer? timer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      versionSubscription;
  bool showing = false;
  @override
  void initState() {
    super.initState();
    checkVersion();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => checkVersion());
    versionSubscription = FirebaseFirestore.instance
        .collection('appConfig')
        .doc('version')
        .snapshots()
        .listen((snapshot) {
      final remote = snapshot.data()?['version']?.toString();
      if (remote != null) showUpdate(remote);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    versionSubscription?.cancel();
    super.dispose();
  }

  Future<void> checkVersion() async {
    try {
      final uri = Uri.base.resolve(
          'version.json?check=${DateTime.now().millisecondsSinceEpoch}');
      final response = await http.get(uri);
      final remote = RegExp(r'"version"\s*:\s*"([^"]+)"')
          .firstMatch(response.body)
          ?.group(1);
      if (remote != null) showUpdate(remote);
    } catch (_) {}
  }

  Future<void> showUpdate(String remote) async {
    if (!mounted || showing || !isNewerVersion(remote, appVersion)) return;
    showing = true;
    final update = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => AlertDialog(
                title: const Text('Hay una nueva versión disponible'),
                content: Text(
                    'Estás usando $appVersion. La versión $remote ya está lista.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Más tarde')),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Actualizar'))
                ]));
    showing = false;
    if (update == true) reloadApp();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

bool isNewerVersion(String remote, String local) {
  List<int>? parse(String value) {
    final match = RegExp(r'v?(\d+)\.(\d+)\.(\d+)').firstMatch(value);
    if (match == null) return null;
    return [
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!)
    ];
  }

  final remoteParts = parse(remote);
  final localParts = parse(local);
  if (remoteParts == null || localParts == null) return remote != local;
  for (var index = 0; index < remoteParts.length; index++) {
    if (remoteParts[index] != localParts[index])
      return remoteParts[index] > localParts[index];
  }
  return false;
}

class AppUser {
  const AppUser(
      {required this.uid,
      required this.name,
      required this.roles,
      this.activeRole,
      this.photoUrl,
      this.defaultRole});
  final String uid;
  final String name;
  final List<String> roles;
  final String? activeRole;
  final String? photoUrl;
  final String? defaultRole;
  String get role => activeRole ?? roles.first;
  AppUser forRole(String value) => AppUser(
      uid: uid,
      name: name,
      roles: roles,
      activeRole: value,
      photoUrl: photoUrl,
      defaultRole: defaultRole);
  String get avatar => '👤';
}

class CesarinApp extends StatelessWidget {
  const CesarinApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Cesarín Pedidos',
        debugShowCheckedModeBanner: false,
        locale: const Locale('es', 'PE'),
        supportedLocales: const [Locale('es', 'PE'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildCesarinTheme(),
        builder: (context, child) => ValueListenableBuilder<double>(
            valueListenable: appTextScale,
            builder: (context, modeScale, _) {
              final media = MediaQuery.of(context);
              final systemScale = media.textScaler.scale(16) / 16;
              return MediaQuery(
                  data: media.copyWith(
                      textScaler: TextScaler.linear(systemScale * modeScale)),
                  child: child!);
            }),
        home: const AuthGate(),
      );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.userChanges(),
        builder: (context, auth) {
          if (!auth.hasData) return const GoogleSignInScreen();
          final account = auth.data!;
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(account.uid)
                .snapshots(),
            builder: (context, profile) {
              if (!profile.hasData)
                return const Scaffold(
                    body: Center(child: CircularProgressIndicator()));
              if (!profile.data!.exists)
                return RoleRequestScreen(account: account);
              final data = profile.data!.data()!;
              if (data['status'] != 'approved')
                return PendingScreen(data: data);
              final desiredScale =
                  data['fontSizeMode'] == 'normal' ? 1.0 : 1.15;
              if (appTextScale.value != desiredScale)
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  appTextScale.value = desiredScale;
                });
              final rawRoles =
                  data['roles'] as List? ?? [data['role'] ?? 'waiter'];
              final user = AppUser(
                  uid: account.uid,
                  name: data['name']?.toString() ??
                      account.displayName ??
                      'Usuario',
                  roles: rawRoles.map((x) => x.toString()).toList(),
                  photoUrl: data['photoUrl']?.toString(),
                  defaultRole: data['defaultRole']?.toString());
              return GoogleProfileSync(
                account: account,
                child: VersionMonitor(child: RoleHub(user: user)),
              );
            },
          );
        },
      );
}

class GoogleProfileSync extends StatefulWidget {
  const GoogleProfileSync({
    super.key,
    required this.account,
    required this.child,
  });
  final User account;
  final Widget child;

  @override
  State<GoogleProfileSync> createState() => _GoogleProfileSyncState();
}

class _GoogleProfileSyncState extends State<GoogleProfileSync> {
  @override
  void initState() {
    super.initState();
    unawaited(_sync());
  }

  @override
  void didUpdateWidget(covariant GoogleProfileSync oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.uid != widget.account.uid) {
      unawaited(_sync());
    }
  }

  Future<void> _sync() async {
    try {
      await syncGoogleProfile(widget.account);
    } catch (_) {
      // La sesión sigue siendo utilizable si Google no responde temporalmente.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/*
class GoogleSignInScreen extends StatefulWidget { const GoogleSignInScreen({super.key}); @override State<GoogleSignInScreen> createState() => _GoogleSignInScreenState(); }
class _GoogleSignInScreenState extends State<GoogleSignInScreen> {
  bool loading = false;
  Future<void> signIn() async {
    setState(() => loading = true);
    try { await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider()); }
    catch (e) { if (mounted) snack(context, 'No se pudo ingresar con Google: $e'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(body: Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Spacer(), const Icon(Icons.restaurant, size: 78), const SizedBox(height: 16), Text('Cesarín Pedidos', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium), const SizedBox(height: 8), const Text('Ingresa con tu cuenta de Google para registrar tu identidad y foto.', textAlign: TextAlign.center), const SizedBox(height: 28), FilledButton.icon(onPressed: loading ? null : signIn, icon: const Icon(Icons.login), label: Text(loading ? 'Ingresando...' : 'Ingresar con Google')), const Spacer(), const Text(appVersion, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54))])) ;
}

class RoleRequestScreen extends StatefulWidget { const RoleRequestScreen({super.key, required this.account}); final User account; @override State<RoleRequestScreen> createState() => _RoleRequestScreenState(); }
class _RoleRequestScreenState extends State<RoleRequestScreen> {
  String role = 'waiter'; bool saving = false;
  Future<void> requestAccess() async {
    setState(() => saving = true);
    final email = widget.account.email?.toLowerCase();
    final isBootstrap = email == bootstrapManagerEmail;
    try { await FirebaseFirestore.instance.collection('users').doc(widget.account.uid).set({'name': widget.account.displayName ?? email ?? 'Usuario', 'email': email, 'photoUrl': widget.account.photoURL, 'requestedRole': isBootstrap ? 'manager' : role, 'role': isBootstrap ? 'manager' : null, 'status': isBootstrap ? 'approved' : 'pending', 'createdAt': FieldValue.serverTimestamp(), 'updatedAt': FieldValue.serverTimestamp()}); }
    catch (e) { if (mounted) snack(context, 'No se pudo enviar la solicitud: $e'); }
    finally { if (mounted) setState(() => saving = false); }
  }
  @override Widget build(BuildContext context) { final manager = widget.account.email?.toLowerCase() == bootstrapManagerEmail; return Scaffold(appBar: AppBar(actions: [IconButton(onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout))]), body: Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Spacer(), ProfileAvatar(photoUrl: widget.account.photoURL, radius: 38), const SizedBox(height: 14), Text('Hola, ${widget.account.displayName ?? 'usuario'}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 10), Text(manager ? 'Esta cuenta será configurada como Gerencia inicial.' : 'Solicita el rol con el que trabajarás. Gerencia deberá aprobarlo antes de ingresar.', textAlign: TextAlign.center), if (!manager) ...[const SizedBox(height: 20), SegmentedButton<String>(segments: const [ButtonSegment(value: 'waiter', label: Text('Mesero')), ButtonSegment(value: 'kitchen', label: Text('Cocina')), ButtonSegment(value: 'manager', label: Text('Gerencia'))], selected: {role}, onSelectionChanged: (v) => setState(() => role = v.first))], const SizedBox(height: 22), FilledButton(onPressed: saving ? null : requestAccess, child: Text(saving ? 'Enviando...' : manager ? 'Configurar Gerencia' : 'Solicitar aprobación')), const Spacer()])); }
}

class PendingScreen extends StatelessWidget { const PendingScreen({super.key, required this.data}); final Map<String, dynamic> data; @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(), body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [ProfileAvatar(photoUrl: data['photoUrl']?.toString(), radius: 38), const SizedBox(height: 16), Text('Solicitud enviada', style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 8), Text('Tu solicitud para ${roleLabel(data['requestedRole'])} está pendiente de aprobación por Gerencia.', textAlign: TextAlign.center), const SizedBox(height: 18), const CircularProgressIndicator()]))) ; }
class ProfileAvatar extends StatelessWidget { const ProfileAvatar({super.key, this.photoUrl, this.radius = 16}); final String? photoUrl; final double radius; @override Widget build(BuildContext context) => CircleAvatar(radius: radius, backgroundImage: photoUrl != null && photoUrl!.isNotEmpty ? NetworkImage(photoUrl!) : null, child: photoUrl == null || photoUrl!.isEmpty ? Icon(Icons.person, size: radius) : null); }
class UserTitle extends StatelessWidget { const UserTitle({super.key, required this.user, required this.label}); final AppUser user; final String label; @override Widget build(BuildContext context) => Row(children: [ProfileAvatar(photoUrl: user.photoUrl, radius: 15), const SizedBox(width: 8), Expanded(child: Text('$label: ${user.name}', overflow: TextOverflow.ellipsis))]); }
String roleLabel(dynamic role) => switch (role) { 'kitchen' => 'Cocina', 'manager' => 'Gerencia', _ => 'Mesero' };

class AccessScreen extends StatefulWidget { const AccessScreen({super.key}); @override State<AccessScreen> createState() => _AccessScreenState(); }
class _AccessScreenState extends State<AccessScreen> {
  final name = TextEditingController(); String role = 'waiter'; String avatar = avatarOptions.first; bool entering = false;
  @override void dispose() { name.dispose(); super.dispose(); }
  Future<void> enter() async {
    final value = name.text.trim(); if (value.isEmpty) { snack(context, 'Elige o escribe un nombre.'); return; }
    setState(() => entering = true);
    final key = safeKey(value);
    await FirebaseFirestore.instance.collection('staffNames').doc(key).set({'name': value, 'avatar': avatar, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    if (!mounted) return; setState(() => entering = false); final user = AppUser(uid: 'legacy', name: value, role: role);
    Navigator.push(context, MaterialPageRoute(builder: (_) => role == 'waiter' ? WaiterHome(user: user) : role == 'kitchen' ? KitchenHome(user: user) : ManagerHome(user: user)));
  }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Cesarín Pedidos')), body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance.collection('staffNames').orderBy('name').snapshots(),
    builder: (context, snapshot) { final people = snapshot.data?.docs.map((d) => d.data()).toList() ?? []; return Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Spacer(), const Icon(Icons.restaurant, size: 70), const SizedBox(height: 18), Text('¿Quién está ingresando?', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center), const SizedBox(height: 16),
      DropdownButtonFormField<String>(hint: const Text('Elegir persona registrada'), items: people.map((p) => DropdownMenuItem(value: p['name'].toString(), child: Text('${p['avatar'] ?? '👤'}  ${p['name']}'))).toList(), onChanged: (value) { final person = people.firstWhere((p) => p['name'] == value); setState(() { name.text = value ?? ''; avatar = (person['avatar'] ?? avatarOptions.first).toString(); }); }),
      const SizedBox(height: 10), TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'O escribe un nombre nuevo')),
      const SizedBox(height: 12), Text('Elige un avatar', style: Theme.of(context).textTheme.labelLarge), Wrap(spacing: 7, runSpacing: 7, children: avatarOptions.map((item) => ChoiceChip(label: Text(item, style: const TextStyle(fontSize: 22)), selected: avatar == item, onSelected: (_) => setState(() => avatar = item))).toList()),
      const SizedBox(height: 14), SegmentedButton<String>(segments: const [ButtonSegment(value: 'waiter', label: Text('Mesero')), ButtonSegment(value: 'kitchen', label: Text('Cocina')), ButtonSegment(value: 'manager', label: Text('Gerencia'))], selected: {role}, onSelectionChanged: (v) => setState(() => role = v.first)),
      const SizedBox(height: 14), FilledButton(onPressed: entering ? null : enter, child: Text(entering ? 'Ingresando...' : 'Ingresar')), const Spacer(), const Text('Cesarín Pedidos · $appVersion', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
    ]));
    },
  ));
}

*/

class GoogleSignInScreen extends StatefulWidget {
  const GoogleSignInScreen({super.key});
  @override
  State<GoogleSignInScreen> createState() => _GoogleSignInScreenState();
}

class _GoogleSignInScreenState extends State<GoogleSignInScreen> {
  bool loading = false;
  Future<void> signIn() async {
    setState(() => loading = true);
    try {
      await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
    } catch (e) {
      if (mounted) snack(context, 'No se pudo ingresar con Google: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(CesarinSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Center(
                      child: Container(
                        width: 92,
                        height: 92,
                        decoration: const BoxDecoration(
                          color: CesarinColors.gold,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.restaurant,
                          size: 50,
                          color: CesarinColors.espresso,
                        ),
                      ),
                    ),
                    const SizedBox(height: CesarinSpacing.lg),
                    Text(
                      'Cesarín Pedidos',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: CesarinSpacing.xs),
                    const Text(
                      'Ingresa con tu cuenta de Google para registrar tu identidad y foto.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: CesarinSpacing.lg),
                    FilledButton.icon(
                      onPressed: loading ? null : signIn,
                      icon: const Icon(Icons.login),
                      label: Text(
                        loading ? 'Ingresando...' : 'Ingresar con Google',
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      appVersion,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class RoleRequestScreen extends StatefulWidget {
  const RoleRequestScreen({super.key, required this.account});
  final User account;
  @override
  State<RoleRequestScreen> createState() => _RoleRequestScreenState();
}

class _RoleRequestScreenState extends State<RoleRequestScreen> {
  String role = 'waiter';
  bool saving = false;
  Future<void> requestAccess() async {
    setState(() => saving = true);
    final email = widget.account.email?.toLowerCase();
    final manager = email == bootstrapManagerEmail;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.account.uid)
          .set({
        'name': widget.account.displayName ?? email ?? 'Usuario',
        'email': email,
        'photoUrl': widget.account.photoURL,
        'requestedRole': manager ? 'manager' : role,
        'role': manager ? 'manager' : null,
        'roles': manager ? ['manager', 'waiter', 'kitchen'] : [],
        'status': manager ? 'approved' : 'pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (mounted) snack(context, 'No se pudo enviar la solicitud: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager =
        widget.account.email?.toLowerCase() == bootstrapManagerEmail;
    return Scaffold(
      appBar: AppBar(actions: [
        IconButton(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout))
      ]),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Spacer(),
          ProfileAvatar(photoUrl: widget.account.photoURL, radius: 38),
          const SizedBox(height: 14),
          Text(
            'Hola, ${firstName(widget.account.displayName)}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          Text(
              manager
                  ? 'Esta cuenta será configurada como Gerencia inicial.'
                  : 'Solicita el rol con el que trabajarás. Gerencia deberá aprobarlo antes de ingresar.',
              textAlign: TextAlign.center),
          if (!manager) ...[
            const SizedBox(height: 20),
            SegmentedButton<String>(segments: const [
              ButtonSegment(value: 'waiter', label: Text('Mesero')),
              ButtonSegment(value: 'kitchen', label: Text('Cocina')),
              ButtonSegment(value: 'manager', label: Text('Gerencia'))
            ], selected: {
              role
            }, onSelectionChanged: (v) => setState(() => role = v.first)),
          ],
          const SizedBox(height: 22),
          FilledButton(
              onPressed: saving ? null : requestAccess,
              child: Text(saving
                  ? 'Enviando...'
                  : manager
                      ? 'Configurar Gerencia'
                      : 'Solicitar aprobación')),
          const Spacer(),
        ]),
      ),
    );
  }
}

class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key, required this.data});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(actions: [
          IconButton(
              onPressed: () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout))
        ]),
        body: Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ProfileAvatar(
                      photoUrl: data['photoUrl']?.toString(), radius: 38),
                  const SizedBox(height: 16),
                  Text('Solicitud enviada',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                      'Tu solicitud para ${roleLabel(data['requestedRole'])} está pendiente de aprobación por Gerencia.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  const CircularProgressIndicator(),
                ]))),
      );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.photoUrl, this.radius = 16});
  final String? photoUrl;
  final double radius;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: profilePhotoRefresh,
        builder: (context, refresh, _) => CircleAvatar(
          radius: radius,
          backgroundColor: Colors.white,
          child: ClipOval(
            child: photoUrl != null && photoUrl!.isNotEmpty
                ? Image.network(
                    cacheBustedPhotoUrl(photoUrl!, refresh),
                    width: radius * 2,
                    height: radius * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Icon(Icons.person, size: radius),
                  )
                : Icon(Icons.person, size: radius),
          ),
        ),
      );
}

class UserTitle extends StatelessWidget {
  const UserTitle({super.key, required this.user, required this.label});
  final AppUser user;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          ProfileAvatar(photoUrl: user.photoUrl, radius: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label: ${firstName(user.name)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}

String firstName(dynamic value) {
  final name = value?.toString().trim() ?? '';
  if (name.isEmpty) return 'Usuario';
  return name.split(RegExp(r'\s+')).first;
}

String auditFirstName(dynamic value) {
  final name = value?.toString().trim() ?? '';
  if (name.isEmpty || name == 'Sin dato') return 'Sin dato';
  return firstName(name);
}

String roleLabel(dynamic role) => switch (role) {
      'kitchen' => 'Cocina',
      'manager' => 'Gerencia',
      _ => 'Mesero'
    };

class RoleHub extends StatefulWidget {
  const RoleHub({super.key, required this.user});
  final AppUser user;

  @override
  State<RoleHub> createState() => _RoleHubState();
}

class _RoleHubState extends State<RoleHub> {
  bool hasRedirected = false;

  String? get startupRole {
    if (widget.user.roles.length == 1) return widget.user.roles.first;
    final preferred = widget.user.defaultRole;
    return widget.user.roles.contains(preferred) ? preferred : null;
  }

  Widget roleHome(String role) => switch (role) {
        'kitchen' => KitchenHome(user: widget.user.forRole('kitchen')),
        'manager' => ManagerHome(user: widget.user.forRole('manager')),
        _ => WaiterHome(user: widget.user.forRole('waiter')),
      };

  Future<void> saveDefaultRole(String? role) => FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
        'defaultRole': role ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final automaticRole = startupRole;
    if (automaticRole != null && !hasRedirected) {
      hasRedirected = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => roleHome(automaticRole)));
      });
    }
    final roles = <Widget>[
      if (user.roles.contains('waiter'))
        RoleCard(
          icon: Icons.receipt_long,
          title: 'Mesero',
          subtitle: 'Registrar y cobrar pedidos',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => WaiterHome(user: user.forRole('waiter')),
            ),
          ),
        ),
      if (user.roles.contains('kitchen'))
        RoleCard(
          icon: Icons.soup_kitchen,
          title: 'Cocina',
          subtitle: 'Preparar y actualizar pedidos',
          onTap: () {
            prepareKitchenAlert();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => KitchenHome(user: user.forRole('kitchen')),
              ),
            );
          },
        ),
      if (user.roles.contains('manager'))
        RoleCard(
          icon: Icons.insights,
          title: 'Gerencia',
          subtitle: 'Ventas, análisis y accesos',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ManagerHome(user: user.forRole('manager')),
            ),
          ),
        ),
    ];

    return WillPopScope(
      onWillPop: () async {
        final leave = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('¿Salir de Cesarín Pedidos?'),
            content: const Text('¿Estás seguro de que deseas salir?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Salir'),
              ),
            ],
          ),
        );
        return leave == true;
      },
      child: Scaffold(
        appBar: AppBar(
          leadingWidth: 60,
          leading: ProfileMenuButton(user: user),
          title: const Text('Cesarín'),
          actions: [
            TextSizeButton(user: user),
            ScheduledOrdersBell(user: user),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final padding = CesarinBreakpoints.pagePadding(
                  constraints.maxWidth,
                );
                final availableWidth =
                    constraints.maxWidth - padding.horizontal;
                final cardWidth = availableWidth >= 680
                    ? (availableWidth - CesarinSpacing.sm) / 2
                    : availableWidth;
                return ListView(
                  padding: padding,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(CesarinSpacing.md),
                      decoration: BoxDecoration(
                        color: CesarinColors.peach,
                        borderRadius: BorderRadius.circular(
                          CesarinRadius.card,
                        ),
                        border: Border.all(color: CesarinColors.outline),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              color: CesarinColors.gold,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.restaurant_menu,
                              size: 27,
                              color: CesarinColors.espresso,
                            ),
                          ),
                          const SizedBox(width: CesarinSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '¿Qué deseas hacer?',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: CesarinSpacing.xxs),
                                Text(
                                  '${firstName(user.name)}, elige una de tus vistas.',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: CesarinSpacing.md),
                    Wrap(
                      spacing: CesarinSpacing.sm,
                      runSpacing: CesarinSpacing.sm,
                      children: [
                        for (final role in roles)
                          SizedBox(width: cardWidth, child: role),
                      ],
                    ),
                    const SizedBox(height: CesarinSpacing.md),
                    Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderStart(
                              user: user,
                              isReminder: true,
                            ),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: CesarinSpacing.md,
                          vertical: CesarinSpacing.xs,
                        ),
                        leading: const CircleAvatar(
                          backgroundColor: CesarinColors.peach,
                          child: Icon(Icons.schedule_outlined,
                              color: CesarinColors.espresso),
                        ),
                        title: const Text('Recordatorio de pedido',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text(
                            'Anota un pedido para una fecha y hora futura'),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                    if (user.roles.length > 1) ...[
                      const SizedBox(height: CesarinSpacing.md),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(CesarinSpacing.md),
                          child: Row(
                            children: [
                              const Icon(Icons.rocket_launch_outlined,
                                  color: CesarinColors.espresso),
                              const SizedBox(width: CesarinSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Vista al iniciar',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium),
                                    const Text(
                                        'Al actualizar, abrir esta vista directamente.'),
                                  ],
                                ),
                              ),
                              DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: user.roles.contains(user.defaultRole)
                                      ? user.defaultRole
                                      : '',
                                  items: [
                                    const DropdownMenuItem(
                                        value: '', child: Text('Preguntar')),
                                    ...user.roles.map((role) =>
                                        DropdownMenuItem(
                                            value: role,
                                            child: Text(roleLabel(role)))),
                                  ],
                                  onChanged: (value) async {
                                    try {
                                      await saveDefaultRole(
                                          value == null || value.isEmpty
                                              ? null
                                              : value);
                                      if (context.mounted)
                                        snack(
                                            context,
                                            value == null || value.isEmpty
                                                ? 'Al iniciar podrás elegir una vista.'
                                                : 'Al iniciar abrirás ${roleLabel(value)}.');
                                    } catch (error) {
                                      if (context.mounted)
                                        snack(context,
                                            'No se pudo guardar la preferencia: $error');
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Semantics(
              button: true,
              label: 'Ver historial de versiones',
              child: GestureDetector(
                onTap: () => showVersionHistory(context),
                child: const Text(
                  appVersion,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RoleCard extends StatelessWidget {
  const RoleCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Abrir $title',
        child: Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 116),
              child: Padding(
                padding: const EdgeInsets.all(CesarinSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: CesarinColors.gold.withValues(alpha: 0.24),
                        borderRadius:
                            BorderRadius.circular(CesarinRadius.small),
                      ),
                      child:
                          Icon(icon, size: 31, color: CesarinColors.espresso),
                    ),
                    const SizedBox(width: CesarinSpacing.md),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: CesarinSpacing.xxs),
                          Text(subtitle),
                        ],
                      ),
                    ),
                    const SizedBox(width: CesarinSpacing.xs),
                    const Icon(Icons.chevron_right, size: 30),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class ProfileMenuButton extends StatefulWidget {
  const ProfileMenuButton({super.key, required this.user});
  final AppUser user;

  @override
  State<ProfileMenuButton> createState() => _ProfileMenuButtonState();
}

class _ProfileMenuButtonState extends State<ProfileMenuButton> {
  bool refreshing = false;

  Future<void> refreshFromGoogle() async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      final account = FirebaseAuth.instance.currentUser;
      if (account == null) throw StateError('No hay una sesión activa.');
      final credential =
          await account.reauthenticateWithPopup(GoogleAuthProvider());
      final provider = credential.additionalUserInfo?.profile;
      await syncGoogleProfile(
        credential.user ?? account,
        providerName: provider?['name']?.toString(),
        providerPhotoUrl: provider?['picture']?.toString(),
      );
      if (mounted) snack(context, 'Foto y nombre actualizados desde Google.');
    } catch (error) {
      if (mounted) {
        snack(context, 'No se pudo actualizar el perfil de Google: $error');
      }
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Perfil de ${firstName(widget.user.name)}',
        padding: EdgeInsets.zero,
        icon: refreshing
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : ProfileAvatar(photoUrl: widget.user.photoUrl, radius: 20),
        onSelected: (value) {
          if (value == 'refresh') unawaited(refreshFromGoogle());
          if (value == 'logout') unawaited(FirebaseAuth.instance.signOut());
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            enabled: false,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  ProfileAvatar(photoUrl: widget.user.photoUrl, radius: 20),
              title: Text(firstName(widget.user.name)),
              subtitle: const Text('Cuenta de Google'),
            ),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'refresh',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.refresh),
              title: Text('Actualizar foto de Google'),
            ),
          ),
          const PopupMenuItem(
            value: 'logout',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.logout),
              title: Text('Cerrar sesión'),
            ),
          ),
        ],
      );
}

class TextSizeButton extends StatelessWidget {
  const TextSizeButton({super.key, required this.user});
  final AppUser user;
  Future<void> changeMode(BuildContext context, String mode) async {
    appTextScale.value = mode == 'normal' ? 1.0 : 1.15;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
          {'fontSizeMode': mode, 'updatedAt': FieldValue.serverTimestamp()});
      if (context.mounted)
        snack(
            context,
            mode == 'normal'
                ? 'Texto en tamaño normal.'
                : 'Texto grande activado.');
    } catch (error) {
      if (context.mounted)
        snack(context, 'No se pudo guardar la preferencia: $error');
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Tamaño del texto',
        icon: const Icon(Icons.text_fields),
        onSelected: (mode) => changeMode(context, mode),
        itemBuilder: (_) => const [
          PopupMenuItem(
              value: 'large',
              child: ListTile(
                  leading: Icon(Icons.format_size),
                  title: Text('Texto grande'),
                  subtitle: Text('Recomendado'))),
          PopupMenuItem(
              value: 'normal',
              child: ListTile(
                  leading: Icon(Icons.text_fields),
                  title: Text('Texto normal'))),
        ],
      );
}

DateTime? scheduledDate(Map<String, dynamic> data) {
  final value = data['scheduledFor'];
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

bool isActiveOrder(Map<String, dynamic> data) =>
    data['status'] == 'open' || data['status'] == 'scheduled';

class ScheduledOrdersBell extends StatelessWidget {
  const ScheduledOrdersBell({super.key, required this.user});
  final AppUser user;
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('orders').snapshots(),
        builder: (context, snapshot) {
          final scheduled = snapshot.data?.docs
                  .where((doc) =>
                      scheduledDate(doc.data()) != null &&
                      doc.data()['status'] != 'closed')
                  .toList() ??
              [];
          scheduled.sort((a, b) => (scheduledDate(a.data()) ?? DateTime(3000))
              .compareTo(scheduledDate(b.data()) ?? DateTime(3000)));
          return IconButton(
            tooltip: 'Pedidos programados',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined),
                if (scheduled.isNotEmpty)
                  Positioned(
                    right: -7,
                    top: -7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: const BoxDecoration(
                          color: Colors.red, shape: BoxShape.circle),
                      child: Text('${scheduled.length}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10)),
                    ),
                  ),
              ],
            ),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (sheet) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pedidos programados',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        if (scheduled.isEmpty)
                          const Padding(
                              padding: EdgeInsets.all(12),
                              child: Text('No hay pedidos programados.')),
                        ...scheduled.take(12).map((doc) {
                          final data = doc.data();
                          final when = scheduledDate(data);
                          final name = data['scheduledName']?.toString();
                          return ListTile(
                            leading: const Icon(Icons.schedule),
                            title: Text(name != null && name.isNotEmpty
                                ? name
                                : orderLocation(data)),
                            subtitle: Text(
                                '${orderLocation(data)} · ${when == null ? 'Sin fecha' : DateFormat('EEE dd/MM · HH:mm', 'es_PE').format(when)}'),
                            trailing: Text(soles.format(
                                ((data['total'] as num?) ?? 0).toDouble())),
                            onTap: () {
                              Navigator.pop(sheet);
                              Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          OrderDetail(doc: doc, user: user)));
                            },
                          );
                        }),
                      ]),
                ),
              ),
            ),
          );
        },
      );
}

class WaiterHome extends StatefulWidget {
  const WaiterHome({super.key, required this.user});
  final AppUser user;
  @override
  State<WaiterHome> createState() => _WaiterHomeState();
}

class _WaiterHomeState extends State<WaiterHome> {
  DateTime day = dateOnly(DateTime.now());
  OrderListFilter filter = OrderListFilter.newest;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: UserTitle(user: widget.user, label: 'Mesero'),
          actions: [
            IconButton(
                tooltip: 'Nuevo recordatorio de pedido',
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => OrderStart(
                            user: widget.user, isReminder: true))),
                icon: const Icon(Icons.schedule_outlined)),
            OrderFilterMenu(
                value: filter,
                onSelected: (value) => setState(() => filter = value))
          ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => OrderStart(user: widget.user))),
          icon: const Icon(Icons.add),
          label: const Text('Nuevo pedido')),
      body: FilteredOrdersByDay(
          user: widget.user,
          day: day,
          onDayChanged: (d) => setState(() => day = d),
          mode: OrderMode.waiter,
          filter: filter));
}

class KitchenHome extends StatefulWidget {
  const KitchenHome({super.key, required this.user});
  final AppUser user;
  @override
  State<KitchenHome> createState() => _KitchenHomeState();
}

class _KitchenHomeState extends State<KitchenHome> {
  DateTime day = dateOnly(DateTime.now());
  OrderListFilter filter = OrderListFilter.newest;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? orderSubscription;
  bool firstSnapshot = true;

  @override
  void initState() {
    super.initState();
    orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .snapshots()
        .listen((snapshot) {
      if (firstSnapshot) {
        firstSnapshot = false;
        return;
      }
      final hasNewOrder = snapshot.docChanges.any((change) =>
          change.type == DocumentChangeType.added &&
          change.doc.data()?['status'] == 'open');
      if (hasNewOrder) {
        playKitchenAlert();
        if (mounted) snack(context, 'Nuevo pedido recibido en Cocina.');
      }
    });
  }

  @override
  void dispose() {
    orderSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => prepareKitchenAlert(),
        child: Scaffold(
          appBar: AppBar(
              title: UserTitle(user: widget.user, label: 'Cocina'),
              actions: [
                IconButton(
                  tooltip: 'Activar y probar campanita',
                  icon: const Icon(Icons.notifications_active_outlined),
                  onPressed: () {
                    prepareKitchenAlert();
                    playKitchenAlert();
                    snack(context, 'Campanita activada para nuevos pedidos.');
                  },
                ),
                IconButton(
                    tooltip: 'Nuevo recordatorio de pedido',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => OrderStart(
                                user: widget.user, isReminder: true))),
                    icon: const Icon(Icons.schedule_outlined)),
                OrderFilterMenu(
                    value: filter,
                    onSelected: (value) => setState(() => filter = value))
              ]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => OrderStart(user: widget.user))),
            icon: const Icon(Icons.add),
            label: const Text('Nuevo pedido'),
          ),
          body: FilteredOrdersByDay(
              user: widget.user,
              day: day,
              onDayChanged: (d) => setState(() => day = d),
              mode: OrderMode.kitchen,
              filter: filter),
        ),
      );
}

enum OrderListFilter { newest, oldest, tableNumber, createdByMe, chargedByMe }

String orderFilterLabel(OrderListFilter filter) => switch (filter) {
      OrderListFilter.newest => 'Más recientes',
      OrderListFilter.oldest => 'Más antiguas',
      OrderListFilter.tableNumber => 'Número de mesa',
      OrderListFilter.createdByMe => 'Creadas por mí',
      OrderListFilter.chargedByMe => 'Cobradas por mí',
    };

class OrderFilterMenu extends StatelessWidget {
  const OrderFilterMenu(
      {super.key, required this.value, required this.onSelected});
  final OrderListFilter value;
  final ValueChanged<OrderListFilter> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<OrderListFilter>(
        tooltip: 'Filtrar y ordenar pedidos',
        icon: const Icon(Icons.filter_list),
        initialValue: value,
        onSelected: onSelected,
        itemBuilder: (context) => [
          for (final filter in OrderListFilter.values)
            CheckedPopupMenuItem(
              value: filter,
              checked: filter == value,
              child: Text(orderFilterLabel(filter)),
            ),
        ],
      );
}

List<QueryDocumentSnapshot<Map<String, dynamic>>> applyOrderFilter(
  Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> source,
  AppUser user,
  OrderListFilter filter,
) {
  var orders = source.toList();
  if (filter == OrderListFilter.createdByMe) {
    orders = orders
        .where((doc) =>
            (doc.data()['createdBy'] ?? doc.data()['waiterName'])?.toString() ==
            user.name)
        .toList();
  }
  if (filter == OrderListFilter.chargedByMe) {
    orders = orders
        .where((doc) => doc.data()['chargedBy']?.toString() == user.name)
        .toList();
  }
  switch (filter) {
    case OrderListFilter.oldest:
      orders.sort((a, b) => orderDate(a.data()).compareTo(orderDate(b.data())));
    case OrderListFilter.tableNumber:
      orders.sort((a, b) =>
          compareTableLabels(orderLocation(a.data()), orderLocation(b.data())));
    default:
      orders.sort(compareNewest);
  }
  return orders;
}

int compareTableLabels(String left, String right) {
  final leftNumber =
      RegExp(r'^Mesa\s+(\d+)', caseSensitive: false).firstMatch(left)?.group(1);
  final rightNumber = RegExp(r'^Mesa\s+(\d+)', caseSensitive: false)
      .firstMatch(right)
      ?.group(1);
  if (leftNumber != null && rightNumber != null)
    return int.parse(leftNumber).compareTo(int.parse(rightNumber));
  if (leftNumber != null) return -1;
  if (rightNumber != null) return 1;
  return left.compareTo(right);
}

enum OrderMode { waiter, kitchen }

class OrdersByDay extends StatelessWidget {
  const OrdersByDay(
      {super.key,
      required this.user,
      required this.day,
      required this.onDayChanged,
      required this.mode});
  final AppUser user;
  final DateTime day;
  final ValueChanged<DateTime> onDayChanged;
  final OrderMode mode;
  @override
  Widget build(BuildContext context) => StreamBuilder<
          QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('orders').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return ErrorView(error: snapshot.error);
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final dayOrders = snapshot.data!.docs
            .where((d) => sameDay(orderDate(d.data()), day))
            .toList()
          ..sort(compareNewest);
        final open = dayOrders.where((d) => isActiveOrder(d.data())).toList();
        final closed =
            dayOrders.where((d) => d.data()['status'] == 'closed').toList();
        return ListView(padding: const EdgeInsets.only(bottom: 86), children: [
          DayNavigator(day: day, onChanged: onDayChanged),
          if (open.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                    child: Text('No hay pedidos abiertos para este día.'))),
          ...open.map(
              (doc) => ImprovedOrderCard(doc: doc, user: user, mode: mode)),
          ClosedOrdersSection(orders: closed, user: user)
        ]);
      });
}

class FilteredOrdersByDay extends StatelessWidget {
  const FilteredOrdersByDay(
      {super.key,
      required this.user,
      required this.day,
      required this.onDayChanged,
      required this.mode,
      required this.filter});
  final AppUser user;
  final DateTime day;
  final ValueChanged<DateTime> onDayChanged;
  final OrderMode mode;
  final OrderListFilter filter;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('orders').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return ErrorView(error: snapshot.error);
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final dayOrders = snapshot.data!.docs
              .where((doc) => sameDay(orderDate(doc.data()), day));
          final visibleOrders = applyOrderFilter(dayOrders, user, filter);
          final open =
              visibleOrders.where((doc) => isActiveOrder(doc.data())).toList();
          final closed = visibleOrders
              .where((doc) => doc.data()['status'] == 'closed')
              .toList();
          final emptyMessage = filter == OrderListFilter.createdByMe
              ? 'No creaste pedidos para este día.'
              : filter == OrderListFilter.chargedByMe
                  ? 'No cobraste pedidos para este día.'
                  : 'No hay pedidos abiertos para este día.';
          return ListView(
            padding: const EdgeInsets.only(bottom: 86),
            children: [
              DayNavigator(day: day, onChanged: onDayChanged),
              if (filter != OrderListFilter.newest)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Text('Mostrando: ${orderFilterLabel(filter)}',
                      style: Theme.of(context).textTheme.bodyMedium),
                ),
              if (open.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text(emptyMessage))),
              ...open.map(
                  (doc) => ImprovedOrderCard(doc: doc, user: user, mode: mode)),
              ClosedOrdersSection(orders: closed, user: user),
            ],
          );
        },
      );
}

class DayNavigator extends StatelessWidget {
  const DayNavigator(
      {super.key,
      required this.day,
      required this.onChanged,
      this.allowFuture = false});
  final DateTime day;
  final ValueChanged<DateTime> onChanged;
  final bool allowFuture;
  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final label = sameDay(day, today)
        ? 'Hoy'
        : sameDay(day, tomorrow)
            ? 'Mañana'
            : sameDay(day, today.subtract(const Duration(days: 1)))
                ? 'Ayer'
                : DateFormat('EEEE d MMM', 'es_PE').format(day);
    final canAdvance = allowFuture
        ? day.isBefore(today.add(const Duration(days: 365)))
        : day.isBefore(today);
    return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
              onPressed: () => onChanged(day.subtract(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_left)),
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          IconButton(
              onPressed: canAdvance
                  ? () => onChanged(day.add(const Duration(days: 1)))
                  : null,
              icon: const Icon(Icons.chevron_right))
        ]));
  }
}

/*
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.doc, required this.user, required this.mode}); final QueryDocumentSnapshot<Map<String, dynamic>> doc; final AppUser user; final OrderMode mode;
  @override Widget build(BuildContext context) { final data = doc.data(); final items = data['items'] as List? ?? []; return Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.table_restaurant)), title: Text('${orderLocation(data)} · ${soles.format((data['total'] as num? ?? 0).toDouble())}'), subtitle: Text('Creó: ${creator(data)} · ${formatTimestamp(data['createdAt'])}'), trailing: mode == OrderMode.waiter ? const Icon(Icons.edit) : null, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => mode == OrderMode.waiter ? OrderEditor(user: user, orderId: doc.id, initial: data) : OrderDetail(doc: doc, user: user)))),
    if (mode == OrderMode.kitchen) ...items.map((i) => Text('${i['quantity']} × ${i['name']}', style: Theme.of(context).textTheme.titleMedium)),
    OrderControls(id: doc.id, data: data, user: user),
  ]))); }
}

*/
class OrderCard extends StatelessWidget {
  const OrderCard(
      {super.key, required this.doc, required this.user, required this.mode});
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final AppUser user;
  final OrderMode mode;
  @override
  Widget build(BuildContext context) {
    final data = doc.data();
    final items = data['items'] as List? ?? [];
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(10),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                    child: Icon(scheduledDate(data) == null
                        ? Icons.table_restaurant
                        : Icons.schedule)),
                title: Text(
                    '${orderLocation(data)} · ${soles.format((data['total'] as num? ?? 0).toDouble())}'),
                subtitle: Text(scheduledDate(data) == null
                    ? 'Creó: ${creator(data)} · ${formatTimestamp(data['createdAt'])}'
                    : 'Programado: ${DateFormat('dd/MM · HH:mm', 'es_PE').format(scheduledDate(data)!)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => OrderDetail(doc: doc, user: user))),
              ),
              if (orderSummaryLines(data).isNotEmpty)
                Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in orderSummaryLines(data))
                            Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(line,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium))
                        ])),
              if (mode == OrderMode.kitchen)
                ...items.map((i) => Text('${i['quantity']} × ${i['name']}',
                    style: Theme.of(context).textTheme.titleMedium)),
              OrderControls(id: doc.id, data: data, user: user),
            ])));
  }
}

/*
class ImprovedOrderCard extends StatelessWidget {
  const ImprovedOrderCard({super.key, required this.doc, required this.user, required this.mode});
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final AppUser user;
  final OrderMode mode;

  @override
  Widget build(BuildContext context) {
    final data = doc.data();
    final items = data['items'] as List? ?? [];
    final total = soles.format((data['total'] as num? ?? 0).toDouble());
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      elevation: 3,
      shadowColor: CesarinColors.espresso.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CesarinRadius.card),
        side: const BorderSide(color: CesarinColors.outline, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: CesarinColors.gold.withValues(alpha: 0.58),
              child: Icon(scheduledDate(data) == null ? Icons.table_restaurant : Icons.schedule, color: CesarinColors.espresso),
            ),
            title: Text.rich(
              TextSpan(children: [
                TextSpan(text: orderLocation(data), style: const TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: ' · $total', style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: Text(scheduledDate(data) == null ? 'Creó: ${creator(data)} · ${formatTimestamp(data['createdAt'])}' : 'Programado: ${DateFormat('dd/MM · HH:mm', 'es_PE').format(scheduledDate(data)!)}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetail(doc: doc, user: user))),
          ),
          if (orderSummaryLines(data).isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: CesarinColors.peach.withValues(alpha: 0.58), borderRadius: BorderRadius.circular(CesarinRadius.small)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final line in orderSummaryLines(data)) Padding(padding: const EdgeInsets.only(top: 3), child: Text(line, style: Theme.of(context).textTheme.bodyLarge))]),
            ),
          if (mode == OrderMode.kitchen) ...items.map((item) => Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('${item['quantity']} × ${item['name']}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)))),
          OrderControls(id: doc.id, data: data, user: user),
        ]),
      ),
    );
  }
}

class ClosedOrdersSection extends StatelessWidget {
  const ClosedOrdersSection({super.key, required this.orders, required this.user}); final List<QueryDocumentSnapshot<Map<String, dynamic>>> orders; final AppUser user;
  @override Widget build(BuildContext context) => Card(color: Colors.grey.shade100, child: ExpansionTile(title: Text('Pedidos cerrados (${orders.length})', style: TextStyle(color: Colors.grey.shade700)), children: orders.isEmpty ? const [Padding(padding: EdgeInsets.all(14), child: Text('No hay pedidos cerrados.'))] : orders.map((doc) { final data = doc.data(); return ListTile(leading: Icon(Icons.check_circle_outline, color: Colors.grey.shade600), title: Text('${orderLocation(data)} · ${soles.format((data['total'] as num).toDouble())}', style: TextStyle(color: Colors.grey.shade700)), subtitle: Text('Cobró: ${collector(data)} · ${formatTimestamp(data['closedAt'])}'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetail(doc: doc, user: user)))); }).toList()));
}

*/
class ClosedOrdersSection extends StatelessWidget {
  const ClosedOrdersSection(
      {super.key, required this.orders, required this.user});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> orders;
  final AppUser user;
  @override
  Widget build(BuildContext context) {
    final manager = user.role == 'manager';
    return Card(
        color: Colors.grey.shade100,
        child: ExpansionTile(
          title: Text('Pedidos cerrados (${orders.length})',
              style: TextStyle(color: Colors.grey.shade700)),
          children: orders.isEmpty
              ? const [
                  Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('No hay pedidos cerrados.'))
                ]
              : orders.map((doc) {
                  final data = doc.data();
                  return ListTile(
                    leading: Icon(Icons.check_circle_outline,
                        color: Colors.grey.shade600),
                    title: Text(
                        '${orderLocation(data)} · ${soles.format((data['total'] as num).toDouble())}',
                        style: TextStyle(color: Colors.grey.shade700)),
                    subtitle: Text(manager
                        ? 'Toca para editar o borrar · Cobró: ${collector(data)}'
                        : 'Cobró: ${collector(data)} · ${formatTimestamp(data['closedAt'])}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => OrderDetail(doc: doc, user: user))),
                  );
                }).toList(),
        ));
  }
}

class ImprovedOrderCard extends StatelessWidget {
  const ImprovedOrderCard(
      {super.key, required this.doc, required this.user, required this.mode});
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final AppUser user;
  final OrderMode mode;

  @override
  Widget build(BuildContext context) {
    final data = doc.data();
    final items = data['items'] as List? ?? [];
    final total = soles.format((data['total'] as num? ?? 0).toDouble());
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      elevation: 3,
      shadowColor: CesarinColors.espresso.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CesarinRadius.card),
          side: const BorderSide(color: CesarinColors.outline, width: 1.2)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
                backgroundColor: CesarinColors.gold.withValues(alpha: 0.58),
                child: Icon(
                    scheduledDate(data) == null
                        ? Icons.table_restaurant
                        : Icons.schedule,
                    color: CesarinColors.espresso)),
            title: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: orderLocation(data),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  TextSpan(
                      text: ' · $total',
                      style: const TextStyle(fontWeight: FontWeight.w600))
                ]),
                style: Theme.of(context).textTheme.titleLarge),
            subtitle: Text(scheduledDate(data) == null
                ? 'Creó: ${creator(data)} · ${formatTimestamp(data['createdAt'])}'
                : 'Programado: ${DateFormat('dd/MM · HH:mm', 'es_PE').format(scheduledDate(data)!)}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => OrderDetail(doc: doc, user: user))),
          ),
          if (orderSummaryLines(data).isNotEmpty)
            Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: CesarinColors.peach.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(CesarinRadius.small)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in orderSummaryLines(data))
                        Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(line,
                                style: Theme.of(context).textTheme.bodyLarge))
                    ])),
          if (mode == OrderMode.kitchen)
            ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text('${item['quantity']} × ${item['name']}',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)))),
          OrderControls(id: doc.id, data: data, user: user),
        ]),
      ),
    );
  }
}

/*
/*
class OrderStart extends StatelessWidget {
  const OrderStart({super.key, required this.user, this.isReminder = false});
  final AppUser user;
  final bool isReminder;
  Future<void> choose(BuildContext context, String location, {bool needsContact = false}) async {
    String? customerName;
    String? customerAddress;
    String? customerReference;
    if (needsContact) {
      final name = TextEditingController();
      final address = TextEditingController();
      final reference = TextEditingController();
      final accepted = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(title: Text(location), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nombre (opcional)')), const SizedBox(height: 10), TextField(controller: address, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Dirección (opcional)')), const SizedBox(height: 10), TextField(controller: reference, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Referencia (opcional)', hintText: 'Ej.: puerta verde, frente al parque'))]), actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Continuar'))]));
      if (accepted != true) { name.dispose(); address.dispose(); reference.dispose(); return; }
      customerName = name.text.trim(); customerAddress = address.text.trim(); customerReference = reference.text.trim(); name.dispose(); address.dispose(); reference.dispose();
    }
    if (!context.mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OrderEditor(user: user, initialLocation: location, customerName: customerName, customerAddress: customerAddress)));
  }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('¿Dónde es el pedido?')), body: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('Primero selecciona la mesa o tipo de atención', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 16), Expanded(child: GridView.count(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, children: [for (var table = 1; table <= 8; table++) FilledButton.tonalIcon(onPressed: () => choose(context, 'Mesa $table'), icon: const Icon(Icons.table_restaurant, size: 30), label: Text('Mesa $table')), FilledButton.tonalIcon(onPressed: () => choose(context, 'Para llevar', needsContact: true), icon: const Icon(Icons.shopping_bag, size: 30), label: const Text('Para llevar')), FilledButton.tonalIcon(onPressed: () => choose(context, 'Delivery', needsContact: true), icon: const Icon(Icons.delivery_dining, size: 30), label: const Text('Delivery'))]))]));
}

*/
class OrderStart extends StatelessWidget {
  const OrderStart({super.key, required this.user, this.isReminder = false});
  final AppUser user;
  final bool isReminder;
  Future<void> choose(BuildContext context, String location, {bool needsContact = false}) async {
    String? customerName;
    String? customerAddress;
    String? customerReference;
    if (needsContact) {
      final name = TextEditingController();
      final address = TextEditingController();
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(location),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nombre (opcional)')),
            const SizedBox(height: 10),
            TextField(controller: address, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Dirección (opcional)')),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Continuar'))],
        ),
      );
      if (accepted != true) { name.dispose(); address.dispose(); return; }
      customerName = name.text.trim();
      customerAddress = address.text.trim();
      name.dispose();
      address.dispose();
    }
    if (!context.mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OrderEditor(user: user, initialLocation: location, customerName: customerName, customerAddress: customerAddress)));
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('¿Dónde es el pedido?')),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Primero selecciona la mesa o tipo de atención', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Expanded(child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (var table = 1; table <= 8; table++) FilledButton.tonalIcon(onPressed: () => choose(context, 'Mesa $table'), icon: const Icon(Icons.table_restaurant, size: 30), label: Text('Mesa $table')),
            FilledButton.tonalIcon(onPressed: () => choose(context, 'Para llevar', needsContact: true), icon: const Icon(Icons.shopping_bag, size: 30), label: const Text('Para llevar')),
            FilledButton.tonalIcon(onPressed: () => choose(context, 'Delivery', needsContact: true), icon: const Icon(Icons.delivery_dining, size: 30), label: const Text('Delivery')),
          ],
        )),
      ]),
    ),
  );
}

*/
class OrderStart extends StatelessWidget {
  const OrderStart({super.key, required this.user, this.isReminder = false});
  final AppUser user;
  final bool isReminder;
  Future<void> choose(BuildContext context, String location,
      {bool needsContact = false}) async {
    String? customerName;
    String? customerAddress;
    String? customerReference;
    if (needsContact) {
      final name = TextEditingController();
      final address = TextEditingController();
      final reference = TextEditingController();
      final accepted = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
                  title: Text(location),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                            labelText: 'Nombre (opcional)')),
                    const SizedBox(height: 10),
                    TextField(
                        controller: address,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                            labelText: 'Dirección (opcional)')),
                    const SizedBox(height: 10),
                    TextField(
                        controller: reference,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                            labelText: 'Referencia (opcional)',
                            hintText: 'Ej.: puerta verde, frente al parque'))
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialog, false),
                        child: const Text('Cancelar')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: const Text('Continuar'))
                  ]));
      if (accepted != true) {
        name.dispose();
        address.dispose();
        reference.dispose();
        return;
      }
      customerName = name.text.trim();
      customerAddress = address.text.trim();
      customerReference = reference.text.trim();
      name.dispose();
      address.dispose();
      reference.dispose();
    }
    if (!context.mounted) return;
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => OrderEditor(
                user: user,
                initialLocation: location,
                customerName: customerName,
                customerAddress: customerAddress,
                customerReference: customerReference,
                reminderMode: isReminder)));
    if (saved == true && context.mounted) Navigator.pop(context);
  }

  Widget tableChoice(BuildContext context, int table) => Semantics(
        button: true,
        label: 'Seleccionar mesa $table',
        child: Material(
          color: CesarinColors.peach,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CesarinRadius.featured),
            side: const BorderSide(color: CesarinColors.gold, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => choose(context, 'Mesa $table'),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(CesarinSpacing.sm),
                child: Text(
                  'Mesa $table',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: CesarinColors.espresso,
                      ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget modalityButton(
    BuildContext context, {
    required String label,
    required IconData icon,
  }) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 68)),
        onPressed: () => choose(context, label, needsContact: true),
        icon: Icon(icon, size: 28),
        label: Text(label),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(isReminder
                ? '¿Dónde será el recordatorio?'
                : '¿Dónde es el pedido?')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = CesarinBreakpoints.tableColumns(
                  constraints.maxWidth,
                );
                final compactActions = constraints.maxWidth < 520;
                final takeAway = modalityButton(
                  context,
                  label: 'Para llevar',
                  icon: Icons.shopping_bag,
                );
                final delivery = modalityButton(
                  context,
                  label: 'Delivery',
                  icon: Icons.delivery_dining,
                );
                return Padding(
                  padding: CesarinBreakpoints.pagePadding(constraints.maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isReminder
                            ? 'Selecciona la mesa o tipo de atención'
                            : 'Primero selecciona la mesa o tipo de atención',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: CesarinSpacing.md),
                      Expanded(
                        child: GridView.builder(
                          itemCount: 8,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            childAspectRatio: 1,
                            mainAxisSpacing: CesarinSpacing.sm,
                            crossAxisSpacing: CesarinSpacing.sm,
                          ),
                          itemBuilder: (context, index) =>
                              tableChoice(context, index + 1),
                        ),
                      ),
                      const SizedBox(height: CesarinSpacing.sm),
                      if (compactActions)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            takeAway,
                            const SizedBox(height: CesarinSpacing.xs),
                            delivery,
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(child: takeAway),
                            const SizedBox(width: CesarinSpacing.sm),
                            Expanded(child: delivery),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
}

class OrderEditor extends StatefulWidget {
  const OrderEditor(
      {super.key,
      required this.user,
      this.orderId,
      this.initial,
      this.initialLocation,
      this.customerName,
      this.customerAddress,
      this.customerReference,
      this.reminderMode = false});
  final AppUser user;
  final String? orderId;
  final Map<String, dynamic>? initial;
  final String? initialLocation;
  final String? customerName;
  final String? customerAddress;
  final String? customerReference;
  final bool reminderMode;
  @override
  State<OrderEditor> createState() => _OrderEditorState2();
}

class _OrderEditorState extends State<OrderEditor>
    with SingleTickerProviderStateMixin {
  late final TextEditingController table;
  late final TextEditingController notes;
  late final AnimationController tableAttention;
  final search = TextEditingController();
  final Map<String, int> quantities = {};
  final List<Product> customProducts = [];
  final List<Product> initialProducts = [];
  bool saving = false;
  @override
  void initState() {
    super.initState();
    table = TextEditingController(
        text: widget.initialLocation ??
            widget.initial?['tableLabel']?.toString() ??
            widget.initial?['tableNumber']?.toString() ??
            '');
    table.addListener(_refreshTableAttention);
    tableAttention = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
    notes =
        TextEditingController(text: widget.initial?['notes']?.toString() ?? '');
    for (final i in (widget.initial?['items'] as List? ?? [])) {
      final n = i['name'].toString();
      quantities[n] = (i['quantity'] as num).toInt();
      if (!catalog.any((p) => p.name == n))
        customProducts.add(Product(
            name: n,
            price: (i['unitPrice'] as num).toDouble(),
            category: 'Personalizados'));
    }
    loadSharedProducts();
  }

  void _refreshTableAttention() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    table.removeListener(_refreshTableAttention);
    tableAttention.dispose();
    table.dispose();
    notes.dispose();
    search.dispose();
    super.dispose();
  }

  /// Los precios de tamales cambian solamente por modalidad de atención.
  /// El precio se guarda dentro de cada ítem al crear la orden, por lo que
  /// pedidos ya guardados conservan su historial y su total original.
  List<Product> get products => [
        for (final product in catalog)
          Product(
              name: product.name,
              price: priceForOrderLocation(product, table.text.trim()),
              category: product.category,
              description: product.description),
        ...customProducts,
      ];
  double get total => products.fold(
      0, (value, p) => value + p.price * (quantities[p.name] ?? 0));
  Future<void> loadSharedProducts() async {
    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('customProducts').get();
      if (!mounted) return;
      setState(() {
        for (final d in snapshot.docs) {
          final x = d.data();
          final p = Product(
              name: x['name'].toString(),
              price: (x['price'] as num).toDouble(),
              category: 'Personalizados');
          if (!products
              .any((q) => q.name.toLowerCase() == p.name.toLowerCase()))
            customProducts.add(p);
        }
      });
    } catch (_) {}
  }

  void setQuantity(Product p, int value) => setState(() {
        if (value <= 0)
          quantities.remove(p.name);
        else
          quantities[p.name] = value;
      });
  Future<void> addCustomProduct() async {
    final n = TextEditingController();
    final p = TextEditingController();
    final q = TextEditingController(text: '1');
    await showDialog(
        context: context,
        builder: (dialog) => AlertDialog(
                title: const Text('Agregar producto personalizado'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: n,
                      decoration: const InputDecoration(labelText: 'Nombre')),
                  TextField(
                      controller: p,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Precio en soles')),
                  TextField(
                      controller: q,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Cantidad'))
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () async {
                        final name = n.text.trim();
                        final price =
                            double.tryParse(p.text.replaceAll(',', '.'));
                        final amount = int.tryParse(q.text);
                        if (name.isEmpty ||
                            price == null ||
                            price <= 0 ||
                            amount == null ||
                            amount < 1) {
                          snack(context, 'Completa nombre, precio y cantidad.');
                          return;
                        }
                        Product? found;
                        for (final product in products) {
                          if (product.name.toLowerCase() ==
                              name.toLowerCase()) {
                            found = product;
                            break;
                          }
                        }
                        final product = found ??
                            Product(
                                name: name,
                                price: price,
                                category: 'Personalizados');
                        try {
                          await FirebaseFirestore.instance
                              .collection('customProducts')
                              .doc(safeKey(name))
                              .set({
                            'name': product.name,
                            'price': product.price,
                            'createdAt': FieldValue.serverTimestamp()
                          }, SetOptions(merge: true));
                          if (!mounted) return;
                          setState(() {
                            if (found == null) customProducts.add(product);
                            quantities[product.name] = amount;
                          });
                          if (dialog.mounted) Navigator.pop(dialog);
                        } catch (e) {
                          snack(context, 'No se pudo guardar el producto: $e');
                        }
                      },
                      child: const Text('Agregar'))
                ]));
    n.dispose();
    p.dispose();
    q.dispose();
  }

  Future<void> save() async {
    final location = table.text.trim();
    if (location.isEmpty || quantities.isEmpty) {
      snack(context, 'Indica mesa/tipo y al menos un producto.');
      return;
    }
    setState(() => saving = true);
    final items = products
        .where((p) => quantities.containsKey(p.name))
        .map((p) => {
              'name': p.name,
              'category': p.category,
              'unitPrice': p.price,
              'quantity': quantities[p.name],
              'subtotal': p.price * quantities[p.name]!
            })
        .toList();
    final data = {
      'tableLabel': location,
      'customerName': widget.customerName ?? widget.initial?['customerName'],
      'customerAddress':
          widget.customerAddress ?? widget.initial?['customerAddress'],
      'waiterName': widget.initial?['waiterName'] ?? widget.user.name,
      'createdBy': widget.initial?['createdBy'] ?? widget.user.name,
      'createdByAvatar':
          widget.initial?['createdByAvatar'] ?? widget.user.avatar,
      'notes': notes.text.trim(),
      'items': items,
      'total': total,
      'status': widget.initial?['status'] ?? 'open',
      'kitchenStatus': widget.initial?['kitchenStatus'] ?? 'pending',
      'updatedAt': FieldValue.serverTimestamp()
    };
    try {
      final orders = FirebaseFirestore.instance.collection('orders');
      if (widget.orderId == null)
        await orders.add({...data, 'createdAt': FieldValue.serverTimestamp()});
      else
        await orders.doc(widget.orderId).update(data);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        snack(context, 'No se pudo guardar: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = normalized(search.text);
    final sorted = [...products]..sort(
        (a, b) => relevance(b.name, query).compareTo(relevance(a.name, query)));
    final sections = <String, List<Product>>{};
    for (final product in sorted) {
      (sections[product.category] ??= []).add(product);
    }
    return Scaffold(
        appBar: AppBar(
            title: Text(
                widget.orderId == null ? 'Nuevo pedido' : 'Editar pedido')),
        bottomNavigationBar: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                    onPressed: saving ? null : save,
                    child: Text(saving
                        ? 'Guardando...'
                        : 'Guardar · ${soles.format(total)}')))),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          if (widget.initial != null) AuditLine(data: widget.initial!),
          Align(
              alignment: Alignment.centerRight,
              child: Chip(
                  avatar: const Icon(Icons.table_restaurant, size: 18),
                  label: Text(table.text))),
          const SizedBox(height: 8),
          TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Buscar producto',
                  hintText: 'Ej.: tamales, cafés, chicharrón')),
          if (query.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Mejores coincidencias arriba',
                    style: Theme.of(context).textTheme.labelLarge)),
          for (final section in sections.entries) ...[
            Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 3),
                child: Text(section.key,
                    style: Theme.of(context).textTheme.titleLarge)),
            for (final product in section.value)
              ProductStepper(
                  product: product,
                  quantity: quantities[product.name] ?? 0,
                  onQuantityChanged: (value) => setQuantity(product, value))
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
              onPressed: addCustomProduct,
              icon: const Icon(Icons.add),
              label: const Text('Agregar producto que no está en la lista')),
          const SizedBox(height: 14),
          TextField(
              controller: notes,
              maxLines: 3,
              decoration:
                  const InputDecoration(labelText: 'Notas para cocina')),
        ]));
  }
}

class _OrderEditorState2 extends State<OrderEditor> {
  late final TextEditingController table;
  late final TextEditingController notes;
  late final TextEditingController search;
  final Map<String, int> quantities = {};
  final List<Product> customProducts = [];
  final List<Product> initialProducts = [];
  bool saving = false;
  DateTime? scheduledFor;
  String? scheduledName;
  String? selectedCategory;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? productSubscription;

  @override
  void initState() {
    super.initState();
    table = TextEditingController(
        text: widget.initialLocation ??
            widget.initial?['tableLabel']?.toString() ??
            '');
    notes =
        TextEditingController(text: widget.initial?['notes']?.toString() ?? '');
    search = TextEditingController();
    scheduledFor = scheduledDate(widget.initial ?? const <String, dynamic>{});
    scheduledName = widget.initial?['scheduledName']?.toString();
    for (final item in (widget.initial?['items'] as List? ?? [])) {
      final name = item['name'].toString();
      quantities[name] = (item['quantity'] as num).toInt();
      initialProducts.add(Product(
          id: item['productId']?.toString() ?? productKey(name),
          name: name,
          price: (item['unitPrice'] as num).toDouble(),
          category: item['category']?.toString() ?? 'Extras'));
    }
    watchSharedProducts();
  }

  @override
  void dispose() {
    productSubscription?.cancel();
    table.dispose();
    notes.dispose();
    search.dispose();
    super.dispose();
  }

  /// Aplica los cambios del catálogo y luego la tarifa de la modalidad.
  List<Product> get products {
    final current = mergeCatalogWithOverrides(customProducts);
    final historicIds = <String>{};
    if (widget.initial != null) {
      for (final historic in initialProducts) {
        historicIds.add(historic.productId);
        current.removeWhere((product) =>
            product.productId == historic.productId ||
            product.name.toLowerCase() == historic.name.toLowerCase());
        current.add(historic);
      }
    }
    return [
        for (final product in current)
          Product(
              name: product.name,
              price: historicIds.contains(product.productId)
                  ? product.price
                  : priceForOrderLocation(product, table.text),
              category: product.category,
              description: product.description,
              id: product.id),
      ];
  }
  double get total => products.fold(
      0,
      (value, product) =>
          value + product.price * (quantities[product.name] ?? 0));
  List<String> get categories {
    final result = <String>[];
    for (final product in products) {
      if (!result.contains(product.category)) result.add(product.category);
    }
    return result;
  }

  String categoryEmoji(String category) {
    final value = normalized(category);
    if (value.contains('bebida')) return String.fromCharCode(0x2615);
    if (value.contains('extra')) return String.fromCharCode(0x2728);
    if (value.contains('tamal')) return '🫔';
    if (value.contains('chich')) return '🍖';
    if (value.contains('combo')) return '🍽️';
    if (value.contains('pan')) return '🍔';
    if (value.contains('extra')) return '☕';
    return '✨';
  }

  Widget categoryVisual(String category) {
    if (normalized(category).contains('tamal')) {
      return const Text('🫔', style: TextStyle(fontSize: 48));
    }
    return Text(categoryEmoji(category), style: const TextStyle(fontSize: 48));
  }

  Color categoryColor(int index) => const [
        Color(0xFFFFE2B8),
        Color(0xFFFFD9D2),
        Color(0xFFDDF0D9),
        Color(0xFFDDEBFF),
        Color(0xFFEADDF7),
        Color(0xFFFFE3ED),
      ][index % 6];

  void watchSharedProducts() {
    productSubscription = FirebaseFirestore.instance
        .collection('customProducts')
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      setState(() {
        customProducts
          ..clear()
          ..addAll(snapshot.docs.map((doc) {
            final data = doc.data();
            return Product(
                id: doc.id,
                name: data['name']?.toString() ?? 'Producto sin nombre',
                price: (data['price'] as num?)?.toDouble() ?? 0,
                category: data['category']?.toString() ?? 'Extras',
                description: data['description']?.toString(),
                active: data['active'] != false);
          }));
      });
    });
  }

  void setQuantity(Product product, int value) => setState(() {
        if (value <= 0)
          quantities.remove(product.name);
        else
          quantities[product.name] = value;
      });

  Future<void> addCustomProduct() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final amount = TextEditingController(text: '1');
    var category = 'Extras';
    await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('Agregar producto personalizado'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nombre')),
                TextField(
                    controller: price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        const InputDecoration(labelText: 'Precio en soles')),
                TextField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cantidad')),
                StatefulBuilder(
                    builder: (context, setDialogState) =>
                        DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration:
                              const InputDecoration(labelText: 'Categoría'),
                          items: categories
                              .map((item) => DropdownMenuItem(
                                  value: item, child: Text(item)))
                              .toList(),
                          onChanged: (value) => setDialogState(
                              () => category = value ?? category),
                        )),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () async {
                      final cleanName = name.text.trim();
                      final cleanPrice =
                          double.tryParse(price.text.replaceAll(',', '.'));
                      final cleanAmount = int.tryParse(amount.text);
                      if (cleanName.isEmpty ||
                          cleanPrice == null ||
                          cleanPrice <= 0 ||
                          cleanAmount == null ||
                          cleanAmount < 1) {
                        snack(context, 'Completa nombre, precio y cantidad.');
                        return;
                      }
                      final product = Product(
                          name: cleanName,
                          price: cleanPrice,
                          category: category);
                      try {
                        await FirebaseFirestore.instance
                            .collection('customProducts')
                            .doc(safeKey(cleanName))
                            .set({
                          'name': cleanName,
                          'price': cleanPrice,
                          'category': category,
                          'createdAt': FieldValue.serverTimestamp()
                        }, SetOptions(merge: true));
                        if (!mounted) return;
                        setState(() {
                          if (!products.any((item) =>
                              item.name.toLowerCase() ==
                              cleanName.toLowerCase()))
                            customProducts.add(product);
                          quantities[cleanName] = cleanAmount;
                        });
                        if (dialog.mounted) Navigator.pop(dialog);
                      } catch (error) {
                        snack(
                            context, 'No se pudo guardar el producto: $error');
                      }
                    },
                    child: const Text('Agregar')),
              ],
            ));
    name.dispose();
    price.dispose();
    amount.dispose();
  }

  Future<void> scheduleOrder() async {
    var chosenDate =
        scheduledFor ?? DateTime.now().add(const Duration(days: 1));
    final date = await showDatePicker(
        context: context,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDate: chosenDate);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(chosenDate));
    if (time == null || !mounted) return;
    final name = TextEditingController(text: scheduledName ?? '');
    final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
                title: const Text('Configurar recordatorio'),
                content: TextField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                        labelText: 'Nombre del cliente o referencia')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Confirmar'))
                ]));
    final when =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (accepted == true &&
        name.text.trim().isNotEmpty &&
        when.isAfter(DateTime.now())) {
      setState(() {
        scheduledFor = when;
        scheduledName = name.text.trim();
      });
      if (mounted)
        snack(context,
            'Recordatorio configurado para ${DateFormat('dd/MM · HH:mm', 'es_PE').format(when)}. Ahora guarda el pedido.');
    } else if (accepted == true && mounted) {
      snack(context, 'Indica un nombre y una fecha/hora futura.');
    }
    name.dispose();
  }

  Map<String, int> itemQuantities(Iterable<dynamic> rawItems) {
    final result = <String, int>{};
    for (final rawItem in rawItems) {
      if (rawItem is! Map) continue;
      final name = rawItem['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      result[name] = (rawItem['quantity'] as num?)?.toInt() ?? 0;
    }
    return result;
  }

  List<String> changesForAudit(List<dynamic> newItems, String location) {
    final previous = widget.initial;
    if (previous == null) return const [];
    final changes = <String>[];
    final before = itemQuantities(previous['items'] as List? ?? const []);
    final after = itemQuantities(newItems);
    for (final name in after.keys) {
      final oldQuantity = before[name];
      final newQuantity = after[name]!;
      if (oldQuantity == null) {
        changes.add('Agregó $newQuantity × $name');
      } else if (oldQuantity != newQuantity) {
        changes.add('$name: $oldQuantity → $newQuantity unidades');
      }
    }
    for (final name in before.keys) {
      if (!after.containsKey(name)) {
        changes.add('Quitó ${before[name]} × $name');
      }
    }
    if (location != orderLocation(previous)) {
      changes.add('Cambió ubicación a $location');
    }
    final previousNotes = readOrderText(previous, 'notes');
    final currentNotes = notes.text.trim();
    if (previousNotes != currentNotes) {
      changes.add(currentNotes.isEmpty
          ? 'Quitó las notas para cocina'
          : 'Actualizó las notas para cocina');
    }
    return changes;
  }

  Future<void> save() async {
    final location = table.text.trim();
    if (location.isEmpty || quantities.isEmpty) {
      snack(context, 'Indica mesa/tipo y al menos un producto.');
      return;
    }
    setState(() => saving = true);
    final items = products
        .where((product) => quantities.containsKey(product.name))
        .map((product) => {
              'name': product.name,
              'productId': product.productId,
              'category': product.category,
              'unitPrice': product.price,
              'quantity': quantities[product.name],
              'subtotal': product.price * quantities[product.name]!
            })
        .toList();
    final data = <String, dynamic>{
      'tableLabel': location,
      'customerName': widget.customerName ?? widget.initial?['customerName'],
      'customerAddress':
          widget.customerAddress ?? widget.initial?['customerAddress'],
      'customerReference':
          widget.customerReference ?? widget.initial?['customerReference'],
      'waiterName': widget.initial?['waiterName'] ?? widget.user.name,
      'createdBy': widget.initial?['createdBy'] ?? widget.user.name,
      'createdByAvatar':
          widget.initial?['createdByAvatar'] ?? widget.user.avatar,
      'notes': notes.text.trim(),
      'items': items,
      'total': total,
      'status': widget.initial?['status'] == 'closed' ? 'closed' : 'open',
      'scheduledFor': scheduledFor == null
          ? (widget.initial?['scheduledFor'])
          : Timestamp.fromDate(scheduledFor!),
      'scheduledName': scheduledName ?? widget.initial?['scheduledName'],
      'kitchenStatus': widget.initial?['kitchenStatus'] ?? 'pending',
      'updatedAt': FieldValue.serverTimestamp(),
    };
    try {
      final orders = FirebaseFirestore.instance.collection('orders');
      if (widget.orderId == null)
        await orders.add({...data, 'createdAt': FieldValue.serverTimestamp()});
      else {
        final changes = changesForAudit(items, location);
        if (changes.isNotEmpty) {
          data['auditTrail'] = FieldValue.arrayUnion([
            {
              'type': 'edit',
              'actorName': widget.user.name,
              'actorAvatar': widget.user.avatar,
              'at': Timestamp.now(),
              'changes': changes,
            }
          ]);
        }
        await orders.doc(widget.orderId).update(data);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => saving = false);
        snack(context, 'No se pudo guardar: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = normalized(search.text);
    final sorted = [...products]..sort(
        (a, b) => relevance(b.name, query).compareTo(relevance(a.name, query)));
    final visibleProducts = query.isNotEmpty
        ? sorted
        : selectedCategory == null
            ? <Product>[]
            : sorted
                .where((product) => product.category == selectedCategory)
                .toList();
    final sections = <String, List<Product>>{};
    for (final product in visibleProducts) {
      (sections[product.category] ??= []).add(product);
    }
    final selectedProducts = products
        .where((product) => (quantities[product.name] ?? 0) > 0)
        .toList();
    final selectedUnits = selectedProducts.fold<int>(
        0, (sum, product) => sum + (quantities[product.name] ?? 0));
    final locationLabel =
        table.text.trim().isEmpty ? 'Pedido' : table.text.trim();
    final locationIcon = switch (locationLabel) {
      'Para llevar' => Icons.shopping_bag,
      'Delivery' => Icons.delivery_dining,
      _ => Icons.table_restaurant,
    };
    final compactHeader = MediaQuery.sizeOf(context).width < 430;
    void returnToCategories() {
      setState(() {
        search.clear();
        selectedCategory = null;
      });
    }

    return PopScope(
      canPop: selectedCategory == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && selectedCategory != null) returnToCategories();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: selectedCategory == null,
          leading: selectedCategory == null
              ? null
              : IconButton(
                  tooltip: 'Ver categorías',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: returnToCategories,
                ),
          title: Text(
            widget.orderId == null
                ? (widget.reminderMode ? 'Recordatorio de pedido' : 'Nuevo pedido')
                : 'Editar pedido',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: compactHeader ? 122 : 168,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Chip(
                  avatar: Icon(locationIcon, size: 18),
                  label: Text(
                    locationLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              icon: const Icon(
                Icons.more_vert,
                color: CesarinColors.cream,
              ),
              onSelected: (value) {
                if (value == 'schedule') scheduleOrder();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'schedule',
                  child: ListTile(
                    leading: Icon(Icons.schedule),
                    title: Text('Configurar recordatorio'),
                  ),
                ),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                    onPressed: saving ||
                            (widget.reminderMode && scheduledFor == null)
                        ? null
                        : save,
                    child: Text(saving
                        ? 'Guardando...'
                        : '${scheduledFor == null
                                ? (widget.reminderMode
                                    ? 'Configura fecha y guarda'
                                    : 'Guardar')
                                : 'Guardar recordatorio'} · ${soles.format(total)}')))),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          if (widget.initial != null) AuditLine(data: widget.initial!),
          if (scheduledFor != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Chip(
                    avatar: const Icon(Icons.schedule, size: 18),
                    label: Text(
                        'Programado: ${DateFormat('dd/MM · HH:mm', 'es_PE').format(scheduledFor!)} · ${scheduledName ?? ''}'))),
          if (widget.reminderMode && scheduledFor == null)
            Card(
              color: CesarinColors.peach,
              child: ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: const Text('Define cuándo recordarlo'),
                subtitle: const Text('Elige fecha, hora y nombre de referencia.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: scheduleOrder,
              ),
            ),
          TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Buscar producto',
                  hintText: 'Ej.: tamales, cafés, chicharrón')),
          // El resumen se muestra en la vista de categorías. Así, al sumar el
          // primer producto no se desplaza la lista que el mesero está leyendo.
          if (selectedProducts.isNotEmpty &&
              selectedCategory == null &&
              query.isEmpty)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ExpansionTile(
                leading: const Icon(Icons.receipt_long),
                title: Text(
                  'Resumen previo · $selectedUnits ${selectedUnits == 1 ? 'producto' : 'productos'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text('Total: ${soles.format(total)} · Toca para revisar'),
                children: [
                  const Divider(height: 1),
                  for (final product in selectedProducts)
                    ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 15,
                        child: Text('${quantities[product.name]}'),
                      ),
                      title: Text(product.name),
                      trailing: Text(
                        soles.format(product.price * quantities[product.name]!),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Total: ${soles.format(total)}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (query.isEmpty && selectedCategory == null) ...[
            const SizedBox(height: 16),
            Text('Elige una categoría',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.22),
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final category = categories[index];
                return Semantics(
                  button: true,
                  label: 'Abrir categoría $category',
                  child: Material(
                    color: categoryColor(index),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(CesarinRadius.featured),
                        side: const BorderSide(
                            color: CesarinColors.outline, width: 1.2)),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => selectedCategory = category),
                      child: Padding(
                        padding: const EdgeInsets.all(CesarinSpacing.md),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              categoryVisual(category),
                              const SizedBox(height: 6),
                              Text(category,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                            ]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ] else ...[
            if (query.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('Mejores coincidencias arriba',
                      style: Theme.of(context).textTheme.labelLarge)),
            for (final section in sections.entries) ...[
              Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 3),
                  child: Text(section.key,
                      style: Theme.of(context).textTheme.titleLarge)),
              for (final product in section.value)
                ProductStepper(
                    product: product,
                    quantity: quantities[product.name] ?? 0,
                    onQuantityChanged: (value) => setQuantity(product, value)),
            ],
            if (visibleProducts.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                      child: Text('No hay productos en esta categoría.'))),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
              onPressed: addCustomProduct,
              icon: const Icon(Icons.add),
              label: const Text('Agregar producto que no está en la lista')),
          const SizedBox(height: 14),
          TextField(
              controller: notes,
              maxLines: 3,
              decoration:
                  const InputDecoration(labelText: 'Notas para cocina')),
        ]),
      ),
    );
  }
}

/*
class ProductStepper extends StatelessWidget { const ProductStepper({super.key, required this.product, required this.quantity, required this.onQuantityChanged}); final Product product; final int quantity; final ValueChanged<int> onQuantityChanged; @override Widget build(BuildContext context) => Card(child: ListTile(title: Text(product.name), subtitle: Text(soles.format(product.price)), trailing: SizedBox(width: 176, child: Row(children: [IconButton(iconSize: 38, onPressed: quantity == 0 ? null : () => onQuantityChanged(quantity - 1), icon: const Icon(Icons.remove_circle_outline)), SizedBox(width: 44, child: TextFormField(key: ValueKey('${product.name}-$quantity'), initialValue: '$quantity', textAlign: TextAlign.center, keyboardType: TextInputType.number, onFieldSubmitted: (v) => onQuantityChanged(int.tryParse(v) ?? quantity))), IconButton(iconSize: 38, onPressed: () => onQuantityChanged(quantity + 1), icon: const Icon(Icons.add_circle))])))); }

/*
class OrderDetail extends StatelessWidget { const OrderDetail({super.key, required this.doc, required this.user}); final QueryDocumentSnapshot<Map<String, dynamic>> doc; final AppUser user; @override Widget build(BuildContext context) { final data = doc.data(); return Scaffold(appBar: AppBar(title: Text(orderLocation(data))), body: ListView(padding: const EdgeInsets.all(14), children: [AuditLine(data: data), const Divider(), ...((data['items'] as List? ?? []).map((i) => ListTile(title: Text(i['name'].toString()), trailing: Text('${i['quantity']} × ${soles.format((i['unitPrice'] as num).toDouble())}')))), const SizedBox(height: 12), Text('Total: ${soles.format((data['total'] as num).toDouble())}', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 12), OrderControls(id: doc.id, data: data, user: user)])); } }
*/
*/
class ProductStepper extends StatefulWidget {
  const ProductStepper(
      {super.key,
      required this.product,
      required this.quantity,
      required this.onQuantityChanged});
  final Product product;
  final int quantity;
  final ValueChanged<int> onQuantityChanged;

  @override
  State<ProductStepper> createState() => _ProductStepperState();
}

class _ProductStepperState extends State<ProductStepper> {
  late final TextEditingController quantityController;

  @override
  void initState() {
    super.initState();
    quantityController = TextEditingController(text: '${widget.quantity}');
  }

  @override
  void didUpdateWidget(covariant ProductStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    final expected = '${widget.quantity}';
    if (quantityController.text != expected) {
      quantityController.value = TextEditingValue(
        text: expected,
        selection: TextSelection.collapsed(offset: expected.length),
      );
    }
  }

  void commitQuantity(String rawValue) {
    final parsed = int.tryParse(rawValue);
    if (parsed != null && parsed >= 0 && parsed != widget.quantity) {
      widget.onQuantityChanged(parsed);
    }
  }

  @override
  void dispose() {
    quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(CesarinSpacing.md),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stackControls = constraints.maxWidth < 430;
              final productInfo = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.product.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: CesarinColors.ink,
                        ),
                  ),
                  if (widget.product.description?.trim().isNotEmpty ==
                      true) ...[
                    const SizedBox(height: 3),
                    Text(widget.product.description!,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                  const SizedBox(height: CesarinSpacing.xxs),
                  Text(
                    soles.format(widget.product.price),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: CesarinColors.terracotta,
                        ),
                  ),
                ],
              );
              final controls = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Quitar ${widget.product.name}',
                    iconSize: 36,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(52, 52),
                      backgroundColor: CesarinColors.peach,
                    ),
                    onPressed: widget.quantity == 0
                        ? null
                        : () => widget.onQuantityChanged(widget.quantity - 1),
                    icon: const Icon(Icons.remove),
                  ),
                  const SizedBox(width: CesarinSpacing.xs),
                  SizedBox(
                    width: 72,
                    child: TextFormField(
                      key: ValueKey(widget.product.name),
                      controller: quantityController,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 6,
                        ),
                      ),
                      onChanged: commitQuantity,
                      onFieldSubmitted: commitQuantity,
                      onTapOutside: (_) {
                        commitQuantity(quantityController.text);
                        FocusManager.instance.primaryFocus?.unfocus();
                      },
                    ),
                  ),
                  const SizedBox(width: CesarinSpacing.xs),
                  IconButton(
                    tooltip: 'Agregar ${widget.product.name}',
                    iconSize: 36,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(52, 52),
                      backgroundColor: CesarinColors.gold,
                      foregroundColor: CesarinColors.espresso,
                    ),
                    onPressed: () =>
                        widget.onQuantityChanged(widget.quantity + 1),
                    icon: const Icon(Icons.add),
                  ),
                ],
              );

              if (stackControls) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    productInfo,
                    const SizedBox(height: CesarinSpacing.sm),
                    Align(alignment: Alignment.centerRight, child: controls),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: productInfo),
                  const SizedBox(width: CesarinSpacing.sm),
                  controls,
                ],
              );
            },
          ),
        ),
      );
}

class OrderDetail extends StatelessWidget {
  const OrderDetail({super.key, required this.doc, required this.user});
  final DocumentSnapshot<Map<String, dynamic>> doc;
  final AppUser user;
  Future<void> editOrder(
      BuildContext context, Map<String, dynamic> data) async {
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                OrderEditor(user: user, orderId: doc.id, initial: data)));
    if (saved != true || !context.mounted) return;
    final refreshed = await doc.reference.get();
    if (context.mounted && refreshed.exists) {
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) => OrderDetail(doc: refreshed, user: user)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = doc.data()!;
    final manager = user.role == 'manager';
    final editable = isActiveOrder(data) || manager;
    final marked = data['deleteRequested'] == true;
    return Scaffold(
      appBar: AppBar(title: Text(orderLocation(data)), actions: [
        if (editable)
          IconButton(
              tooltip: 'Editar pedido',
              onPressed: () => editOrder(context, data),
              icon: const Icon(Icons.edit)),
        PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (value) {
              if (value == 'delete') confirmOrderDelete(context, doc.id, data);
              if (value == 'mark') requestOrderDeletion(context, doc.id, user);
            },
            itemBuilder: (_) => [
                  if (manager)
                    const PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                            leading: Icon(Icons.delete_forever),
                            title: Text('Borrar pedido'))),
                  if (!manager && !marked)
                    const PopupMenuItem(
                        value: 'mark',
                        child: ListTile(
                            leading: Icon(Icons.delete_outline),
                            title: Text('Marcar para borrar')))
                ]),
      ]),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        AuditLine(data: data),
        if ((data['auditTrail'] as List? ?? []).isNotEmpty)
          OrderAuditHistory(data: data),
        if (marked)
          const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Chip(
                  avatar: Icon(Icons.delete_outline, size: 18),
                  label: Text('Marcado para borrar'))),
        if (usesCustomerDetails(data))
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(orderLocation(data),
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                            'Nombre: ${readOrderText(data, 'customerName').isEmpty ? 'Sin registrar' : readOrderText(data, 'customerName')}'),
                        Text(
                            'Dirección: ${readOrderText(data, 'customerAddress').isEmpty ? 'Sin registrar' : readOrderText(data, 'customerAddress')}'),
                        Text(
                            'Referencia: ${readOrderText(data, 'customerReference').isEmpty ? 'Sin registrar' : readOrderText(data, 'customerReference')}')
                      ]))),
        if (hasMissingCustomerDetails(data))
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                  onPressed: () async {
                    final saved = await completeMissingCustomerDetails(
                        context, doc.id, data);
                    if (saved && context.mounted) {
                      Navigator.pop(context);
                      snack(context, 'Datos del pedido guardados.');
                    }
                  },
                  icon: const Icon(Icons.edit_location_alt_outlined),
                  label: const Text('Completar datos del pedido'))),
        if (readOrderText(data, 'notes').isNotEmpty)
          Card(
              color: CesarinColors.peach,
              child: ListTile(
                  leading: const Icon(Icons.sticky_note_2_outlined),
                  title: const Text('Notas para cocina'),
                  subtitle: Text(readOrderText(data, 'notes')))),
        const Divider(),
        ...((data['items'] as List? ?? []).map((i) => ListTile(
            title: Text(i['name'].toString()),
            trailing: Text(
                '${i['quantity']} × ${soles.format((i['unitPrice'] as num).toDouble())}')))),
        const SizedBox(height: 12),
        Text('Total: ${soles.format((data['total'] as num).toDouble())}',
            style: Theme.of(context).textTheme.titleLarge),
        if (data['status'] == 'closed') ...[
          const SizedBox(height: 12),
          PaymentTracking(data: data),
        ],
        const SizedBox(height: 12),
        OrderControls(id: doc.id, data: data, user: user),
      ]),
    );
  }
}

Future<bool> completeMissingCustomerDetails(
    BuildContext context, String orderId, Map<String, dynamic> data) async {
  final name = TextEditingController(text: readOrderText(data, 'customerName'));
  final address =
      TextEditingController(text: readOrderText(data, 'customerAddress'));
  final reference =
      TextEditingController(text: readOrderText(data, 'customerReference'));
  final missingName = name.text.trim().isEmpty;
  final missingAddress = address.text.trim().isEmpty;
  final missingReference = reference.text.trim().isEmpty;
  final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
            title: const Text('Completar datos del pedido'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              if (missingName)
                TextField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration:
                        const InputDecoration(labelText: 'Nombre (opcional)')),
              if (missingName) const SizedBox(height: 10),
              if (missingAddress)
                TextField(
                    controller: address,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                        labelText: 'Dirección (opcional)')),
              if (missingAddress) const SizedBox(height: 10),
              if (missingReference)
                TextField(
                    controller: reference,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                        labelText: 'Referencia (opcional)',
                        hintText: 'Ej.: puerta verde, frente al parque')),
            ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: const Text('Cancelar')),
              FilledButton(
                  onPressed: () async {
                    await FirebaseFirestore.instance
                        .collection('orders')
                        .doc(orderId)
                        .update({
                      if (missingName && name.text.trim().isNotEmpty)
                        'customerName': name.text.trim(),
                      if (missingAddress && address.text.trim().isNotEmpty)
                        'customerAddress': address.text.trim(),
                      if (missingReference && reference.text.trim().isNotEmpty)
                        'customerReference': reference.text.trim(),
                      'updatedAt': FieldValue.serverTimestamp(),
                    });
                    if (dialog.mounted) Navigator.pop(dialog, true);
                  },
                  child: const Text('Guardar')),
            ],
          ));
  name.dispose();
  address.dispose();
  reference.dispose();
  return saved == true;
}

class AuditLine extends StatelessWidget {
  const AuditLine({super.key, required this.data});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                'Creó: ${creator(data)} · ${formatTimestamp(data['createdAt'])}'),
            if (data['chargedBy'] != null)
              Text(
                  'Cobró: ${collector(data)} · ${formatTimestamp(data['closedAt'])}'),
            if (data['amountReceived'] is num)
              Text(
                  'Recibió: ${soles.format((data['amountReceived'] as num).toDouble())} · Vuelto: ${soles.format(((data['changeDue'] as num?) ?? 0).toDouble())}'),
            if (data['reopenedBy'] != null)
              Text(
                  'Reabrió: ${firstName(data['reopenedBy'])} · ${formatTimestamp(data['reopenedAt'])}'),
            if (data['previousChargedBy'] != null)
              Text(
                  'Cobro anterior: ${firstName(data['previousChargedBy'])} · ${formatTimestamp(data['previousClosedAt'])}'),
            if (data['previousAmountReceived'] is num)
              Text(
                  'Cobro anterior — recibió: ${soles.format((data['previousAmountReceived'] as num).toDouble())} · vuelto: ${soles.format(((data['previousChangeDue'] as num?) ?? 0).toDouble())}'),
            if (data['readyAt'] != null)
              Text('Pedido listo: ${formatTimestamp(data['readyAt'])}')
          ])));
}

class OrderAuditHistory extends StatelessWidget {
  const OrderAuditHistory({super.key, required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final entries = (data['auditTrail'] as List? ?? [])
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList()
      ..sort((left, right) {
        final leftAt = left['at'];
        final rightAt = right['at'];
        final leftDate = leftAt is Timestamp
            ? leftAt.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);
        final rightDate = rightAt is Timestamp
            ? rightAt.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);
        return rightDate.compareTo(leftDate);
      });
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.history),
        title: Text('Historial de correcciones (${entries.length})'),
        subtitle: const Text('Cambios registrados en este pedido'),
        children: entries
            .map((entry) {
              final changes = (entry['changes'] as List? ?? [])
                  .map((change) => change.toString())
                  .toList();
              final editor = firstName(entry['actorName']);
              return ListTile(
                leading: CircleAvatar(
                    radius: 18,
                    child: Text(editor.isEmpty ? '?' : editor[0].toUpperCase())),
                title: Text('Editó: $editor'),
                subtitle: Text(
                    '${formatTimestamp(entry['at'])}${changes.isEmpty ? '' : '\n${changes.map((change) => '• $change').join('\n')}'}'),
                isThreeLine: changes.length > 1,
              );
            })
            .toList(),
      ),
    );
  }
}

class PaymentTracking extends StatelessWidget {
  const PaymentTracking({super.key, required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final received = data['amountReceived'];
    final change = data['changeDue'];
    final hasCashTracking = received is num;
    return Card(
      color: CesarinColors.peach,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.receipt_long_outlined),
            const SizedBox(width: 8),
            Text('Registro de cobro',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Text('Método: ${data['paymentMethod']?.toString() ?? 'Sin registrar'}'),
          if (hasCashTracking) ...[
            Text('Recibido: ${soles.format(received.toDouble())}'),
            Text('Vuelto entregado: ${soles.format((change is num ? change : 0).toDouble())}'),
          ] else
            const Text('No se registró monto recibido para este cobro.'),
        ]),
      ),
    );
  }
}

class ManagerHome extends StatefulWidget {
  const ManagerHome({super.key, required this.user});
  final AppUser user;
  @override
  State<ManagerHome> createState() => _ManagerHomeState2();
}

class _ManagerHomeState extends State<ManagerHome> {
  DateTime day = dateOnly(DateTime.now());
  Future<void> pickDay() async {
    final picked = await showDatePicker(
        context: context,
        firstDate: DateTime(2024),
        lastDate: DateTime.now(),
        initialDate: day);
    if (picked != null) setState(() => day = dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: UserTitle(user: widget.user, label: 'Gerencia'),
          actions: [
            Link(
                uri: Uri.parse(sheetsUrl),
                target: LinkTarget.blank,
                builder: (context, followLink) => IconButton(
                    tooltip: 'Abrir análisis en Google Sheets',
                    onPressed: followLink,
                    icon: const Icon(Icons.table_chart))),
            IconButton(
                tooltip: 'Solicitudes de acceso',
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ApprovalScreen())),
                icon: const Icon(Icons.manage_accounts)),
            IconButton(
                onPressed: pickDay, icon: const Icon(Icons.calendar_month)),
            IconButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                icon: const Icon(Icons.logout))
          ]),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('orders').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return ErrorView(error: snapshot.error);
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs
                .where((d) => sameDay(orderDate(d.data()), day))
                .toList()
              ..sort(compareNewest);
            final closed =
                docs.where((d) => d.data()['status'] == 'closed').toList();
            final open =
                docs.where((d) => d.data()['status'] == 'open').toList();
            final analysis = SalesAnalysis.fromOrders(closed);
            final total = closed.fold<double>(
                0, (v, d) => v + (d.data()['total'] as num).toDouble());
            return ListView(padding: const EdgeInsets.all(12), children: [
              DayNavigator(day: day, onChanged: (d) => setState(() => day = d)),
              Text('Análisis del día',
                  style: Theme.of(context).textTheme.titleLarge),
              Wrap(spacing: 8, runSpacing: 8, children: [
                Metric(label: 'Ventas cerradas', value: soles.format(total)),
                Metric(label: 'Pedidos abiertos', value: '${open.length}'),
                Metric(
                    label: 'Producto más vendido',
                    value: analysis.topProductLabel)
              ]),
              const SizedBox(height: 14),
              Text('Pedidos abiertos',
                  style: Theme.of(context).textTheme.titleLarge),
              ...open.map((d) => OrderCard(
                  doc: d, user: widget.user, mode: OrderMode.kitchen)),
              ClosedOrdersSection(orders: closed, user: widget.user),
              const SizedBox(height: 14),
              Text('Productos más vendidos',
                  style: Theme.of(context).textTheme.titleLarge),
              ...analysis.topProducts.map((x) => ListTile(
                  title: Text(x.name), trailing: Text('${x.quantity} und.')))
            ]);
          }));
}

class _ManagerHomeState2 extends State<ManagerHome> {
  DateTime day = dateOnly(DateTime.now());
  OrderListFilter filter = OrderListFilter.newest;
  Future<void> openSheets() async {
    try {
      final opened = await openExternalUrl(sheetsUrl);
      if (!opened && mounted) snack(context, 'No se pudo abrir Google Sheets.');
    } catch (error) {
      if (mounted) snack(context, 'No se pudo abrir Google Sheets: $error');
    }
  }

  Future<void> announceUpdate() async {
    try {
      await FirebaseFirestore.instance
          .collection('appConfig')
          .doc('version')
          .set({
        'version': appVersion,
        'announcedAt': FieldValue.serverTimestamp()
      });
      if (mounted)
        snack(context, 'Aviso de versión enviado a los usuarios conectados.');
    } catch (error) {
      if (mounted) snack(context, 'No se pudo enviar el aviso: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: UserTitle(user: widget.user, label: 'Gerencia'),
            actions: [
              PopupMenuButton<String>(
                  tooltip: 'Más opciones',
                  onSelected: (value) {
                    if (value == 'announce') announceUpdate();
                  },
                  itemBuilder: (context) => const [
                        PopupMenuItem(
                            value: 'announce',
                            child: ListTile(
                                leading: Icon(Icons.campaign_outlined),
                                title: Text('Avisar nueva versión')))
                      ]),
            ]),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('orders').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return ErrorView(error: snapshot.error);
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final allOrders = snapshot.data!.docs;
            final docs = allOrders
                .where((doc) => sameDay(orderDisplayDate(doc.data()), day))
                .toList();
            final closed =
                docs.where((doc) => doc.data()['status'] == 'closed').toList();
            final open =
                docs.where((doc) => isActiveOrder(doc.data())).toList();
            final analysis = SalesAnalysis.fromOrders(closed);
            final total = closed.fold<double>(
                0,
                (value, doc) =>
                    value + (doc.data()['total'] as num? ?? 0).toDouble());
            final deleteRequests = allOrders
                .where((doc) => doc.data()['deleteRequested'] == true)
                .length;
            return ListView(padding: const EdgeInsets.all(16), children: [
              DayNavigator(
                  day: day,
                  allowFuture: true,
                  onChanged: (value) => setState(() => day = value)),
              const SizedBox(height: 8),
              Text('Resumen del día',
                  style: Theme.of(context).textTheme.titleLarge),
              Wrap(spacing: 8, runSpacing: 8, children: [
                Metric(label: 'Ventas cerradas', value: soles.format(total)),
                Metric(label: 'Pedidos abiertos', value: '${open.length}'),
                Metric(
                    label: 'Producto más vendido',
                    value: analysis.topProductLabel)
              ]),
              const SizedBox(height: 20),
              Text('Operación',
                  style: Theme.of(context).textTheme.titleLarge),
              ManagerHubCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'Pedidos del día',
                  subtitle: '${open.length} abiertos · ${closed.length} cerrados',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ManagerOrdersScreen(user: widget.user, initialDay: day)))),
              ManagerHubCard(
                  icon: Icons.schedule_outlined,
                  title: 'Recordatorio de pedido',
                  subtitle: 'Anota un pedido para una fecha y hora futura',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderStart(user: widget.user, isReminder: true)))),
              ManagerHubCard(
                  icon: Icons.notifications_active_outlined,
                  title: 'Registrar demanda no atendida',
                  subtitle: 'Anota en segundos lo que un cliente solicitó',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DemandLogScreen(user: widget.user, initialDay: day)))),
              ManagerHubCard(
                  icon: Icons.delete_outline,
                  title: 'Pedidos marcados para borrar',
                  subtitle: deleteRequests == 0 ? 'No hay solicitudes pendientes' : '$deleteRequests solicitud(es) por revisar',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ManagerOrdersScreen(user: widget.user, initialDay: day, focusDeletionRequests: true)))),
              const SizedBox(height: 20),
              Text('Administración',
                  style: Theme.of(context).textTheme.titleLarge),
              ManagerHubCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'Administrar productos',
                  subtitle: 'Cambiar precios, nombres y disponibilidad',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductCatalogManager(user: widget.user)))),
              ManagerHubCard(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Equipo y accesos',
                  subtitle: 'Aprobar usuarios y gestionar sus roles',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApprovalScreen()))),
              const SizedBox(height: 20),
              Text('Análisis', style: Theme.of(context).textTheme.titleLarge),
              ManagerHubCard(
                  icon: Icons.insights_outlined,
                  title: 'Ventas y tendencias',
                  subtitle: 'Productos vendidos y mapa de calor',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ManagerAnalysisScreen(user: widget.user, initialDay: day)))),
              Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 28),
                  child: FilledButton.tonalIcon(
                      onPressed: openSheets,
                      icon: const Icon(Icons.table_chart),
                      label: const Text('Abrir análisis en Google Sheets'))),
            ]);
          },
        ),
      );
}

class ManagerHubCard extends StatelessWidget {
  const ManagerHubCard({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 10),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          leading: CircleAvatar(
              backgroundColor: CesarinColors.gold.withValues(alpha: 0.28),
              child: Icon(icon, color: CesarinColors.espresso)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle)),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
}

class ManagerOrdersScreen extends StatefulWidget {
  const ManagerOrdersScreen({super.key, required this.user, required this.initialDay, this.focusDeletionRequests = false});
  final AppUser user;
  final DateTime initialDay;
  final bool focusDeletionRequests;

  @override
  State<ManagerOrdersScreen> createState() => _ManagerOrdersScreenState();
}

class _ManagerOrdersScreenState extends State<ManagerOrdersScreen> {
  late DateTime day = widget.initialDay;
  OrderListFilter filter = OrderListFilter.newest;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pedidos del día'), actions: [
          OrderFilterMenu(value: filter, onSelected: (value) => setState(() => filter = value))
        ]),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('orders').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return ErrorView(error: snapshot.error);
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final allOrders = snapshot.data!.docs;
            final docs = applyOrderFilter(
                allOrders.where((doc) => sameDay(orderDisplayDate(doc.data()), day)),
                widget.user,
                filter);
            final open = docs.where((doc) => isActiveOrder(doc.data())).toList();
            final closed = docs.where((doc) => doc.data()['status'] == 'closed').toList();
            final requests = allOrders.where((doc) => doc.data()['deleteRequested'] == true).toList();
            return ListView(padding: const EdgeInsets.all(12), children: [
              DayNavigator(day: day, allowFuture: true, onChanged: (value) => setState(() => day = value)),
              if (widget.focusDeletionRequests || requests.isNotEmpty)
                DeletionRequestsSection(orders: requests, user: widget.user),
              const SizedBox(height: 8),
              Text('Pedidos abiertos (${open.length})', style: Theme.of(context).textTheme.titleLarge),
              if (open.isEmpty)
                const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('No hay pedidos abiertos para este día.')),
              ...open.map((doc) => ImprovedOrderCard(doc: doc, user: widget.user, mode: OrderMode.kitchen)),
              ClosedOrdersSection(orders: closed, user: widget.user),
              const SizedBox(height: 24),
            ]);
          },
        ),
      );
}

class ManagerAnalysisScreen extends StatefulWidget {
  const ManagerAnalysisScreen({super.key, required this.user, required this.initialDay});
  final AppUser user;
  final DateTime initialDay;

  @override
  State<ManagerAnalysisScreen> createState() => _ManagerAnalysisScreenState();
}

class _ManagerAnalysisScreenState extends State<ManagerAnalysisScreen> {
  late DateTime day = widget.initialDay;

  Future<void> openSheets() async {
    final opened = await openExternalUrl(sheetsUrl);
    if (!opened && mounted) snack(context, 'No se pudo abrir Google Sheets.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ventas y tendencias')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('orders').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return ErrorView(error: snapshot.error);
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final allOrders = snapshot.data!.docs;
            final closed = allOrders.where((doc) => doc.data()['status'] == 'closed' && sameDay(orderDisplayDate(doc.data()), day)).toList();
            final analysis = SalesAnalysis.fromOrders(closed);
            final total = closed.fold<double>(0, (sum, doc) => sum + (doc.data()['total'] as num? ?? 0).toDouble());
            return ListView(padding: const EdgeInsets.all(12), children: [
              DayNavigator(day: day, allowFuture: true, onChanged: (value) => setState(() => day = value)),
              FilledButton.tonalIcon(onPressed: openSheets, icon: const Icon(Icons.table_chart), label: const Text('Abrir análisis en Google Sheets')),
              const SizedBox(height: 14),
              Text('Análisis del día', style: Theme.of(context).textTheme.titleLarge),
              Wrap(spacing: 8, runSpacing: 8, children: [
                Metric(label: 'Ventas cerradas', value: soles.format(total)),
                Metric(label: 'Producto más vendido', value: analysis.topProductLabel),
              ]),
              const SizedBox(height: 14),
              SalesHeatMap(orders: allOrders),
              const SizedBox(height: 14),
              Text('Productos más vendidos', style: Theme.of(context).textTheme.titleLarge),
              if (analysis.topProducts.isEmpty)
                const Padding(padding: EdgeInsets.all(14), child: Text('Aún no hay ventas cerradas este día.')),
              ...analysis.topProducts.map((item) => ListTile(leading: const Icon(Icons.shopping_bag_outlined), title: Text(item.name), trailing: Text('${item.quantity} und.'))),
              const SizedBox(height: 28),
            ]);
          },
        ),
      );
}

class DemandLogScreen extends StatefulWidget {
  const DemandLogScreen({super.key, required this.user, required this.initialDay});
  final AppUser user;
  final DateTime initialDay;

  @override
  State<DemandLogScreen> createState() => _DemandLogScreenState();
}

class _DemandLogScreenState extends State<DemandLogScreen> {
  late DateTime day = widget.initialDay;

  String get dayKey => DateFormat('yyyy-MM-dd').format(day);

  List<Product> productsFromSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final overrides = snapshot.docs.map((doc) {
      final data = doc.data();
      return Product(
          id: doc.id,
          name: data['name']?.toString() ?? 'Producto sin nombre',
          price: (data['price'] as num?)?.toDouble() ?? 0,
          category: data['category']?.toString() ?? 'Extras',
          description: data['description']?.toString(),
          active: data['active'] != false);
    });
    return mergeCatalogWithOverrides(overrides).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> registerDemand(List<Product> products) async {
    if (products.isEmpty) {
      snack(context, 'Primero registra al menos un producto activo en el menú.');
      return;
    }
    var selected = products.first;
    final quantity = TextEditingController(text: '1');
    final note = TextEditingController();
    final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
              title: const Text('Demanda no atendida'),
              content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Registra solo el producto que el cliente pidió y no se pudo atender.'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                    initialValue: selected.category,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: (products.map((item) => item.category).toSet().toList()..sort())
                        .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                        .toList(),
                    onChanged: (category) => setDialogState(() {
                      selected = products.firstWhere((item) => item.category == category);
                    })),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                    value: selected.productId,
                    decoration: const InputDecoration(labelText: 'Producto solicitado'),
                    items: products.where((item) => item.category == selected.category).map((item) => DropdownMenuItem(value: item.productId, child: Text(item.name))).toList(),
                    onChanged: (id) => setDialogState(() {
                      selected = products.firstWhere((item) => item.productId == id);
                    })),
                const SizedBox(height: 10),
                TextField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cantidad solicitada', helperText: 'Por defecto: 1')),
                TextField(
                    controller: note,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Nota opcional')),
              ])),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancelar')),
                FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Registrar')),
              ],
            )));
    final cleanQuantity = int.tryParse(quantity.text.trim()) ?? 0;
    final cleanNote = note.text.trim();
    quantity.dispose();
    note.dispose();
    if (accepted != true) return;
    if (cleanQuantity <= 0) {
      if (mounted) snack(context, 'Indica una cantidad válida.');
      return;
    }
    try {
      await FirebaseFirestore.instance.collection('unmetDemand').add({
        'productId': selected.productId,
        'productName': selected.name,
        'category': selected.category,
        'quantity': cleanQuantity,
        'estimatedUnitPrice': selected.price,
        'note': cleanNote,
        'dayKey': dayKey,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': widget.user.name,
        'createdByUid': widget.user.uid,
      });
      if (mounted) snack(context, 'Demanda registrada.');
    } catch (error) {
      if (mounted) snack(context, 'No se pudo registrar: $error');
    }
  }

  Future<void> deleteDemand(String id, String label) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('¿Eliminar registro?'),
              content: Text('Se eliminará el registro de demanda: $label.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancelar')),
                FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Eliminar')),
              ],
            ));
    if (confirmed != true) return;
    await FirebaseFirestore.instance.collection('unmetDemand').doc(id).delete();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Demanda no atendida')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('customProducts').snapshots(),
          builder: (context, productsSnapshot) {
            if (productsSnapshot.hasError) return ErrorView(error: productsSnapshot.error);
            if (!productsSnapshot.hasData) return const Center(child: CircularProgressIndicator());
            final products = productsFromSnapshot(productsSnapshot.data!);
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('unmetDemand').where('dayKey', isEqualTo: dayKey).snapshots(),
              builder: (context, demandSnapshot) {
                if (demandSnapshot.hasError) return ErrorView(error: demandSnapshot.error);
                if (!demandSnapshot.hasData) return const Center(child: CircularProgressIndicator());
                final entries = demandSnapshot.data!.docs.toList()
                  ..sort((a, b) => orderDate(b.data()).compareTo(orderDate(a.data())));
                final units = entries.fold<int>(0, (sum, doc) => sum + ((doc.data()['quantity'] as num?)?.toInt() ?? 0));
                return ListView(padding: const EdgeInsets.all(16), children: [
                  DayNavigator(day: day, allowFuture: true, onChanged: (value) => setState(() => day = value)),
                  const Text('Usa este registro cuando un cliente pida algo que no se pudo vender. No cambia las ventas ni los pedidos.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(onPressed: () => registerDemand(products), icon: const Icon(Icons.add_alert), label: const Text('Registrar demanda')),
                  const SizedBox(height: 18),
                  Text('Registrado: $units unidad(es)', style: Theme.of(context).textTheme.titleLarge),
                  if (entries.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Text('No hay demanda no atendida registrada para este día.')),
                  ...entries.map((doc) {
                    final data = doc.data();
                    final qty = (data['quantity'] as num?)?.toInt() ?? 0;
                    final note = data['note']?.toString().trim() ?? '';
                    return Card(child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_search_outlined)),
                      title: Text('$qty × ${data['productName'] ?? 'Producto'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${data['category'] ?? 'Sin categoría'}${note.isEmpty ? '' : ' · $note'}'),
                      trailing: IconButton(tooltip: 'Eliminar registro', onPressed: () => deleteDemand(doc.id, '${data['productName'] ?? 'producto'} ($qty)'), icon: const Icon(Icons.delete_outline)),
                    ));
                  }),
                  const SizedBox(height: 28),
                ]);
              },
            );
          },
        ),
      );
}

/// Pantalla exclusiva de Gerencia para mantener el catálogo sin editar código.
class ProductCatalogManager extends StatelessWidget {
  const ProductCatalogManager({super.key, required this.user});
  final AppUser user;

  Future<void> editProduct(BuildContext context, [Product? existing]) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final price = TextEditingController(
        text: existing == null ? '' : existing.price.toStringAsFixed(2));
    final description = TextEditingController(text: existing?.description ?? '');
    final options = <String>{
      ...catalog.map((product) => product.category),
      if (existing != null) existing.category,
    }.toList()
      ..sort();
    var category = existing?.category ?? 'Extras';
    final isNew = existing == null;
    final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
                title: Text(isNew ? 'Nuevo producto' : 'Editar producto'),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nombre')),
                  TextField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(labelText: 'Precio en soles')),
                  StatefulBuilder(
                      builder: (context, setDialogState) =>
                          DropdownButtonFormField<String>(
                              initialValue: category,
                              decoration:
                                  const InputDecoration(labelText: 'Categoría'),
                              items: options
                                  .map((item) => DropdownMenuItem(
                                      value: item, child: Text(item)))
                                  .toList(),
                              onChanged: (value) => setDialogState(
                                  () => category = value ?? category))),
                  TextField(
                      controller: description,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                          labelText: 'Descripción (opcional)',
                          hintText: 'Ej.: incluye camote y sarsa')),
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Guardar')),
                ]));
    if (accepted != true) {
      name.dispose();
      price.dispose();
      description.dispose();
      return;
    }
    final cleanName = name.text.trim();
    final cleanPrice = double.tryParse(price.text.replaceAll(',', '.'));
    final cleanDescription = description.text.trim();
    name.dispose();
    price.dispose();
    description.dispose();
    if (cleanName.isEmpty || cleanPrice == null || cleanPrice <= 0) {
      if (context.mounted) snack(context, 'Indica un nombre y precio válido.');
      return;
    }
    final id = existing?.productId ??
        FirebaseFirestore.instance.collection('customProducts').doc().id;
    try {
      await FirebaseFirestore.instance.collection('customProducts').doc(id).set({
        'name': cleanName,
        'price': cleanPrice,
        'category': category,
        'description': cleanDescription,
        'active': true,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.name,
        if (isNew) 'createdAt': FieldValue.serverTimestamp(),
        if (!isNew) 'baseProduct': catalog.any((product) => product.productId == id),
      }, SetOptions(merge: true));
      if (context.mounted) snack(context, 'Producto guardado.');
    } catch (error) {
      if (context.mounted) snack(context, 'No se pudo guardar: $error');
    }
  }

  Future<void> setActive(
      BuildContext context, Product product, bool active) async {
    if (!active) {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
                  title: const Text('¿Desactivar producto?'),
                  content: Text(
                      '${product.name} dejará de aparecer al tomar pedidos. Las ventas anteriores y sus métricas se conservarán.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialog, false),
                        child: const Text('Cancelar')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: const Text('Desactivar')),
                  ]));
      if (confirmed != true) return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('customProducts')
          .doc(product.productId)
          .set({
        'name': product.name,
        'price': product.price,
        'category': product.category,
        'description': product.description ?? '',
        'active': active,
        'baseProduct': catalog
            .any((baseProduct) => baseProduct.productId == product.productId),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.name,
      }, SetOptions(merge: true));
      if (context.mounted) {
        snack(context, active ? 'Producto reactivado.' : 'Producto desactivado.');
      }
    } catch (error) {
      if (context.mounted) snack(context, 'No se pudo actualizar: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Administrar productos')),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => editProduct(context),
            icon: const Icon(Icons.add),
            label: const Text('Nuevo producto')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('customProducts')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return ErrorView(error: snapshot.error);
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final overrides = snapshot.data!.docs
                  .map((doc) {
                    final data = doc.data();
                    return Product(
                        id: doc.id,
                        name: data['name']?.toString() ?? 'Producto sin nombre',
                        price: (data['price'] as num?)?.toDouble() ?? 0,
                        category: data['category']?.toString() ?? 'Extras',
                        description: data['description']?.toString(),
                        active: data['active'] != false);
                  })
                  .toList();
              final active = mergeCatalogWithOverrides(overrides)
                ..sort((a, b) => a.name.compareTo(b.name));
              final inactive = overrides
                  .where((product) => !product.active)
                  .toList()
                ..sort((a, b) => a.name.compareTo(b.name));
              Widget item(Product product, {bool isInactive = false}) => Card(
                      child: ListTile(
                    enabled: !isInactive,
                    title: Text(product.name),
                    subtitle: Text(
                        '${product.category}${product.description == null || product.description!.isEmpty ? '' : ' · ${product.description}'}'),
                    trailing: Wrap(spacing: 2, children: [
                      Text(soles.format(product.price),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      IconButton(
                          tooltip: isInactive ? 'Reactivar producto' : 'Editar producto',
                          onPressed: () => isInactive
                              ? setActive(context, product, true)
                              : editProduct(context, product),
                          icon: Icon(isInactive ? Icons.undo : Icons.edit)),
                      if (!isInactive)
                        IconButton(
                            tooltip: 'Desactivar producto',
                            onPressed: () => setActive(context, product, false),
                            icon: const Icon(Icons.visibility_off_outlined)),
                    ]),
                  ));
              return ListView(padding: const EdgeInsets.all(12), children: [
                Text('Productos activos',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                const Text(
                    'Los cambios aplican a pedidos nuevos. Las órdenes anteriores conservan su precio y detalle.'),
                const SizedBox(height: 8),
                ...active.map((product) => item(product)),
                if (inactive.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Productos desactivados (${inactive.length})',
                      style: Theme.of(context).textTheme.titleLarge),
                  ...inactive
                      .map((product) => item(product, isInactive: true)),
                ],
                const SizedBox(height: 90),
              ]);
            }),
      );
}

class DeletionRequestsSection extends StatelessWidget {
  const DeletionRequestsSection(
      {super.key, required this.orders, required this.user});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> orders;
  final AppUser user;
  @override
  Widget build(BuildContext context) {
    orders.sort(compareNewest);
    return Card(
      color: orders.isEmpty ? Colors.grey.shade50 : Colors.orange.shade50,
      child: ExpansionTile(
        initiallyExpanded: orders.isNotEmpty,
        leading: Icon(Icons.delete_outline,
            color: orders.isEmpty ? Colors.grey : Colors.deepOrange),
        title: Text('Marcados para borrar (${orders.length})'),
        children: orders.isEmpty
            ? const [
                Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('No hay solicitudes pendientes.'))
              ]
            : orders.map((doc) {
                final data = doc.data();
                return ListTile(
                  leading: const Icon(Icons.warning_amber_rounded),
                  title: Text(
                      '${orderLocation(data)} · ${soles.format(((data['total'] as num?) ?? 0).toDouble())}'),
                  subtitle: Text(
                      'Solicitó: ${data['deleteRequestedBy'] ?? 'Sin dato'} · ${formatTimestamp(data['deleteRequestedAt'])}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => OrderDetail(doc: doc, user: user))),
                );
              }).toList(),
      ),
    );
  }
}

class SalesHeatMap extends StatefulWidget {
  const SalesHeatMap({super.key, required this.orders});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> orders;

  @override
  State<SalesHeatMap> createState() => _SalesHeatMapState();
}

class _SalesHeatMapState extends State<SalesHeatMap> {
  late int selectedYear;

  @override
  void initState() {
    super.initState();
    selectedYear = DateTime.now().year;
  }

  List<int> get availableYears {
    final years = <int>{DateTime.now().year};
    for (final doc in widget.orders) {
      final data = doc.data();
      if (data['status'] == 'closed') years.add(orderDate(data).year);
    }
    final result = years.toList()..sort((a, b) => b.compareTo(a));
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final dailySales = <String, double>{};
    for (final doc in widget.orders) {
      final data = doc.data();
      final date = orderDate(data);
      if (data['status'] == 'closed' && date.year == selectedYear) {
        final key = DateFormat('yyyy-MM-dd').format(date);
        dailySales[key] =
            (dailySales[key] ?? 0) + (data['total'] as num? ?? 0).toDouble();
      }
    }
    final maximum = dailySales.values
        .fold<double>(0, (value, sale) => sale > value ? sale : value);
    return Card(
        child: ExpansionTile(
            title: Row(children: [
              const Expanded(child: Text('Mapa de calor de ventas')),
              DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                value: selectedYear,
                items: availableYears
                    .map((year) => DropdownMenuItem(
                        value: year, child: Text('$year')))
                    .toList(),
                onChanged: (year) {
                  if (year != null) setState(() => selectedYear = year);
                },
              ))
            ]),
            subtitle: const Text('Blanco = sin ventas · rojo = mayor venta'),
            children: [
          for (var month = 1; month <= 12; month++)
            _month(context, selectedYear, month, dailySales, maximum)
        ]));
  }

  Widget _month(BuildContext context, int year, int month,
      Map<String, double> dailySales, double maximum) {
    final first = DateTime(year, month, 1);
    final days = DateTime(year, month + 1, 0).day;
    final cells = <Widget>[
      for (var i = 0; i < first.weekday - 1; i++) const SizedBox()
    ];
    for (var day = 1; day <= days; day++) {
      final date = DateTime(year, month, day);
      final sale = dailySales[DateFormat('yyyy-MM-dd').format(date)] ?? 0;
      final intensity = maximum == 0 ? 0.0 : sale / maximum;
      cells.add(Tooltip(
          message:
              '${DateFormat('dd/MM').format(date)} · ${soles.format(sale)}',
          child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: sale <= 0
                      ? Colors.white
                      : Color.lerp(const Color(0xffffeeee),
                          const Color(0xffe57373), intensity),
                  border: Border.all(color: CesarinColors.outline),
                  borderRadius: BorderRadius.circular(4)),
              child: Text('$day', style: const TextStyle(fontSize: 10)))));
    }
    return Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('MMMM', 'es_PE').format(first),
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
              childAspectRatio: 1.35,
              children: cells)
        ]));
  }
}

/*
/*
class ApprovalScreen extends StatelessWidget {
  const ApprovalScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Solicitudes de acceso')), body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: FirebaseFirestore.instance.collection('users').where('status', isEqualTo: 'pending').snapshots(), builder: (context, snapshot) { if (snapshot.hasError) return ErrorView(error: snapshot.error); if (!snapshot.hasData) return const Center(child: CircularProgressIndicator()); final requests = snapshot.data!.docs; if (requests.isEmpty) return const Center(child: Text('No hay solicitudes pendientes.')); return ListView(padding: const EdgeInsets.all(12), children: requests.map((doc) { final data = doc.data(); final requested = data['requestedRole']?.toString() ?? 'waiter'; return Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [ProfileAvatar(photoUrl: data['photoUrl']?.toString(), radius: 24), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(data['name']?.toString() ?? 'Usuario', style: Theme.of(context).textTheme.titleMedium), Text(data['email']?.toString() ?? ''), const SizedBox(height: 6), DropdownButton<String>(value: requested, items: const [DropdownMenuItem(value: 'waiter', child: Text('Mesero')), DropdownMenuItem(value: 'kitchen', child: Text('Cocina')), DropdownMenuItem(value: 'manager', child: Text('Gerencia'))], onChanged: (value) { if (value != null) FirebaseFirestore.instance.collection('users').doc(doc.id).update({'requestedRole': value, 'updatedAt': FieldValue.serverTimestamp()}); })])), IconButton(tooltip: 'Rechazar', onPressed: () => FirebaseFirestore.instance.collection('users').doc(doc.id).update({'status': 'rejected', 'updatedAt': FieldValue.serverTimestamp()}), icon: const Icon(Icons.close)), IconButton(tooltip: 'Aprobar', color: Colors.green, onPressed: () => FirebaseFirestore.instance.collection('users').doc(doc.id).update({'status': 'approved', 'role': requested, 'approvedAt': FieldValue.serverTimestamp(), 'updatedAt': FieldValue.serverTimestamp()}), icon: const Icon(Icons.check_circle))])); }).toList()); }));
}

*/

class ApprovalScreen extends StatelessWidget {
  const ApprovalScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Solicitudes de acceso')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').where('status', isEqualTo: 'pending').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return ErrorView(error: snapshot.error);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final requests = snapshot.data!.docs;
        if (requests.isEmpty) return const Center(child: Text('No hay solicitudes pendientes.'));
        return ListView(padding: const EdgeInsets.all(12), children: requests.map((doc) {
          final data = doc.data();
          final requested = data['requestedRole']?.toString() ?? 'waiter';
          return Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
            ProfileAvatar(photoUrl: data['photoUrl']?.toString(), radius: 24),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(data['name']?.toString() ?? 'Usuario', style: Theme.of(context).textTheme.titleMedium),
              Text(data['email']?.toString() ?? ''),
              DropdownButton<String>(value: requested, items: const [DropdownMenuItem(value: 'waiter', child: Text('Mesero')), DropdownMenuItem(value: 'kitchen', child: Text('Cocina')), DropdownMenuItem(value: 'manager', child: Text('Gerencia'))], onChanged: (value) { if (value != null) FirebaseFirestore.instance.collection('users').doc(doc.id).update({'requestedRole': value, 'updatedAt': FieldValue.serverTimestamp()}); }),
            ])),
            IconButton(tooltip: 'Rechazar', onPressed: () => FirebaseFirestore.instance.collection('users').doc(doc.id).update({'status': 'rejected', 'updatedAt': FieldValue.serverTimestamp()}), icon: const Icon(Icons.close)),
            IconButton(tooltip: 'Aprobar', color: Colors.green, onPressed: () => FirebaseFirestore.instance.collection('users').doc(doc.id).update({'status': 'approved', 'role': requested, 'approvedAt': FieldValue.serverTimestamp(), 'updatedAt': FieldValue.serverTimestamp()}), icon: const Icon(Icons.check_circle)),
          ])));
        }).toList());
      },
    ),
  );
}

*/

class ApprovalScreen extends StatelessWidget {
  const ApprovalScreen({super.key});
  static const availableRoles = ['waiter', 'kitchen', 'manager'];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Personal y permisos')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('users').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return ErrorView(error: snapshot.error);
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final people = snapshot.data!.docs;
            if (people.isEmpty)
              return const Center(child: Text('Aún no hay solicitudes.'));
            return ListView(
                padding: const EdgeInsets.all(12),
                children: people.map((doc) {
                  final data = doc.data();
                  final pending = data['status'] == 'pending';
                  final roles = (data['roles'] as List? ?? [])
                      .map((x) => x.toString())
                      .toSet();
                  final requested =
                      data['requestedRole']?.toString() ?? 'waiter';
                  return Card(
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  ProfileAvatar(
                                      photoUrl: data['photoUrl']?.toString(),
                                      radius: 22),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            data['name']?.toString() ??
                                                'Usuario',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium),
                                        Text(data['email']?.toString() ?? '')
                                      ])),
                                  if (pending)
                                    IconButton(
                                        tooltip: 'Rechazar',
                                        onPressed: () => FirebaseFirestore
                                                .instance
                                                .collection('users')
                                                .doc(doc.id)
                                                .update({
                                              'status': 'rejected',
                                              'updatedAt':
                                                  FieldValue.serverTimestamp()
                                            }),
                                        icon: const Icon(Icons.close)),
                                  if (pending)
                                    IconButton(
                                        tooltip: 'Aprobar',
                                        color: Colors.green,
                                        onPressed: () => FirebaseFirestore
                                                .instance
                                                .collection('users')
                                                .doc(doc.id)
                                                .update({
                                              'status': 'approved',
                                              'role': requested,
                                              'roles': [requested],
                                              'approvedAt':
                                                  FieldValue.serverTimestamp(),
                                              'updatedAt':
                                                  FieldValue.serverTimestamp()
                                            }),
                                        icon: const Icon(Icons.check_circle))
                                ]),
                                const SizedBox(height: 8),
                                Text(pending
                                    ? 'Solicitud pendiente: ${roleLabel(requested)}'
                                    : 'Vistas habilitadas'),
                                Wrap(
                                    spacing: 6,
                                    children: availableRoles
                                        .map((role) => FilterChip(
                                            label: Text(roleLabel(role)),
                                            selected: roles.contains(role),
                                            onSelected: pending
                                                ? null
                                                : (selected) {
                                                    final next = {...roles};
                                                    if (selected) {
                                                      next.add(role);
                                                    } else {
                                                      next.remove(role);
                                                    }
                                                    if (next.isEmpty) {
                                                      snack(context,
                                                          'Debe conservar al menos una vista.');
                                                      return;
                                                    }
                                                    FirebaseFirestore.instance
                                                        .collection('users')
                                                        .doc(doc.id)
                                                        .update({
                                                      'roles': next.toList(),
                                                      'role': next.first,
                                                      'updatedAt': FieldValue
                                                          .serverTimestamp()
                                                    });
                                                  }))
                                        .toList()),
                              ])));
                }).toList());
          },
        ),
      );
}

/*
class OrderControls extends StatelessWidget { const OrderControls({super.key, required this.id, required this.data, required this.user}); final String id; final Map<String, dynamic> data; final AppUser user; @override Widget build(BuildContext context) { final state = data['kitchenStatus']?.toString() ?? 'pending'; return Wrap(spacing: 8, runSpacing: 6, children: [DropdownButton<String>(value: state, items: const [DropdownMenuItem(value: 'pending', child: Text('Pendiente')), DropdownMenuItem(value: 'preparing', child: Text('En preparación')), DropdownMenuItem(value: 'ready', child: Text('Listo'))], onChanged: (v) { if (v != null) updateState(id, v); }), if (data['status'] == 'open') FilledButton.icon(onPressed: () => paymentDialog(context, id, user), icon: const Icon(Icons.payments), label: const Text('Cobrar'))]); } }
*/
class OrderControls extends StatelessWidget {
  const OrderControls(
      {super.key, required this.id, required this.data, required this.user});
  final String id;
  final Map<String, dynamic> data;
  final AppUser user;
  @override
  Widget build(BuildContext context) {
    final state = data['kitchenStatus']?.toString() ?? 'pending';
    final manager = user.role == 'manager';
    final marked = data['deleteRequested'] == true;
    return Wrap(spacing: 8, runSpacing: 6, children: [
      if (isActiveOrder(data) || manager)
        DropdownButton<String>(
            value: state,
            items: const [
              DropdownMenuItem(value: 'pending', child: Text('Pendiente')),
              DropdownMenuItem(
                  value: 'preparing', child: Text('En preparación')),
              DropdownMenuItem(value: 'ready', child: Text('Listo'))
            ],
            onChanged: (v) {
              if (v != null) updateState(id, v);
            }),
      if (isActiveOrder(data))
        FilledButton.icon(
            onPressed: () => paymentDialog(
                context, id, user, (data['total'] as num?)?.toDouble() ?? 0),
            icon: const Icon(Icons.payments),
            label: const Text('Cobrar')),
      if (data['status'] == 'closed')
        OutlinedButton.icon(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ReceiptPdfPage(orderId: id, data: data))),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Enviar comprobante')),
      if (manager && data['status'] == 'closed')
        OutlinedButton.icon(
            onPressed: () => reopenOrder(context, id, data, user),
            icon: const Icon(Icons.lock_open),
            label: const Text('Reabrir pedido')),
      if (marked)
        Chip(
            avatar: const Icon(Icons.delete_outline, size: 18),
            label: Text(manager ? 'Marcado para borrar' : 'Solicitud enviada')),
    ]);
  }
}

Future<void> reopenOrder(BuildContext context, String id,
    Map<String, dynamic> data, AppUser user) async {
  final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
              title: const Text('¿Reabrir pedido?'),
              content: const Text(
                  'El pedido volverá a estar abierto y el cobro anterior quedará registrado en el historial.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('Reabrir'))
              ]));
  if (accepted != true) return;
  await FirebaseFirestore.instance.collection('orders').doc(id).update({
    'status': 'open',
    'previousPaymentMethod': data['paymentMethod'],
    'previousChargedBy': data['chargedBy'],
    'previousClosedAt': data['closedAt'],
    'previousAmountReceived': data['amountReceived'],
    'previousChangeDue': data['changeDue'],
    'paymentMethod': FieldValue.delete(),
    'chargedBy': FieldValue.delete(),
    'chargedByAvatar': FieldValue.delete(),
    'closedAt': FieldValue.delete(),
    'amountReceived': FieldValue.delete(),
    'changeDue': FieldValue.delete(),
    'reopenedBy': user.name,
    'reopenedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });
  if (context.mounted) snack(context, 'Pedido reabierto correctamente.');
}

Future<void> requestOrderDeletion(
    BuildContext context, String id, AppUser user) async {
  await FirebaseFirestore.instance.collection('orders').doc(id).update({
    'deleteRequested': true,
    'deleteRequestedBy': user.name,
    'deleteRequestedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp()
  });
  if (context.mounted)
    snack(context, 'Pedido marcado para revisión de Gerencia.');
}

Future<void> confirmOrderDelete(
    BuildContext context, String id, Map<String, dynamic> data) async {
  var understood = false;
  final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                title: const Text('Eliminar este pedido'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                          'Revisa los datos antes de eliminar. Esta acción no se puede deshacer.'),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: CesarinColors.peach,
                            borderRadius: BorderRadius.circular(12)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(orderLocation(data),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              Text('Creó: ${creator(data)} · ${formatTimestamp(data['createdAt'])}'),
                              Text('Estado: ${data['status'] == 'closed' ? 'Cerrado' : 'Abierto'}'),
                              const SizedBox(height: 6),
                              ...((data['items'] as List? ?? []).map((item) =>
                                  Text('${item['quantity']} × ${item['name']}'))),
                              const Divider(),
                              Text('Total: ${soles.format((data['total'] as num? ?? 0).toDouble())}',
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                            ]),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: understood,
                          onChanged: (value) =>
                              setDialogState(() => understood = value ?? false),
                          title: const Text(
                              'Entiendo que eliminaré este pedido definitivamente.')),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade700),
                      onPressed: understood
                          ? () => Navigator.pop(dialog, true)
                          : null,
                      child: const Text('Eliminar pedido'))
                ]),
          ));
  if (accepted == true) {
    await FirebaseFirestore.instance.collection('orders').doc(id).delete();
    if (context.mounted) {
      Navigator.pop(context);
      snack(context, 'Pedido eliminado.');
    }
  }
}

class ReceiptPdfPage extends StatefulWidget {
  const ReceiptPdfPage({super.key, required this.orderId, required this.data});

  final String orderId;
  final Map<String, dynamic> data;

  @override
  State<ReceiptPdfPage> createState() => _ReceiptPdfPageState();
}

class _ReceiptPdfPageState extends State<ReceiptPdfPage> {
  bool busy = false;
  Uint8List? pdfBytes;
  String? pdfError;

  @override
  void initState() {
    super.initState();
    preparePdf();
  }

  Future<void> preparePdf() async {
    try {
      final result = await buildCustomerReceiptPdf(widget.orderId, widget.data);
      if (mounted) setState(() => pdfBytes = result);
    } catch (error) {
      if (mounted) setState(() => pdfError = '$error');
    }
  }

  Future<void> sharePdf() async {
    final bytes = pdfBytes;
    if (bytes == null) {
      snack(
          context,
          pdfError == null
              ? 'El comprobante se está preparando.'
              : 'No se pudo preparar el comprobante.');
      return;
    }
    setState(() => busy = true);
    try {
      final shared =
          await sharePdfBytes(bytes, customerReceiptFileName(widget.orderId));
      if (!shared && mounted)
        snack(context,
            'Este navegador no permite adjuntar archivos. Descarga el PDF y compártelo desde Archivos.');
    } catch (error) {
      if (mounted)
        snack(context, 'No se pudo compartir el comprobante: $error');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> downloadPdf() async {
    final bytes = pdfBytes;
    if (bytes == null) {
      snack(
          context,
          pdfError == null
              ? 'El comprobante se está preparando.'
              : 'No se pudo preparar el comprobante.');
      return;
    }
    setState(() => busy = true);
    try {
      final downloaded = await downloadPdfBytes(
          bytes, customerReceiptFileName(widget.orderId));
      if (mounted)
        snack(
            context,
            downloaded
                ? 'Comprobante listo para descargar.'
                : 'No se pudo descargar el comprobante en este dispositivo.');
    } catch (error) {
      if (mounted)
        snack(context, 'No se pudo descargar el comprobante: $error');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Comprobante para compartir')),
        body: ListView(
            padding: const EdgeInsets.all(CesarinSpacing.md),
            children: [
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(CesarinSpacing.lg),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const CircleAvatar(
                                  backgroundColor: CesarinColors.gold,
                                  foregroundColor: CesarinColors.espresso,
                                  radius: 25,
                                  child: Icon(Icons.restaurant_menu, size: 28)),
                              const SizedBox(width: CesarinSpacing.sm),
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Cesarín',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall),
                                    const Text('Tamales y chicharrones')
                                  ])
                            ]),
                            const Divider(height: CesarinSpacing.xl),
                            Text('Detalle de productos',
                                style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: CesarinSpacing.xs),
                            ...((widget.data['items'] as List? ?? [])
                                .map((raw) {
                              final item =
                                  raw is Map ? raw : <String, dynamic>{};
                              final quantity =
                                  (item['quantity'] as num? ?? 0).toInt();
                              final unitPrice =
                                  (item['unitPrice'] as num? ?? 0).toDouble();
                              return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                      radius: 15,
                                      backgroundColor: CesarinColors.peach,
                                      child: Text('$quantity')),
                                  title: Text(
                                      item['name']?.toString() ?? 'Producto'),
                                  trailing:
                                      Text(receiptMoney(unitPrice * quantity)));
                            })),
                            const Divider(),
                            Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Total',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge),
                                  Text(receiptMoney(widget.data['total']),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                              color: CesarinColors.terracotta))
                                ]),
                            const SizedBox(height: CesarinSpacing.lg),
                            const Center(
                                child: Text('Muchas gracias por su visita',
                                    textAlign: TextAlign.center)),
                          ]))),
              const SizedBox(height: CesarinSpacing.md),
              FilledButton.icon(
                  onPressed: busy || pdfBytes == null ? null : sharePdf,
                  icon: const Icon(Icons.share),
                  label: Text(busy
                      ? 'Abriendo opciones...'
                      : pdfBytes == null
                          ? 'Preparando comprobante...'
                          : 'Compartir PDF')),
              const SizedBox(height: CesarinSpacing.sm),
              OutlinedButton.icon(
                  onPressed: busy || pdfBytes == null ? null : downloadPdf,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Descargar PDF')),
            ]),
      );
}

String customerReceiptFileName(String orderId) {
  final length = orderId.length < 6 ? orderId.length : 6;
  return 'comprobante-cesarin-${orderId.substring(0, length)}.pdf';
}

String receiptMoney(dynamic value) =>
    soles.format((value as num? ?? 0).toDouble());

Future<Uint8List> buildCustomerReceiptPdf(
  String orderId,
  Map<String, dynamic> data,
) async {
  final document = pw.Document();
  final closedAt = (data['closedAt'] as Timestamp?)?.toDate();
  final numberLength = orderId.length < 6 ? orderId.length : 6;
  final receiptNumber = orderId.substring(0, numberLength).toUpperCase();
  final itemWidgets = <pw.Widget>[];
  for (final rawItem in (data['items'] as List? ?? [])) {
    final item = rawItem is Map ? rawItem : <String, dynamic>{};
    final quantity = (item['quantity'] as num? ?? 0).toInt();
    final unitPrice = (item['unitPrice'] as num? ?? 0).toDouble();
    itemWidgets.add(
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: 23,
              height: 23,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFFFE3A5),
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Text('$quantity',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            ),
            pw.SizedBox(width: 9),
            pw.Expanded(
                child: pw.Text(item['name']?.toString() ?? 'Producto',
                    style: pw.TextStyle(
                        fontSize: 12, fontWeight: pw.FontWeight.bold))),
            pw.SizedBox(width: 8),
            pw.Text(receiptMoney(unitPrice * quantity),
                style: const pw.TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(26),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            children: [
              pw.Container(
                width: 56,
                height: 56,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFFFB321),
                  borderRadius: pw.BorderRadius.circular(28),
                ),
                child: pw.Text('C',
                    style: pw.TextStyle(
                        fontSize: 30,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF32170F))),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Cesarín',
                        style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromInt(0xFF32170F))),
                    pw.Text('Tamales y chicharrones',
                        style: pw.TextStyle(
                            fontSize: 10, color: PdfColor.fromInt(0xFFA4472A))),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFFFF0E3),
                borderRadius: pw.BorderRadius.circular(12)),
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Comprobante de pedido',
                      style: pw.TextStyle(
                          fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text(
                      'Pedido #$receiptNumber${closedAt == null ? '' : ' · ${DateFormat('dd/MM/yyyy · HH:mm', 'es_PE').format(closedAt)}'}',
                      style: const pw.TextStyle(fontSize: 10)),
                ]),
          ),
          pw.SizedBox(height: 14),
          pw.Text('Detalle de productos',
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromInt(0xFF32170F))),
          pw.SizedBox(height: 5),
          ...itemWidgets,
          pw.Divider(color: PdfColor.fromInt(0xFFD8BDA5)),
          pw.SizedBox(height: 6),
          pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL',
                    style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF32170F))),
                pw.Text(receiptMoney(data['total']),
                    style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFFA4472A))),
              ]),
          pw.Spacer(),
          pw.Divider(color: PdfColor.fromInt(0xFFD8BDA5)),
          pw.SizedBox(height: 8),
          pw.Center(
              child: pw.Text('Muchas gracias por su visita',
                  style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(0xFF32170F)))),
          pw.SizedBox(height: 4),
          pw.Center(
              child: pw.Text('Esperamos atenderte nuevamente pronto.',
                  style: const pw.TextStyle(fontSize: 10))),
        ],
      ),
    ),
  );
  return document.save();
}

class Metric extends StatelessWidget {
  const Metric({super.key, required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: 170,
      child: Card(
          child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label),
                    Text(value, style: Theme.of(context).textTheme.titleMedium)
                  ]))));
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error});
  final Object? error;
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child:
              Text('No se pudo cargar.\n$error', textAlign: TextAlign.center)));
}

class SalesItem {
  const SalesItem(this.name, this.quantity);
  final String name;
  final int quantity;
}

class SalesAnalysis {
  const SalesAnalysis(this.topProductLabel, this.topProducts);
  final String topProductLabel;
  final List<SalesItem> topProducts;
  factory SalesAnalysis.fromOrders(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> orders) {
    final count = <String, int>{};
    for (final doc in orders) {
      for (final i in (doc.data()['items'] as List? ?? [])) {
        final n = i['name'].toString();
        count[n] = (count[n] ?? 0) + (i['quantity'] as num).toInt();
      }
    }
    final items = count.entries.map((e) => SalesItem(e.key, e.value)).toList()
      ..sort((a, b) => b.quantity.compareTo(a.quantity));
    return SalesAnalysis(
        items.isEmpty
            ? 'Aún sin ventas'
            : '${items.first.name} · ${items.first.quantity}',
        items.take(5).toList());
  }
}

Future<void> updateState(String id, String value) {
  final update = <String, dynamic>{
    'kitchenStatus': value,
    'updatedAt': FieldValue.serverTimestamp()
  };
  if (value == 'preparing')
    update['preparingAt'] = FieldValue.serverTimestamp();
  if (value == 'ready') update['readyAt'] = FieldValue.serverTimestamp();
  return FirebaseFirestore.instance.collection('orders').doc(id).update(update);
}

Future<void> paymentDialog(
    BuildContext context, String id, AppUser user, double total) async {
  String payment = 'Efectivo';
  final received = TextEditingController();
  try {
    await showDialog(
        context: context,
        builder: (dialog) => StatefulBuilder(
              builder: (context, setDialogState) {
                final amount = double.tryParse(
                    received.text.trim().replaceAll(',', '.'));
                final change = amount == null ? null : amount - total;
                final validCashAmount = amount == null || amount >= total;
                return AlertDialog(
                    title: const Text('Cerrar pedido'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Total: ${soles.format(total)}',
                              style: Theme.of(context).textTheme.titleMedium)),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                          initialValue: payment,
                          items: const [
                            DropdownMenuItem(
                                value: 'Efectivo', child: Text('Efectivo')),
                            DropdownMenuItem(
                                value: 'Yape/Plin', child: Text('Yape / Plin')),
                            DropdownMenuItem(
                                value: 'Tarjeta', child: Text('Tarjeta'))
                          ],
                          onChanged: (value) => setDialogState(
                              () => payment = value ?? payment)),
                      if (payment == 'Efectivo') ...[
                        const SizedBox(height: 14),
                        TextField(
                            controller: received,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setDialogState(() {}),
                            decoration: InputDecoration(
                                labelText: 'Monto recibido (opcional)',
                                prefixText: 'S/ ',
                                errorText: validCashAmount
                                    ? null
                                    : 'El monto es menor que el total')),
                        if (change != null && validCashAmount)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                      color: CesarinColors.peach,
                                      borderRadius: BorderRadius.circular(12)),
                                  child: Text('Vuelto: ${soles.format(change)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w800))))
                      ]
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialog),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: !validCashAmount
                              ? null
                              : () async {
                                  final update = <String, dynamic>{
                                    'status': 'closed',
                                    'paymentMethod': payment,
                                    'chargedBy': user.name,
                                    'chargedByAvatar': user.avatar,
                                    'closedAt': FieldValue.serverTimestamp(),
                                    'updatedAt': FieldValue.serverTimestamp()
                                  };
                                  if (payment == 'Efectivo' && amount != null) {
                                    update['amountReceived'] = amount;
                                    update['changeDue'] = amount - total;
                                  }
                                  await FirebaseFirestore.instance
                                      .collection('orders')
                                      .doc(id)
                                      .update(update);
                                  if (dialog.mounted) Navigator.pop(dialog);
                                },
                          child: const Text('Confirmar cobro'))
                    ]);
              },
            ));
  } finally {
    received.dispose();
  }
}

DateTime orderDisplayDate(Map<String, dynamic> data) =>
    scheduledDate(data) ?? orderDate(data);
bool usesCustomerDetails(Map<String, dynamic> data) =>
    orderLocation(data) == 'Para llevar' || orderLocation(data) == 'Delivery';
String readOrderText(Map<String, dynamic> data, String key) =>
    data[key]?.toString().trim() ?? '';
List<String> orderSummaryLines(Map<String, dynamic> data) {
  final lines = <String>[];
  if (usesCustomerDetails(data)) {
    final name = readOrderText(data, 'customerName');
    final address = readOrderText(data, 'customerAddress');
    final reference = readOrderText(data, 'customerReference');
    if (name.isNotEmpty) lines.add('Nombre: $name');
    if (address.isNotEmpty) lines.add('Dirección: $address');
    if (reference.isNotEmpty) lines.add('Referencia: $reference');
  }
  final notes = readOrderText(data, 'notes');
  if (notes.isNotEmpty) lines.add('Notas cocina: $notes');
  return lines;
}

bool hasMissingCustomerDetails(Map<String, dynamic> data) =>
    usesCustomerDetails(data) &&
    ['customerName', 'customerAddress', 'customerReference']
        .any((key) => readOrderText(data, key).isEmpty);
String safeKey(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9áéíóúñü]+'), '_');
String creator(Map<String, dynamic> d) =>
    '${d['createdByAvatar'] ?? ''} ${auditFirstName(d['createdBy'] ?? d['waiterName'])}';
String collector(Map<String, dynamic> d) =>
    '${d['chargedByAvatar'] ?? ''} ${auditFirstName(d['chargedBy'])}';
String orderLocation(Map<String, dynamic> d) => (d['tableLabel'] ??
        (d['tableNumber'] == null
            ? 'Sin ubicación'
            : 'Mesa ${d['tableNumber']}'))
    .toString();
String formatTimestamp(dynamic v) =>
    v is Timestamp ? dateTimeFormat.format(v.toDate()) : 'registrando...';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime orderDate(Map<String, dynamic> d) =>
    (d['createdAt'] as Timestamp?)?.toDate() ??
    DateTime.fromMillisecondsSinceEpoch(0);
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
int compareNewest(QueryDocumentSnapshot<Map<String, dynamic>> a,
        QueryDocumentSnapshot<Map<String, dynamic>> b) =>
    orderDate(b.data()).compareTo(orderDate(a.data()));
void snack(BuildContext c, String t) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));
String normalized(String text) {
  var x = text
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ñ', 'n');
  return x
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String stem(String word) {
  if (word.endsWith('es') && word.length > 4)
    return word.substring(0, word.length - 2);
  if (word.endsWith('s') && word.length > 3)
    return word.substring(0, word.length - 1);
  return word;
}

int relevance(String name, String query) {
  if (query.isEmpty) return 0;
  final target = normalized(name);
  var score = 0;
  for (final token in query.split(' ')) {
    if (token.isEmpty) continue;
    final s = stem(token);
    for (final word in target.split(' ')) {
      final w = stem(word);
      if (w == s)
        score += 100;
      else if (w.startsWith(s) || s.startsWith(w))
        score += 60;
      else if (w.contains(s) || s.contains(w)) score += 35;
    }
  }
  return score;
}
