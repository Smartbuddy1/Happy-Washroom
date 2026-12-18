import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'outlet_notifications.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'outlet_style.dart';
import 'ro_session.dart';
import 'outlet_error.dart';
import 'workspace.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await OutletNotifications.init();
  } catch (e) {
    debugPrint('Notification startup unavailable: ${e.runtimeType}');
  }
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.session});
  final RoSession? session;
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const store = FlutterSecureStorage();
  Appearance style = Appearance.glacier;
  final nav = GlobalKey<NavigatorState>();
  @override
  void initState() {
    super.initState();
    restoreStyle();
  }

  Future<void> restoreStyle() async {
    try {
      final saved = await store.read(key: 'outlet_appearance');
      if (mounted && saved != null) {
        setState(
          () => style =
              Appearance.values.where((s) => s.name == saved).firstOrNull ??
              Appearance.glacier,
        );
      }
    } on Exception {
      /* Use the default palette. */
    }
  }

  Future<void> chooseStyle() async {
    final context = nav.currentState!.overlay!.context;
    final picked = await showModalBottomSheet<Appearance>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(c).height * .8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            Text('Appearance', style: display(26)),
            for (final s in Appearance.values)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: s.seed,
                  child: Icon(
                    s == Appearance.system
                        ? Icons.brightness_auto
                        : Icons.palette_outlined,
                    color: s.seed.computeLuminance() > .45
                        ? Colors.black
                        : Colors.white,
                  ),
                ),
                title: Text(s.label),
                trailing: s == style ? const Icon(Icons.check_circle) : null,
                onTap: () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => style = picked);
    try {
      await store.write(key: 'outlet_appearance', value: picked.name);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.maybeOf(nav.currentContext!)?.showSnackBar(
          const SnackBar(content: Text('Your theme is set for this session.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: nav,
    title: 'Happy Washroom',
    debugShowCheckedModeBanner: false,
    theme: outletTheme(Brightness.light, style),
    darkTheme: outletTheme(Brightness.dark, style),
    themeMode: style == Appearance.system
        ? ThemeMode.system
        : style.brightness == Brightness.dark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: Portal(toggleTheme: chooseStyle, session: widget.session),
  );
}

class Portal extends StatefulWidget {
  const Portal({required this.toggleTheme, this.session, super.key});
  final RoSession? session;
  final VoidCallback toggleTheme;
  @override
  State<Portal> createState() => _PortalState();
}

class _PortalState extends State<Portal> {
  late final session =
      widget.session ??
      RoSession(
        onEnd: (scope) async {
          try {
            await OutletNotifications.disable(scope);
          } catch (e) {
            debugPrint('Notification cleanup unavailable: ${e.runtimeType}');
          }
        },
        onExpired: () async {
          if (mounted) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            setState(() {
              profile = null;
              password.clear();
              error = 'Your session has expired. Sign in again.';
            });
          }
        },
      );
  Map? profile;
  bool loading = true, busy = false, obscure = true;
  String? error;
  bool validateFields = false;
  Timer? retryTimer;
  int retrySeconds = 0;
  final login = TextEditingController(), password = TextEditingController();
  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      profile = await session.restore();
    } catch (_) {
      error = 'Could not restore the saved login. Please sign in again.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> signIn() async {
    if (busy || retrySeconds > 0) return;
    if (login.text.trim().isEmpty || password.text.isEmpty) {
      setState(() {
        validateFields = true;
        error = null;
      });
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await session.login(login.text.trim(), password.text);
      if (!mounted) return;
      validateFields = false;
      password.clear();
      profile = result;
    } catch (e) {
      if (!mounted) return;
      error = readableError(e, signingIn: true);
      if (e is ApiFailure && e.status == 429) {
        final delay = e.retryAfter ?? const Duration(seconds: 30);
        final seconds = (delay.inMilliseconds / 1000).ceil();
        if (seconds > 0) {
          retrySeconds = seconds;
          error = null;
          retryTimer?.cancel();
          retryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
            setState(
              () => retrySeconds = (seconds - timer.tick).clamp(0, seconds),
            );
            if (retrySeconds == 0) timer.cancel();
          });
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> signOut() async {
    await session.logout();
    if (mounted) {
      setState(() {
        profile = null;
        error = null;
      });
    }
  }

  @override
  void dispose() {
    retryTimer?.cancel();
    session.close();
    login.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (profile != null) {
      return Workspace(
        session: session,
        onLogout: signOut,
        toggleTheme: widget.toggleTheme,
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              children: [
                const Brand(),
                const SizedBox(height: 22),
                Text('Manager sign in', style: display(32)),
                const SizedBox(height: 6),
                Text(
                  'Use the account assigned to your retail outlet.',
                  style: Theme.of(c).textTheme.bodyMedium,
                ),
                const SizedBox(height: 22),
                AutofillGroup(
                  child: Column(
                    children: [
                      TextField(
                        controller: login,
                        autocorrect: false,
                        enabled: !busy,
                        onChanged: (_) {
                          if (validateFields || error != null) {
                            setState(() => error = null);
                          }
                        },
                        keyboardType: TextInputType.text,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          errorText: validateFields && login.text.trim().isEmpty
                              ? 'Enter your mobile number or username'
                              : null,
                          labelText: 'Mobile number or username',
                          prefixIcon: const Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: password,
                        autocorrect: false,
                        enableSuggestions: false,
                        enabled: !busy,
                        onChanged: (_) {
                          if (validateFields || error != null) {
                            setState(() => error = null);
                          }
                        },
                        obscureText: obscure,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => signIn(),
                        decoration: InputDecoration(
                          errorText: validateFields && password.text.isEmpty
                              ? 'Enter your password'
                              : null,
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: obscure
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(
                              obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(() => obscure = !obscure),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (error != null || retrySeconds > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      retrySeconds > 0
                          ? 'Too many sign-in attempts. Try again in ${retrySeconds ~/ 60}:${(retrySeconds % 60).toString().padLeft(2, '0')}.'
                          : error!,
                      style: TextStyle(color: Theme.of(c).colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy || retrySeconds > 0 ? null : () => signIn(),
                  child: Text(busy ? 'Signing in…' : 'Sign in'),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => showPolicies(c),
                  child: const Text('Policies & contact'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
