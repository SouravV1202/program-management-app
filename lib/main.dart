import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'poster/poster_generator_page.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.load();
  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    runApp(const ConfigurationApp());
    return;
  }
  // await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  runApp(const ProgramManagementApp());
}

/// Checks the public Supabase Storage release manifest and displays an Update
/// button when a newer Android build is available. The APK opens in the browser;
/// Android handles the user-confirmed install over the existing app.
class AppUpdateBanner extends StatefulWidget {
  const AppUpdateBanner({super.key});

  @override
  State<AppUpdateBanner> createState() => _AppUpdateBannerState();
}

class _AppUpdateBannerState extends State<AppUpdateBanner> {
  bool _checking = true;
  bool _opening = false;
  String? _latestVersion;
  String? _apkUrl;
  String? _releaseNotes;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      if (mounted) setState(() => _checking = false);
      return;
    }

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final bytes =
          await supabase.storage.from('app-releases').download('latest.json');
      final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final latestVersion = (manifest['version'] ?? '').toString().trim();
      final latestBuild =
          int.tryParse('${manifest['build_number'] ?? ''}') ?? 0;
      final apkPath = (manifest['apk_path'] ?? '').toString().trim();
      final releaseNotes = (manifest['release_notes'] ?? '').toString().trim();
      final installedBuild = int.tryParse(packageInfo.buildNumber) ?? 0;

      if (latestVersion.isEmpty || latestBuild <= 0 || apkPath.isEmpty) {
        throw const FormatException(
            'latest.json must contain version, build_number and apk_path.');
      }

      if (latestBuild > installedBuild) {
        final url = supabase.storage.from('app-releases').getPublicUrl(apkPath);
        if (mounted) {
          setState(() {
            _latestVersion = latestVersion;
            _apkUrl = url;
            _releaseNotes = releaseNotes;
          });
        }
      }
    } catch (_) {
      // An unavailable update manifest must not prevent sign-in or app use.
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _openUpdate() async {
    final url = _apkUrl;
    if (url == null) return;
    setState(() => _opening = true);
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not open the APK download link.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open update: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking || _apkUrl == null || _latestVersion == null) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.system_update_alt),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Update available — version $_latestVersion',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                FilledButton(
                  onPressed: _opening ? null : _openUpdate,
                  child: Text(_opening ? 'Opening...' : 'Update'),
                ),
              ],
            ),
            if (_releaseNotes != null && _releaseNotes!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 32),
                child: Text(_releaseNotes!),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 4, left: 32),
              child: Text(
                'Android will ask you to confirm installation. Do not uninstall the current app.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ConfigurationApp extends StatelessWidget {
  const ConfigurationApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: const [
                Icon(Icons.cloud_off, size: 56),
                SizedBox(height: 16),
                Text('Supabase configuration required',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text(
                    'Build with --dart-define=SUPABASE_URL=... and --dart-define=SUPABASE_ANON_KEY=...'),
              ]),
            ),
          ),
        ),
      );
}

class ProgramManagementApp extends StatelessWidget {
  const ProgramManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, themeMode, _) => MaterialApp(
        title: 'Program Manager',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: const AuthGate(),
      ),
    );
  }
}

final supabase = Supabase.instance.client;

Future<List<Map<String, dynamic>>> fetchActiveTemples() async {
  final rows = await supabase
      .from('temples')
      .select('id, temple_name, lord_name, location')
      .eq('is_active', true)
      .order('temple_name');
  return List<Map<String, dynamic>>.from(rows);
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool isPasswordRecovery = false;
  late final StreamSubscription<AuthState> authSubscription;

  @override
  void initState() {
    super.initState();
    authSubscription = supabase.auth.onAuthStateChange.listen((data) {
      if (!mounted) return;

      if (data.event == AuthChangeEvent.passwordRecovery) {
        setState(() => isPasswordRecovery = true);
      } else if (data.event == AuthChangeEvent.signedOut) {
        setState(() => isPasswordRecovery = false);
      } else {
        // Rebuild after sign-in so the authenticated home page is displayed.
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isPasswordRecovery) return const UpdatePasswordPage();
    if (supabase.auth.currentSession == null) return const LoginPage();
    return const HomePage();
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  bool showPassword = false;
  String? error;

  Future<void> login() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await supabase.auth.signInWithPassword(
          email: email.text.trim(), password: password.text);
    } on AuthException catch (e) {
      setState(() => error = e.message);
    } catch (e) {
      setState(() => error = 'Login failed: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> forgotPassword() async {
    final emailAddress = email.text.trim();

    if (emailAddress.isEmpty) {
      setState(() => error = 'Please enter your email address first.');
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      await supabase.auth.resetPasswordForEmail(
        emailAddress,
        redirectTo: 'http://localhost:61293/',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password recovery email sent. Check your inbox.'),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = 'Could not send recovery email: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        bottomNavigationBar: const SafeArea(child: AppUpdateBanner()),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.event_available,
                        size: 64, color: Colors.teal),
                    const SizedBox(height: 16),
                    Text('Program Manager',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 28),
                    TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                            labelText: 'Email', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(
                        controller: password,
                        obscureText: !showPassword,
                        onSubmitted: (_) => login(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            tooltip: showPassword
                                ? 'Hide password'
                                : 'Show password',
                            icon: Icon(showPassword
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                          ),
                        )),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: loading ? null : forgotPassword,
                        child: const Text('Forgot Password?'),
                      ),
                    ),
                    if (error != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(error!,
                              style: const TextStyle(color: Colors.red))),
                    const SizedBox(height: 18),
                    FilledButton(
                        onPressed: loading ? null : login,
                        child: Text(loading ? 'Signing in...' : 'Sign in')),
                  ]),
            ),
          ),
        ),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool loading = true;
  bool isAdmin = false;
  bool canView = false;
  bool canAdd = false;
  bool canEdit = false;
  bool canDelete = false;
  bool canGeneratePoster = false;
  bool mustChangePassword = false;
  String displayName = '';
  String? avatarUrl;
  List<Map<String, dynamic>> programs = [];
  String? error;
  String searchQuery = '';
  String selectedTemple = 'All';
  bool calendarView = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted)
      setState(() {
        loading = true;
        error = null;
      });
    try {
      final user = supabase.auth.currentUser!;
      final profile = await supabase
          .from('profiles')
          .select(
              'full_name,role,is_active,avatar_url,can_view_program,can_add_program,can_edit_program,can_delete_program,can_generate_poster,must_change_password')
          .eq('id', user.id)
          .single();
      if (profile['is_active'] != true) {
        await supabase.auth.signOut();
        throw Exception('Your account is inactive. Contact an administrator.');
      }
      isAdmin = profile['role'] == 'admin';
      canView = isAdmin || profile['can_view_program'] == true;
      canAdd = isAdmin || profile['can_add_program'] == true;
      canEdit = isAdmin || profile['can_edit_program'] == true;
      canDelete = isAdmin || profile['can_delete_program'] == true;
      canGeneratePoster = isAdmin || profile['can_generate_poster'] == true;
      mustChangePassword = profile['must_change_password'] == true;
      displayName = profile['full_name']?.toString() ?? '';
      avatarUrl = profile['avatar_url']?.toString();
      if (canView) {
        programs = List<Map<String, dynamic>>.from(await supabase
            .from('programs')
            .select(
                '*, program_participants(user_id), temples(temple_name,lord_name)')
            .eq('status', 'Published')
            .order('program_date'));
        for (final p in programs) {
          p['participant_count'] = await supabase.rpc(
              'get_program_participant_count',
              params: {'p_program_id': p['id']});
        }
      } else {
        programs = [];
      }
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  DateTime _programStart(Map<String, dynamic> p) {
    final date = p['program_date'].toString().substring(0, 10);
    final time = p['start_time'].toString().substring(0, 8);
    return DateTime.parse('${date}T${time}+05:30').toUtc();
  }

  bool _withinCutoff(Map<String, dynamic> p) => !_programStart(p)
      .isAfter(DateTime.now().toUtc().add(const Duration(hours: 24)));

  Future<void> accept(Map<String, dynamic> p) async {
    try {
      await supabase.rpc('accept_program', params: {'p_program_id': p['id']});
      _message('Your participation is confirmed.');
      await load();
    } catch (e) {
      _message(e.toString());
    }
  }

  Future<void> withdraw(Map<String, dynamic> p) async {
    try {
      await supabase.rpc('withdraw_program', params: {'p_program_id': p['id']});
      _message('Your participation has been withdrawn.');
      await load();
    } catch (e) {
      _message(e.toString());
    }
  }

  void _message(String value) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> createProgram() async {
    final result = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const CreateProgramPage()));
    if (result == true) load();
  }

  Future<void> editProgram(Map<String, dynamic> program) async {
    final result = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => EditProgramPage(program: program)));
    if (result == true) load();
  }

  Future<void> openPoster(Map<String, dynamic> program) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => PosterGeneratorPage(program: program)),
    );
  }

  Future<void> deleteProgram(Map<String, dynamic> program) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('Delete program?'),
              content: Text(
                  'Delete \"${program['name'] ?? program['program_name']}\"? This cannot be undone.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete'))
              ],
            ));
    if (confirmed != true) return;
    try {
      await supabase.from('programs').delete().eq('id', program['id']);
      _message('Program deleted.');
      await load();
    } catch (e) {
      _message('Could not delete program: $e');
    }
  }

  Future<void> openProfile() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ProfilePage()));
    load();
  }

  Future<void> openUsers() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AdminUsersPage()));
    load();
  }

  Future<void> openTemples() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AdminTemplesPage()));
    load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final temples = <String>{'All'};
    for (final p in programs) {
      final t = (p['temples'] is Map ? p['temples']['temple_name'] : null)
          ?.toString();
      if (t != null && t.trim().isNotEmpty) temples.add(t.trim());
    }
    final filtered = programs.where((p) {
      final q = searchQuery.toLowerCase();
      final title = '${p['name'] ?? p['program_name'] ?? ''}'.toLowerCase();
      final loc = '${p['location'] ?? ''}'.toLowerCase();
      final temple = (p['temples'] is Map ? p['temples']['temple_name'] : '')
              ?.toString() ??
          '';
      return (q.isEmpty || title.contains(q) || loc.contains(q)) &&
          (selectedTemple == 'All' || temple == selectedTemple);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 16,
        title: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: .10),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: .20))),
              alignment: Alignment.center,
              child: Text('TP',
                  style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800))),
          const SizedBox(width: 10),
          Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('തന്മയി',
                    style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800)),
                Text('PROGRAMS',
                    style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.4,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600)),
              ]),
        ]),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: load,
              icon: const Icon(Icons.refresh)),
          ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeController.mode,
              builder: (context, mode, _) => IconButton(
                  tooltip: 'Toggle theme',
                  onPressed: ThemeController.toggle,
                  icon: Icon(mode == ThemeMode.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined))),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'profile') openProfile();
              if (v == 'users') openUsers();
              if (v == 'temples') openTemples();
              if (v == 'logout') supabase.auth.signOut();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'profile',
                  child: ListTile(
                      leading: Icon(Icons.person_outline),
                      title: Text('My profile'))),
              if (isAdmin)
                const PopupMenuItem(
                    value: 'users',
                    child: ListTile(
                        leading: Icon(Icons.groups_outlined),
                        title: Text('User management'))),
              if (isAdmin)
                const PopupMenuItem(
                    value: 'temples',
                    child: ListTile(
                        leading: Icon(Icons.temple_hindu_outlined),
                        title: Text('Temple management'))),
              const PopupMenuItem(
                  value: 'logout',
                  child: ListTile(
                      leading: Icon(Icons.logout), title: Text('Sign out'))),
            ],
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: CircleAvatar(
                    radius: 17,
                    backgroundImage: avatarUrl == null || avatarUrl!.isEmpty
                        ? null
                        : NetworkImage(avatarUrl!),
                    child: avatarUrl == null || avatarUrl!.isEmpty
                        ? const Icon(Icons.person_outline, size: 19)
                        : null)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const AppUpdateBanner(),
            NavigationBar(
                height: 66,
                selectedIndex: 0,
                onDestinationSelected: (i) {
                  if (i == 1)
                    setState(() => calendarView = true);
                  else if (i == 2 && canAdd)
                    createProgram();
                  else if (i == 3) openProfile();
                },
                destinations: const [
                  NavigationDestination(
                      icon: Icon(Icons.hub_outlined),
                      selectedIcon: Icon(Icons.hub),
                      label: 'Hub'),
                  NavigationDestination(
                      icon: Icon(Icons.calendar_month_outlined),
                      label: 'Calendar'),
                  NavigationDestination(
                      icon: Icon(Icons.add_circle_outline), label: 'Create'),
                  NavigationDestination(
                      icon: Icon(Icons.person_outline), label: 'Profile'),
                ]),
          ])),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: createProgram,
              icon: const Icon(Icons.add),
              label: const Text('Create program'))
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : mustChangePassword
              ? const _PasswordChangeRequired()
              : error != null
                  ? Center(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(error!, textAlign: TextAlign.center)))
                  : !canView
                      ? const Center(
                          child: Text(
                              'You do not have permission to view programs. Contact an administrator.'))
                      : RefreshIndicator(
                          onRefresh: load,
                          child: ListView(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 90),
                              children: [
                                Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                        color: theme.colorScheme
                                            .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                            color: theme
                                                .colorScheme.outlineVariant)),
                                    child: Row(children: [
                                      Expanded(
                                          child: _viewToggle(
                                              'List View',
                                              !calendarView,
                                              () => setState(
                                                  () => calendarView = false))),
                                      Expanded(
                                          child: _viewToggle(
                                              'Calendar View',
                                              calendarView,
                                              () => setState(
                                                  () => calendarView = true))),
                                    ])),
                                const SizedBox(height: 14),
                                TextField(
                                    onChanged: (v) =>
                                        setState(() => searchQuery = v),
                                    decoration: const InputDecoration(
                                        prefixIcon: Icon(Icons.search),
                                        hintText:
                                            'Search programs or locations...',
                                        isDense: true)),
                                const SizedBox(height: 12),
                                SizedBox(
                                    height: 36,
                                    child: ListView(
                                        scrollDirection: Axis.horizontal,
                                        children: temples
                                            .map((t) => Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          right: 8),
                                                  child: ChoiceChip(
                                                      label: Text(t),
                                                      selected:
                                                          selectedTemple == t,
                                                      onSelected: (_) =>
                                                          setState(() =>
                                                              selectedTemple =
                                                                  t),
                                                      selectedColor: theme
                                                          .colorScheme.primary,
                                                      labelStyle: TextStyle(
                                                          color: selectedTemple ==
                                                                  t
                                                              ? (theme.brightness ==
                                                                      Brightness
                                                                          .dark
                                                                  ? Colors.black
                                                                  : Colors
                                                                      .white)
                                                              : theme
                                                                  .colorScheme
                                                                  .onSurface)),
                                                ))
                                            .toList())),
                                const SizedBox(height: 8),
                                if (calendarView)
                                  _calendarSummary(filtered)
                                else if (filtered.isEmpty)
                                  const Padding(
                                      padding: EdgeInsets.only(top: 90),
                                      child: Center(
                                          child: Text(
                                              'No published programs found.')))
                                else
                                  ...filtered
                                      .map((p) => _programCard(p, theme)),
                              ])),
    );
  }

  Widget _viewToggle(String label, bool active, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                color: active
                    ? Theme.of(context).colorScheme.surface
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: .06),
                            blurRadius: 5)
                      ]
                    : []),
            alignment: Alignment.center,
            child: Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: active
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant))),
      );

  Widget _calendarSummary(List<Map<String, dynamic>> items) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(DateFormat('MMMM yyyy').format(DateTime.now()),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            const Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text('Su'),
                  Text('Mo'),
                  Text('Tu'),
                  Text('We'),
                  Text('Th'),
                  Text('Fr'),
                  Text('Sa')
                ]),
            const SizedBox(height: 8),
            GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: DateUtils.getDaysInMonth(
                    DateTime.now().year, DateTime.now().month),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7),
                itemBuilder: (_, i) {
                  final day = i + 1;
                  final hasEvent = items.any((p) {
                    final d = DateTime.tryParse('${p['program_date']}');
                    return d?.year == DateTime.now().year &&
                        d?.month == DateTime.now().month &&
                        d?.day == day;
                  });
                  return Center(
                      child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                              color: hasEvent
                                  ? Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: .14)
                                  : null,
                              shape: BoxShape.circle),
                          child: Center(
                              child: Text('$day',
                                  style: TextStyle(
                                      fontWeight: hasEvent
                                          ? FontWeight.w800
                                          : FontWeight.normal,
                                      color: hasEvent
                                          ? Theme.of(context)
                                              .colorScheme
                                              .primary
                                          : null)))));
                }),
            const Divider(),
            if (items.isEmpty)
              const Text('No programs this month.')
            else
              ...items.map((p) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event, color: AppTheme.teal),
                  title: Text('${p['name'] ?? p['program_name']}'),
                  subtitle: Text('${p['program_date']} • ${p['start_time']}'))),
          ])));

  Widget _programCard(Map<String, dynamic> p, ThemeData theme) {
    final participants =
        List<Map<String, dynamic>>.from(p['program_participants'] ?? []);
    final count =
        (p['participant_count'] as num?)?.toInt() ?? participants.length;
    final max = (p['max_participants'] as num?)?.toInt() ?? 1;
    final alreadyAccepted =
        participants.any((x) => x['user_id'] == supabase.auth.currentUser!.id);
    final full = count >= max;
    final closed = _withinCutoff(p);
    final date =
        DateFormat('EEE, d MMM yyyy').format(DateTime.parse(p['program_date']));
    final temple =
        p['temples'] is Map ? '${p['temples']['temple_name'] ?? ''}' : '';
    return Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      if (temple.isNotEmpty)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                                color: theme.colorScheme.secondary
                                    .withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(6)),
                            child: Text(temple,
                                style: TextStyle(
                                    color: theme.colorScheme.secondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700))),
                      const SizedBox(height: 7),
                      Text('${p['name'] ?? p['program_name'] ?? ''}',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ])),
                Icon(Icons.verified_outlined, color: AppTheme.gold),
              ]),
              const SizedBox(height: 12),
              _detail(Icons.calendar_today_outlined,
                  '$date • ${p['start_time'] ?? ''}'),
              _detail(Icons.location_on_outlined,
                  p['location'] ?? 'Location not specified'),
              if ((p['description'] ?? '').toString().isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(p['description'],
                        style: theme.textTheme.bodySmall)),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('$count / $max participants',
                    style: theme.textTheme.labelSmall),
                Text(full ? 'Fully booked' : '${max - count} slots available',
                    style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.gold, fontWeight: FontWeight.w700))
              ]),
              const SizedBox(height: 7),
              ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                      minHeight: 7,
                      value: (count / max).clamp(0, 1),
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      color: theme.colorScheme.secondary)),
              if (closed)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                        'Accept / Withdraw closed (within 24 hours of start).',
                        style:
                            TextStyle(color: Colors.deepOrange, fontSize: 12))),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Wrap(
                  spacing: 5,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (canGeneratePoster)
                      TextButton.icon(
                          onPressed: () => openPoster(p),
                          icon: const Icon(Icons.palette_outlined, size: 17),
                          label: const Text('Poster')),
                    if (canEdit)
                      TextButton.icon(
                          onPressed: () => editProgram(p),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text('Edit')),
                    if (canDelete)
                      TextButton.icon(
                          onPressed: () => deleteProgram(p),
                          style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.error),
                          icon: const Icon(Icons.delete_outline, size: 17),
                          label: const Text('Delete')),
                    if (!isAdmin && alreadyAccepted)
                      OutlinedButton(
                          onPressed: closed ? null : () => withdraw(p),
                          child: const Text('Withdraw'))
                    else if (!isAdmin && !full)
                      FilledButton(
                          onPressed: closed ? null : () => accept(p),
                          child: const Text('Accept program'))
                    else if (!isAdmin && full)
                      const Chip(label: Text('Fully booked')),
                  ]),
            ])));
  }

  Widget _detail(IconData icon, String value) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Icon(icon, size: 17),
        const SizedBox(width: 8),
        Expanded(child: Text(value))
      ]));
}

class _PasswordChangeRequired extends StatelessWidget {
  const _PasswordChangeRequired();
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_reset, size: 52),
            const SizedBox(height: 12),
            const Text(
                'Please change your temporary password before continuing.'),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const UpdatePasswordPage())),
                child: const Text('Change password')),
          ])));
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final mobile = TextEditingController();
  bool loading = true, saving = false;
  String? avatarUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    mobile.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final user = supabase.auth.currentUser!;
      final p = await supabase
          .from('profiles')
          .select('full_name,email,mobile_number,avatar_url')
          .eq('id', user.id)
          .single();
      name.text = p['full_name'] ?? '';
      email.text = user.email ?? p['email'] ?? '';
      mobile.text = p['mobile_number'] ?? '';
      avatarUrl = p['avatar_url'];
    } catch (e) {
      _msg('Could not load profile: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  void _msg(String s) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _pickAvatar() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 900,
    );

    if (image == null || !mounted) return;

    setState(() => saving = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw Exception('User is not authenticated.');
      }

      final uid = user.id;
      final ext = image.name.contains('.')
          ? image.name.split('.').last.toLowerCase()
          : 'jpg';
      final bytes = await image.readAsBytes();

      // A unique object path prevents the old image from being served
      // from an intermediary or device cache after an avatar replacement.
      final path = '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';

      await supabase.storage.from('avatars').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: false,
              contentType: image.mimeType ?? 'image/jpeg',
            ),
          );

      final publicUrl = supabase.storage.from('avatars').getPublicUrl(path);

      // RLS restricts this update to the signed-in user's own profile.
      // Column-level grants restrict the update to avatar_url.
      final updatedProfile = await supabase
          .from('profiles')
          .update({'avatar_url': publicUrl})
          .eq('id', uid)
          .select('id, avatar_url')
          .maybeSingle();

      if (updatedProfile == null) {
        throw Exception(
          'No profile row was updated. Verify the profile row and the '
          '"Users can update own basic profile" RLS policy.',
        );
      }

      final savedUrl = updatedProfile['avatar_url']?.toString();
      if (savedUrl == null || savedUrl.isEmpty) {
        throw Exception('The database did not return the saved avatar URL.');
      }

      if (!mounted) return;
      setState(() => avatarUrl = savedUrl);
      _msg('Profile picture updated successfully.');
    } catch (e) {
      _msg('Image upload failed: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty) {
      _msg('Name is required.');
      return;
    }
    setState(() => saving = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      await supabase.from('profiles').update({
        'full_name': name.text.trim(),
        'mobile_number': mobile.text.trim().isEmpty ? null : mobile.text.trim()
      }).eq('id', uid);
      final newEmail = email.text.trim();
      if (newEmail.isNotEmpty &&
          newEmail.toLowerCase() !=
              (supabase.auth.currentUser!.email ?? '').toLowerCase()) {
        await supabase.auth.updateUser(UserAttributes(email: newEmail));
        _msg('Profile saved. Check your email to confirm the email change.');
      } else {
        _msg('Profile saved.');
      }
    } catch (e) {
      _msg('Could not save profile: $e');
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              Center(
                  child: Column(children: [
                GestureDetector(
                    onTap: saving ? null : _pickAvatar,
                    child: CircleAvatar(
                        radius: 48,
                        backgroundImage:
                            avatarUrl == null ? null : NetworkImage(avatarUrl!),
                        child: avatarUrl == null
                            ? const Icon(Icons.person, size: 48)
                            : null)),
                TextButton.icon(
                    onPressed: saving ? null : _pickAvatar,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Change picture'))
              ])),
              TextField(
                  controller: name,
                  decoration: const InputDecoration(
                      labelText: 'Full name', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email',
                      helperText: 'Changing email requires confirmation.',
                      border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(
                  controller: mobile,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Mobile number',
                      border: OutlineInputBorder())),
              const SizedBox(height: 18),
              FilledButton(
                  onPressed: saving ? null : _save,
                  child: Text(saving ? 'Saving...' : 'Save profile')),
              const SizedBox(height: 12),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.mode,
                builder: (context, mode, _) => Card(
                  child: SwitchListTile(
                    secondary: Icon(mode == ThemeMode.dark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined),
                    title: const Text('Dark theme'),
                    subtitle: const Text('Use the premium dark appearance'),
                    value: mode == ThemeMode.dark,
                    onChanged: (enabled) => ThemeController.setMode(
                        enabled ? ThemeMode.dark : ThemeMode.light),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const UpdatePasswordPage())),
                  child: const Text('Change password')),
            ]));
}

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});
  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  bool loading = true;
  List<Map<String, dynamic>> users = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _msg(String s) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _load() async {
    try {
      users = List<Map<String, dynamic>>.from(await supabase
          .from('profiles')
          .select(
              'id,full_name,email,mobile_number,role,is_active,can_view_program,can_add_program,can_edit_program,can_delete_program,can_generate_poster,must_change_password')
          .order('full_name'));
    } catch (e) {
      _msg('Could not load users: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _createUser() async {
    final result = await showDialog<Map<String, String>>(
        context: context, builder: (_) => const _CreateUserDialog());
    if (result == null) return;
    try {
      final response =
          await supabase.functions.invoke('admin-create-user', body: result);
      if (response.status < 200 || response.status >= 300)
        throw Exception(response.data);
      _msg(
          'User created. Ask the user to sign in and change the temporary password.');
      await _load();
    } catch (e) {
      _msg('User creation failed: $e');
    }
  }

  Future<void> _editUser(Map<String, dynamic> user) async {
    if (user['role'] == 'admin') {
      _msg('Administrator accounts retain all permissions.');
      return;
    }
    final result = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _UserPermissionDialog(user: user));
    if (result == null) return;
    try {
      final response = await supabase.functions.invoke(
        'admin-update-user',
        body: {
          'user_id': user['id'],
          ...result,
        },
      );
      if (response.status < 200 || response.status >= 300) {
        throw Exception(response.data);
      }
      _msg('User details and permissions updated.');
      await _load();
    } catch (e) {
      _msg('Could not update user: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('User Management')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _createUser,
          icon: const Icon(Icons.person_add),
          label: const Text('Add user')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: users.length,
                  itemBuilder: (_, i) {
                    final u = users[i];
                    final admin = u['role'] == 'admin';
                    return Card(
                        child: ListTile(
                            leading:
                                const CircleAvatar(child: Icon(Icons.person)),
                            title: Text(u['full_name'] ?? ''),
                            subtitle: Text(
                                '${u['email']}\n${u['is_active'] == true ? 'Active' : 'Inactive'}${admin ? ' • Administrator' : ''}'),
                            isThreeLine: true,
                            trailing: IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: admin ? null : () => _editUser(u))));
                  })));
}

class _CreateUserDialog extends StatefulWidget {
  const _CreateUserDialog();
  @override
  State<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends State<_CreateUserDialog> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: const Text('Create user'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Full name')),
            TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email')),
            TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Temporary password (min 8 characters)'))
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () {
                  if (name.text.trim().isEmpty ||
                      !email.text.contains('@') ||
                      password.text.length < 8) return;
                  Navigator.pop(context, {
                    'full_name': name.text.trim(),
                    'email': email.text.trim(),
                    'password': password.text
                  });
                },
                child: const Text('Create'))
          ]);
}

class _UserPermissionDialog extends StatefulWidget {
  final Map<String, dynamic> user;
  const _UserPermissionDialog({required this.user});
  @override
  State<_UserPermissionDialog> createState() => _UserPermissionDialogState();
}

class _UserPermissionDialogState extends State<_UserPermissionDialog> {
  late final TextEditingController fullName =
      TextEditingController(text: widget.user['full_name'] ?? '');
  late final TextEditingController mobileNumber =
      TextEditingController(text: widget.user['mobile_number'] ?? '');
  @override
  void dispose() {
    fullName.dispose();
    mobileNumber.dispose();
    super.dispose();
  }

  late bool view = widget.user['can_view_program'] == true;
  late bool add = widget.user['can_add_program'] == true;
  late bool edit = widget.user['can_edit_program'] == true;
  late bool delete = widget.user['can_delete_program'] == true;
  late bool poster = widget.user['can_generate_poster'] == true;
  late bool active = widget.user['is_active'] == true;
  @override
  Widget build(BuildContext context) => AlertDialog(
          title: Text('Permissions: ${widget.user['full_name']}'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: fullName,
                decoration: const InputDecoration(labelText: 'Full name')),
            TextField(
                controller: mobileNumber,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile number')),
            SwitchListTile(
                title: const Text('Active account'),
                value: active,
                onChanged: (v) => setState(() => active = v)),
            const Divider(),
            CheckboxListTile(
                title: const Text('View programs'),
                value: view,
                onChanged: (v) => setState(() => view = v ?? false)),
            CheckboxListTile(
                title: const Text('Add programs'),
                value: add,
                onChanged: (v) => setState(() => add = v ?? false)),
            CheckboxListTile(
                title: const Text('Edit programs'),
                value: edit,
                onChanged: (v) => setState(() => edit = v ?? false)),
            CheckboxListTile(
                title: const Text('Delete programs'),
                value: delete,
                onChanged: (v) => setState(() => delete = v ?? false)),
            CheckboxListTile(
                title: const Text('Generate posters'),
                subtitle:
                    const Text('Allow this user to generate program posters'),
                value: poster,
                onChanged: (v) => setState(() => poster = v ?? false))
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, {
                      'full_name': fullName.text.trim(),
                      'mobile_number': mobileNumber.text.trim().isEmpty
                          ? null
                          : mobileNumber.text.trim(),
                      'is_active': active,
                      'can_view_program': view,
                      'can_add_program': add,
                      'can_edit_program': edit,
                      'can_delete_program': delete,
                      'can_generate_poster': poster
                    }),
                child: const Text('Save'))
          ]);
}

class PosterParticipantsDialog extends StatefulWidget {
  final Map<String, dynamic> program;
  const PosterParticipantsDialog({super.key, required this.program});

  @override
  State<PosterParticipantsDialog> createState() =>
      _PosterParticipantsDialogState();
}

class _PosterParticipantsDialogState extends State<PosterParticipantsDialog> {
  late Future<List<Map<String, dynamic>>> participantsFuture;

  @override
  void initState() {
    super.initState();
    participantsFuture = _loadParticipants();
  }

  Future<List<Map<String, dynamic>>> _loadParticipants() async {
    final result = await supabase.rpc(
      'get_program_poster_participants',
      params: {'p_program_id': widget.program['id']},
    );
    return List<Map<String, dynamic>>.from(result as List);
  }

  String _acceptedAt(dynamic value) {
    if (value == null) return 'Acceptance time unavailable';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    return DateFormat('d MMM yyyy, h:mm a').format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final programName =
        (widget.program['name'] ?? widget.program['program_name'] ?? 'Program')
            .toString();
    return AlertDialog(
      title: Text('Poster participants'),
      content: SizedBox(
        width: 520,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: participantsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    'Could not load poster participants.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final participants = snapshot.data ?? [];
            if (participants.isEmpty) {
              return const SizedBox(
                height: 100,
                child: Center(child: Text('No accepted participants yet.')),
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(programName,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('${participants.length} accepted participant(s)'),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: participants.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final participant = participants[index];
                      final name =
                          (participant['full_name'] ?? 'Unnamed participant')
                              .toString();
                      final avatar = participant['avatar_url']?.toString();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundImage:
                              avatar != null && avatar.trim().isNotEmpty
                                  ? NetworkImage(avatar)
                                  : null,
                          child: avatar == null || avatar.trim().isEmpty
                              ? const Icon(Icons.person_outline)
                              : null,
                        ),
                        title: Text(name),
                        subtitle: Text(_acceptedAt(participant['accepted_at'])),
                        trailing: Text('#${index + 1}'),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class EditProgramPage extends StatefulWidget {
  final Map<String, dynamic> program;
  const EditProgramPage({super.key, required this.program});
  @override
  State<EditProgramPage> createState() => _EditProgramPageState();
}

class _EditProgramPageState extends State<EditProgramPage> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController name = TextEditingController(
      text: widget.program['name'] ?? widget.program['program_name'] ?? '');
  late final TextEditingController location =
      TextEditingController(text: widget.program['location'] ?? '');
  late final TextEditingController description =
      TextEditingController(text: widget.program['description'] ?? '');
  late final TextEditingController capacity =
      TextEditingController(text: '${widget.program['max_participants']}');
  late DateTime date = DateTime.parse(widget.program['program_date']);
  late TimeOfDay time = _parseTime(widget.program['start_time'].toString());
  late String? selectedTempleId;
  List<Map<String, dynamic>> temples = [];
  bool templesLoading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    selectedTempleId = widget.program['temple_id']?.toString();
    _loadTemples();
  }

  Future<void> _loadTemples() async {
    try {
      final rows = await fetchActiveTemples();
      if (!mounted) return;
      setState(() {
        temples = rows;
        if (selectedTempleId != null &&
            !temples.any((t) => t['id'].toString() == selectedTempleId)) {
          selectedTempleId = null;
        }
        templesLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => templesLoading = false);
    }
  }

  TimeOfDay _parseTime(String value) {
    final p = value.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  @override
  void dispose() {
    name.dispose();
    location.dispose();
    description.dispose();
    capacity.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      await supabase.from('programs').update({
        'name': name.text.trim(),
        'program_date': DateFormat('yyyy-MM-dd').format(date),
        'start_time':
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00',
        'location': location.text.trim(),
        'description': description.text.trim(),
        'max_participants': int.parse(capacity.text),
        'temple_id': selectedTempleId,
      }).eq('id', widget.program['id']);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not update program: $e')));
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            leading: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back)),
            title: const Text('Edit Program'),
            actions: [
              IconButton(
                  onPressed: ThemeController.toggle,
                  icon: const Icon(Icons.dark_mode_outlined))
            ]),
        body: Form(
            key: formKey,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text('Program details',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              TextFormField(
                  controller: name,
                  decoration:
                      const InputDecoration(labelText: 'Program name *'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter program name'
                      : null),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                              context: context,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 3650)),
                              initialDate: date);
                          if (d != null) setState(() => date = d);
                        },
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(DateFormat('dd MMM yyyy').format(date)))),
                const SizedBox(width: 10),
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(
                              context: context, initialTime: time);
                          if (t != null) setState(() => time = t);
                        },
                        icon: const Icon(Icons.schedule),
                        label: Text(time.format(context))))
              ]),
              const SizedBox(height: 14),
              TextFormField(
                  controller: location,
                  decoration: const InputDecoration(
                      labelText: 'Location *',
                      prefixIcon: Icon(Icons.location_on_outlined)),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter location' : null),
              const SizedBox(height: 14),
              if (templesLoading)
                const LinearProgressIndicator()
              else
                DropdownButtonFormField<String>(
                    value: selectedTempleId,
                    decoration: const InputDecoration(labelText: 'Temple'),
                    items: [
                      const DropdownMenuItem<String>(
                          value: null, child: Text('No temple selected')),
                      ...temples.map((t) => DropdownMenuItem<String>(
                          value: t['id'].toString(),
                          child: Text('${t['temple_name']} — ${t['lord_name']}',
                              overflow: TextOverflow.ellipsis)))
                    ],
                    onChanged: (v) => setState(() => selectedTempleId = v)),
              const SizedBox(height: 14),
              TextFormField(
                  controller: capacity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Maximum participants *'),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n == null || n < 1
                        ? 'Enter a positive whole number'
                        : null;
                  }),
              const SizedBox(height: 14),
              TextFormField(
                  controller: description,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 22),
              FilledButton.icon(
                  onPressed: saving ? null : save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(saving ? 'Saving...' : 'Save changes')),
            ])),
      );
}

class AdminTemplesPage extends StatefulWidget {
  const AdminTemplesPage({super.key});

  @override
  State<AdminTemplesPage> createState() => _AdminTemplesPageState();
}

class _AdminTemplesPageState extends State<AdminTemplesPage> {
  List<Map<String, dynamic>> temples = [];
  bool loading = true;
  String? error;

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await supabase
          .from('temples')
          .select('id,temple_name,lord_name,location,is_active')
          .order('temple_name');
      temples = List<Map<String, dynamic>>.from(rows);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> editTemple([Map<String, dynamic>? temple]) async {
    final name =
        TextEditingController(text: temple?['temple_name']?.toString() ?? '');
    final lord =
        TextEditingController(text: temple?['lord_name']?.toString() ?? '');
    final location =
        TextEditingController(text: temple?['location']?.toString() ?? '');
    final key = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(temple == null ? 'Add temple' : 'Edit temple'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: key,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Temple name *'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter temple name'
                      : null,
                ),
                TextFormField(
                  controller: lord,
                  decoration: const InputDecoration(
                      labelText: 'Presiding deity / Lord name *'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter deity name' : null,
                ),
                TextFormField(
                  controller: location,
                  decoration: const InputDecoration(
                      labelText: 'Temple location (optional)'),
                ),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (!key.currentState!.validate()) return;
              try {
                final values = {
                  'temple_name': name.text.trim(),
                  'lord_name': lord.text.trim(),
                  'location': location.text.trim().isEmpty
                      ? null
                      : location.text.trim(),
                  'is_active': true,
                };
                if (temple == null) {
                  await supabase.from('temples').insert({
                    ...values,
                    'created_by': supabase.auth.currentUser!.id,
                  });
                } else {
                  await supabase
                      .from('temples')
                      .update(values)
                      .eq('id', temple['id']);
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } catch (e) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('Could not save temple: $e')),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    lord.dispose();
    location.dispose();
    if (saved == true) load();
  }

  Future<void> deactivateTemple(Map<String, dynamic> temple) async {
    try {
      await supabase
          .from('temples')
          .update({'is_active': false}).eq('id', temple['id']);
      load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not deactivate temple: $e')),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Temple management')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => editTemple(),
          icon: const Icon(Icons.add),
          label: const Text('Add temple'),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: Padding(
                        padding: const EdgeInsets.all(20), child: Text(error!)))
                : temples.isEmpty
                    ? const Center(child: Text('No temples added yet.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: temples.length,
                        itemBuilder: (context, index) {
                          final temple = temples[index];
                          final active = temple['is_active'] == true;
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.temple_hindu),
                              title:
                                  Text(temple['temple_name']?.toString() ?? ''),
                              subtitle: Text([
                                temple['lord_name']?.toString() ?? '',
                                temple['location']?.toString() ?? '',
                                active ? 'Active' : 'Inactive',
                              ].where((s) => s.isNotEmpty).join(' • ')),
                              trailing: Wrap(spacing: 0, children: [
                                IconButton(
                                    tooltip: 'Edit',
                                    onPressed: () => editTemple(temple),
                                    icon: const Icon(Icons.edit_outlined)),
                                if (active)
                                  IconButton(
                                    tooltip: 'Deactivate',
                                    onPressed: () => deactivateTemple(temple),
                                    icon: const Icon(Icons.archive_outlined),
                                  ),
                              ]),
                            ),
                          );
                        },
                      ),
      );
}

class CreateProgramPage extends StatefulWidget {
  const CreateProgramPage({super.key});
  @override
  State<CreateProgramPage> createState() => _CreateProgramPageState();
}

class _CreateProgramPageState extends State<CreateProgramPage> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final location = TextEditingController();
  final description = TextEditingController();
  final capacity = TextEditingController(text: '10');
  DateTime? date;
  TimeOfDay? time;
  String? selectedTempleId;
  List<Map<String, dynamic>> temples = [];
  bool templesLoading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _loadTemples();
  }

  Future<void> _loadTemples() async {
    try {
      final rows = await fetchActiveTemples();
      if (!mounted) return;
      setState(() {
        temples = rows;
        templesLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => templesLoading = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    location.dispose();
    description.dispose();
    capacity.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate() || date == null || time == null)
      return;
    setState(() => saving = true);
    try {
      final user = supabase.auth.currentUser!;
      await supabase.from('programs').insert({
        'name': name.text.trim(),
        'program_date': DateFormat('yyyy-MM-dd').format(date!),
        'start_time':
            '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}:00',
        'location': location.text.trim(),
        'description': description.text.trim(),
        'max_participants': int.parse(capacity.text),
        'status': 'Published',
        'created_by': user.id,
        'temple_id': selectedTempleId,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not create program: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
          leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back)),
          title: const Text('Create Program'),
          actions: [
            IconButton(
                onPressed: ThemeController.toggle,
                icon: const Icon(Icons.dark_mode_outlined))
          ]),
      bottomNavigationBar: SafeArea(
          top: false,
          child: NavigationBar(
              height: 64,
              selectedIndex: 2,
              onDestinationSelected: (i) {
                if (i == 0) Navigator.pop(context);
              },
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.hub_outlined), label: 'Hub'),
                NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    label: 'Calendar'),
                NavigationDestination(
                    icon: Icon(Icons.add_circle), label: 'Create'),
                NavigationDestination(
                    icon: Icon(Icons.palette_outlined), label: 'Poster')
              ])),
      body: Form(
          key: formKey,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color:
                            theme.colorScheme.secondary.withValues(alpha: .08),
                        border: Border.all(
                            color: theme.colorScheme.secondary
                                .withValues(alpha: .20)),
                        borderRadius: BorderRadius.circular(14)),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline,
                              color: theme.colorScheme.secondary),
                          const SizedBox(width: 10),
                          const Expanded(
                              child: Text(
                                  'Fill in the essential details below to register a traditional performance or temple event within the Tanmayi network.'))
                        ])),
                const SizedBox(height: 20),
                _formLabel('Program name *'),
                TextFormField(
                    controller: name,
                    decoration:
                        const InputDecoration(hintText: 'Enter program name'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter program name'
                        : null),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        _formLabel('Program date *'),
                        OutlinedButton.icon(
                            onPressed: () async {
                              final d = await showDatePicker(
                                  context: context,
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 3650)),
                                  initialDate: date ?? DateTime.now());
                              if (d != null) setState(() => date = d);
                            },
                            icon: const Icon(Icons.calendar_today_outlined,
                                size: 17),
                            label: Text(date == null
                                ? 'Select date'
                                : DateFormat('dd MMM yyyy').format(date!)))
                      ])),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        _formLabel('Start time *'),
                        OutlinedButton.icon(
                            onPressed: () async {
                              final t = await showTimePicker(
                                  context: context,
                                  initialTime: time ?? TimeOfDay.now());
                              if (t != null) setState(() => time = t);
                            },
                            icon: const Icon(Icons.schedule, size: 17),
                            label: Text(time?.format(context) ?? 'Select time'))
                      ]))
                ]),
                if (date == null || time == null)
                  Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Date and start time are required.',
                          style: TextStyle(
                              color: theme.colorScheme.error, fontSize: 12))),
                const SizedBox(height: 16),
                _formLabel('Location *'),
                TextFormField(
                    controller: location,
                    decoration: const InputDecoration(
                        hintText: 'Enter program location',
                        prefixIcon: Icon(Icons.location_on_outlined)),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter location'
                        : null),
                const SizedBox(height: 16),
                _formLabel('Temple'),
                if (templesLoading)
                  const LinearProgressIndicator()
                else
                  DropdownButtonFormField<String>(
                      value: selectedTempleId,
                      decoration:
                          const InputDecoration(hintText: 'Select temple'),
                      items: [
                        const DropdownMenuItem<String>(
                            value: null, child: Text('No temple selected')),
                        ...temples.map((t) => DropdownMenuItem<String>(
                            value: t['id'].toString(),
                            child: Text(
                                '${t['temple_name']} — ${t['lord_name']}',
                                overflow: TextOverflow.ellipsis)))
                      ],
                      onChanged: (v) => setState(() => selectedTempleId = v)),
                const SizedBox(height: 16),
                _formLabel('Maximum participants *'),
                Row(children: [
                  Expanded(
                      child: TextFormField(
                          controller: capacity,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(hintText: 'Capacity'),
                          validator: (v) {
                            final n = int.tryParse(v ?? '');
                            return n == null || n < 1
                                ? 'Enter a positive whole number'
                                : null;
                          })),
                  const SizedBox(width: 12),
                  Text('MAX',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant))
                ]),
                const SizedBox(height: 16),
                _formLabel('Description'),
                TextFormField(
                    controller: description,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        hintText: 'Add details about the program...')),
                const SizedBox(height: 24),
                FilledButton.icon(
                    onPressed: saving ? null : save,
                    icon: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.publish_outlined),
                    label: Text(saving ? 'Publishing...' : 'Publish program')),
                const SizedBox(height: 8),
                Text(
                    'This publishes the program immediately to all active users.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ])),
    );
  }

  Widget _formLabel(String label) => Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(label,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w600)));
}

class UpdatePasswordPage extends StatefulWidget {
  const UpdatePasswordPage({super.key});

  @override
  State<UpdatePasswordPage> createState() => _UpdatePasswordPageState();
}

class _UpdatePasswordPageState extends State<UpdatePasswordPage> {
  final password = TextEditingController();
  final confirmPassword = TextEditingController();

  bool loading = false;
  bool showPassword = false;
  bool showConfirmPassword = false;
  String? error;

  @override
  void dispose() {
    password.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> updatePassword() async {
    final newPassword = password.text;
    final confirmation = confirmPassword.text;

    if (newPassword.length < 8) {
      setState(() => error = 'Password must contain at least 8 characters.');
      return;
    }

    if (newPassword != confirmation) {
      setState(() => error = 'Passwords do not match.');
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      await supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      try {
        await supabase.rpc('complete_initial_password_change');
      } catch (_) {/* Recovery flows may not have this flag set. */}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully. Please sign in.'),
        ),
      );
      await supabase.auth.signOut();
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = 'Password update failed: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set New Password')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_reset, size: 64, color: Colors.teal),
                const SizedBox(height: 20),
                Text(
                  'Create a new password',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: password,
                  obscureText: !showPassword,
                  decoration: InputDecoration(
                    labelText: 'New password',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                        icon: Icon(showPassword
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () =>
                            setState(() => showPassword = !showPassword)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPassword,
                  obscureText: !showConfirmPassword,
                  onSubmitted: (_) => updatePassword(),
                  decoration: InputDecoration(
                    labelText: 'Confirm new password',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                        icon: Icon(showConfirmPassword
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () => setState(
                            () => showConfirmPassword = !showConfirmPassword)),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: loading ? null : updatePassword,
                  child: Text(loading ? 'Updating...' : 'Update Password'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
