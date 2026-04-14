import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../chat/screens/chats_list_screen.dart';

// ── SPLASH ────────────────────────────────────────────────
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    return switch (auth.status) {
      AuthStatus.loading   => const _Splash(),
      AuthStatus.authed    => const ChatsListScreen(),
      AuthStatus.unauthed  => const LoginScreen(),
    };
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.darkBg,
    body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 90, height: 90,
        decoration: BoxDecoration(color: AppColors.darkAccent, borderRadius: BorderRadius.circular(24)),
        child: const Icon(Icons.send_rounded, color: Colors.white, size: 46)),
      const SizedBox(height: 20),
      const Text('Gram', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
      const SizedBox(height: 40),
      const CircularProgressIndicator(strokeWidth: 2, color: AppColors.darkAccentLt),
    ])),
  );
}

// ── LOGIN ─────────────────────────────────────────────────
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _lCtrl = TextEditingController();
  final _pCtrl = TextEditingController();
  bool _obs = true;

  @override
  void dispose() { _lCtrl.dispose(); _pCtrl.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_lCtrl.text.trim().isEmpty || _pCtrl.text.isEmpty) return;
    await ref.read(authProvider.notifier).login(_lCtrl.text.trim(), _pCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final loading = auth.status == AuthStatus.loading;
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(children: [
          Container(width: 72, height: 72,
            decoration: BoxDecoration(color: AppColors.darkAccent, borderRadius: BorderRadius.circular(20)),
            child: const Icon(Icons.send_rounded, color: Colors.white, size: 38)),
          const SizedBox(height: 20),
          const Text('Gram', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Войдите в аккаунт', style: TextStyle(color: AppColors.darkText2, fontSize: 14)),
          const SizedBox(height: 36),
          if (auth.error != null) ...[
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
              child: Text(auth.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13))),
            const SizedBox(height: 16),
          ],
          _Field(ctrl: _lCtrl, hint: 'Телефон, email или username', icon: Icons.person_outline),
          const SizedBox(height: 12),
          _Field(ctrl: _pCtrl, hint: 'Пароль', icon: Icons.lock_outline, obs: _obs,
            onToggle: () => setState(() => _obs = !_obs), onSubmit: _submit),
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, height: 50,
            child: ElevatedButton(
              onPressed: loading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : const Text('Войти', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)))),
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
            child: const Text('Нет аккаунта? Зарегистрироваться', style: TextStyle(color: AppColors.darkAccentLt))),
        ]),
      ))),
    );
  }
}

// ── REGISTER ──────────────────────────────────────────────
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegState();
}

class _RegState extends ConsumerState<RegisterScreen> {
  final _nCtrl = TextEditingController();
  final _lCtrl = TextEditingController();
  final _pCtrl = TextEditingController();
  bool _obs = true;

  @override
  void dispose() { _nCtrl.dispose(); _lCtrl.dispose(); _pCtrl.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_nCtrl.text.trim().isEmpty || _lCtrl.text.trim().isEmpty || _pCtrl.text.isEmpty) return;
    final l = _lCtrl.text.trim();
    await ref.read(authProvider.notifier).register(_nCtrl.text.trim(), _pCtrl.text,
      phone: RegExp(r'^\+?\d+$').hasMatch(l) ? l : null,
      email: l.contains('@') ? l : null,
      username: (!RegExp(r'^\+?\d+$').hasMatch(l) && !l.contains('@')) ? l : null);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final loading = auth.status == AuthStatus.loading;
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      appBar: AppBar(backgroundColor: Colors.transparent, iconTheme: const IconThemeData(color: AppColors.darkText2)),
      body: SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(children: [
          const Text('Регистрация', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 28),
          if (auth.error != null) ...[
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
              child: Text(auth.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13))),
            const SizedBox(height: 16),
          ],
          _Field(ctrl: _nCtrl, hint: 'Имя', icon: Icons.badge_outlined),
          const SizedBox(height: 12),
          _Field(ctrl: _lCtrl, hint: 'Телефон, email или username', icon: Icons.alternate_email),
          const SizedBox(height: 12),
          _Field(ctrl: _pCtrl, hint: 'Пароль', icon: Icons.lock_outline, obs: _obs,
            onToggle: () => setState(() => _obs = !_obs), onSubmit: _submit),
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, height: 50,
            child: ElevatedButton(
              onPressed: loading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : const Text('Создать аккаунт', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)))),
        ]),
      )),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController ctrl;
  final String hint;
  final IconData icon;
  final bool obs;
  final VoidCallback? onToggle;
  final VoidCallback? onSubmit;

  const _Field({required this.ctrl, required this.hint, required this.icon,
    this.obs = false, this.onToggle, this.onSubmit});

  @override
  Widget build(BuildContext context) => TextField(
    controller: ctrl, obscureText: obs,
    onSubmitted: (_) => onSubmit?.call(),
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      hintText: hint, hintStyle: const TextStyle(color: AppColors.darkText2),
      filled: true, fillColor: AppColors.darkBg2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      prefixIcon: Icon(icon, color: AppColors.darkText2, size: 20),
      suffixIcon: onToggle != null
        ? IconButton(icon: Icon(obs ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: AppColors.darkText2, size: 20), onPressed: onToggle)
        : null,
    ),
  );
}
