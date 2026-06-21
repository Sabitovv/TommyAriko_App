import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_controller.dart';
import 'models.dart';
import 'theme.dart';
import 'warranty_api.dart';
import 'widgets.dart';

void main() {
  runApp(const ProviderScope(child: TommyArikoApp()));
}

class TommyArikoApp extends StatelessWidget {
  const TommyArikoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tommy Ariko Warranty',
      theme: ArikoTheme.light(),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [ArikoColors.deepInk, ArikoColors.primaryDark, ArikoColors.primary],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: .28)),
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 44),
                ),
                const SizedBox(height: 24),
                const Text(
                  'ARIKO',
                  style: TextStyle(color: Colors.white, fontSize: 34, letterSpacing: 6, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Text(
                  'Цифровая гарантия на инструмент',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ArikoColors.primaryDark),
                  onPressed: () {
                    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
                  },
                  child: const Text('Начать'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(appControllerProvider.notifier).bootstrap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final api = ref.read(apiProvider);

    if (state.isBooting) {
      return const Scaffold(
        backgroundColor: ArikoColors.deepInk,
        body: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    final activeSession = state.session;
    if (activeSession == null) {
      return const AuthScreen();
    }

    final account = activeSession.user;
    final pages = [
      HomeTab(
        account: account,
        warranties: state.warranties,
        isLoading: state.isLoadingWarranties,
        onActivate: _openActivation,
        onRefresh: () => ref.read(appControllerProvider.notifier).loadWarranties(),
        onOpenWarranties: () => setState(() => index = 1),
      ),
      WarrantiesTab(
        warranties: state.warranties,
        isLoading: state.isLoadingWarranties,
        errorText: state.warrantiesError,
        onRefresh: () => ref.read(appControllerProvider.notifier).loadWarranties(),
        onOpenCertificate: _openCertificate,
        onCreate: _openActivation,
      ),
      RewardsTab(defaultName: account.fullName, defaultEmail: account.email),
      ProfileTab(
        account: account,
        onLogout: () async {
          await ref.read(appControllerProvider.notifier).logout();
          if (mounted) {
            setState(() => index = 0);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Вы вышли из аккаунта')),
            );
          }
        },
      ),
    ];

    return Scaffold(
      body: SafeArea(child: pages[index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: 'Главная'),
          NavigationDestination(icon: Icon(Icons.verified_outlined), selectedIcon: Icon(Icons.verified_rounded), label: 'Гарантии'),
          NavigationDestination(icon: Icon(Icons.business_center_outlined), selectedIcon: Icon(Icons.business_center_rounded), label: 'Скоро'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person_rounded), label: 'Профиль'),
        ],
      ),
    );
  }

  Future<void> _openActivation() async {
    final account = ref.read(appControllerProvider).session?.user;
    if (account == null) return;

    final item = await Navigator.of(context).push<WarrantyItem>(
      MaterialPageRoute(builder: (_) => ActivateWarrantyScreen(api: ref.read(apiProvider), account: account)),
    );
    if (item != null) {
      await ref.read(appControllerProvider.notifier).loadWarranties();
      if (!mounted) return;
      setState(() => index = 1);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Заявка успешно отправлена'), backgroundColor: Colors.green),
      );
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => WarrantySuccessScreen(item: item)));
    }
  }

  Future<void> _openCertificate(String fileId) async {
    final opened = await launchUrl(Uri.parse(ref.read(apiProvider).fileDownloadUrl(fileId)), mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось открыть PDF-талон')));
    }
  }
}

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final formKey = GlobalKey<FormState>();
  final fullName = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  final codeController = TextEditingController();
  final newPassword = TextEditingController();
  final confirmNewPassword = TextEditingController();
  bool isRegister = false;
  bool isForgotPassword = false;
  bool isSubmitting = false;
  bool showPassword = false;
  bool emailCodeSent = false;
  String verificationId = '';
  String? errorText;

  @override
  void dispose() {
    fullName.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    codeController.dispose();
    newPassword.dispose();
    confirmNewPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
            children: [
              Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: ArikoColors.primaryDark,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 30),
                  ),
                  const SizedBox(height: 16),
                  const Text('Tommy Ariko', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
                  const SizedBox(height: 4),
                  Text(
                    isForgotPassword ? 'Восстановление пароля' : (isRegister ? 'Создайте аккаунт' : 'Войдите в аккаунт'),
                    style: TextStyle(color: ArikoColors.muted, fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ],
              ),
              const SizedBox(height: 36),
              if (isForgotPassword) ...[
                _Input(
                  controller: email,
                  label: 'Email',
                  hint: 'name@email.com',
                  icon: Icons.mail_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: _emailValidator,
                ),
                if (emailCodeSent) ...[
                  _Input(
                    controller: codeController,
                    label: 'Код из письма',
                    hint: '000000',
                    icon: Icons.pin_rounded,
                    keyboardType: TextInputType.number,
                  ),
                  _Input(
                    controller: newPassword,
                    label: 'Новый пароль',
                    hint: 'Минимум 8 символов',
                    icon: Icons.lock_rounded,
                    obscureText: !showPassword,
                    validator: (v) {
                      if (v == null || v.trim().length < 8) return 'Минимум 8 символов';
                      return null;
                    },
                    suffixIcon: IconButton(
                      tooltip: showPassword ? 'Скрыть пароль' : 'Показать пароль',
                      onPressed: () => setState(() => showPassword = !showPassword),
                      icon: Icon(showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    ),
                  ),
                  _Input(
                    controller: confirmNewPassword,
                    label: 'Повторите пароль',
                    hint: 'Введите пароль ещё раз',
                    icon: Icons.lock_rounded,
                    obscureText: !showPassword,
                    validator: (v) {
                      if (v == null || v.trim() != newPassword.text) return 'Пароли не совпадают';
                      return null;
                    },
                    suffixIcon: IconButton(
                      tooltip: showPassword ? 'Скрыть пароль' : 'Показать пароль',
                      onPressed: () => setState(() => showPassword = !showPassword),
                      icon: Icon(showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    ),
                  ),
                ],
              ] else if (isRegister) ...[
                if (emailCodeSent) ...[
                  _Input(
                    controller: codeController,
                    label: 'Код из письма',
                    hint: '000000',
                    icon: Icons.pin_rounded,
                    keyboardType: TextInputType.number,
                  ),
                ] else ...[
                  _Input(controller: fullName, label: 'Ф.И.О.', hint: 'Иван Петров', icon: Icons.person_rounded, autofillHints: const [AutofillHints.name]),
                  _Input(
                    controller: email,
                    label: 'Email',
                    hint: 'name@email.com',
                    icon: Icons.mail_rounded,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    validator: _emailValidator,
                  ),
                  _Input(
                    controller: password,
                    label: 'Пароль',
                    hint: 'Минимум 8 символов',
                    icon: Icons.lock_rounded,
                    obscureText: !showPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    validator: _passwordValidator,
                    suffixIcon: IconButton(
                      tooltip: showPassword ? 'Скрыть пароль' : 'Показать пароль',
                      onPressed: () => setState(() => showPassword = !showPassword),
                      icon: Icon(showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    ),
                  ),
                  _Input(
                    controller: confirmPassword,
                    label: 'Повторите пароль',
                    hint: 'Введите пароль ещё раз',
                    icon: Icons.lock_rounded,
                    obscureText: !showPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (v) {
                      if (v == null || v.trim() != password.text) return 'Пароли не совпадают';
                      return null;
                    },
                    suffixIcon: IconButton(
                      tooltip: showPassword ? 'Скрыть пароль' : 'Показать пароль',
                      onPressed: () => setState(() => showPassword = !showPassword),
                      icon: Icon(showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    ),
                  ),
                ],
              ] else ...[
                _Input(
                  controller: email,
                  label: 'Email',
                  hint: 'name@email.com',
                  icon: Icons.mail_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: _emailValidator,
                ),
                _Input(
                  controller: password,
                  label: 'Пароль',
                  hint: 'Введите пароль',
                  icon: Icons.lock_rounded,
                  obscureText: !showPassword,
                  autofillHints: const [AutofillHints.password],
                  validator: _passwordValidator,
                  suffixIcon: IconButton(
                    tooltip: showPassword ? 'Скрыть пароль' : 'Показать пароль',
                    onPressed: () => setState(() => showPassword = !showPassword),
                    icon: Icon(showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                  ),
                ),
                const SizedBox(height: 2),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() {
                      isForgotPassword = true;
                      emailCodeSent = false;
                      codeController.clear();
                      newPassword.clear();
                      confirmNewPassword.clear();
                      errorText = null;
                    }),
                    child: Text('Забыли пароль?', style: TextStyle(color: ArikoColors.primaryDark, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              if (errorText != null) ...[
                InlineAlert(text: errorText!, kind: AlertKind.error),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: isSubmitting ? null : _onPrimaryAction,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ArikoColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: isSubmitting
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : Text(_buttonLabel(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: isSubmitting ? null : () => setState(() {
                    if (isForgotPassword) {
                      isForgotPassword = false;
                      emailCodeSent = false;
                      codeController.clear();
                      newPassword.clear();
                      confirmNewPassword.clear();
                    } else {
                      isRegister = !isRegister;
                    }
                    errorText = null;
                  }),
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(color: ArikoColors.muted, fontSize: 14),
                      children: [
                        if (isForgotPassword) ...[
                          const TextSpan(text: 'Вспомнили пароль? '),
                          TextSpan(text: 'Войти', style: TextStyle(color: ArikoColors.primaryDark, fontWeight: FontWeight.w700)),
                        ] else ...[
                          TextSpan(text: isRegister ? 'Уже есть аккаунт? ' : 'Нет аккаунта? '),
                          TextSpan(
                            text: isRegister ? 'Войти' : 'Зарегистрироваться',
                            style: TextStyle(color: ArikoColors.primaryDark, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (!isForgotPassword) ...[
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text('или', style: TextStyle(color: ArikoColors.muted, fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 20),
                _SocialAuthButton(
                  label: 'Войти через Google',
                  icon: Icons.g_mobiledata_rounded,
                  iconColor: const Color(0xFFDB4437),
                  onPressed: isSubmitting ? null : _googleSignIn,
                ),
                const SizedBox(height: 10),
                _SocialAuthButton(
                  label: 'Войти через Apple',
                  icon: Icons.apple_rounded,
                  iconColor: Colors.black,
                  onPressed: isSubmitting ? null : _appleSignIn,
                ),
                const SizedBox(height: 24),
              ],
              Center(
                child: Text(
                  'Заявки и документы доступны только владельцу аккаунта',
                  style: TextStyle(color: ArikoColors.muted, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _buttonLabel() {
    if (isForgotPassword) return emailCodeSent ? 'Сменить пароль' : 'Отправить код';
    if (isRegister) return emailCodeSent ? 'Зарегистрироваться' : 'Создать аккаунт';
    return 'Войти';
  }

  Future<void> _onPrimaryAction() async {
    if (!formKey.currentState!.validate()) return;
    if (isForgotPassword) {
      if (!emailCodeSent) {
        await _sendEmailCode();
      } else {
        await _submitResetPassword();
      }
    } else if (isRegister) {
      if (!emailCodeSent) {
        setState(() { isSubmitting = true; errorText = null; });
        try {
          final api = ref.read(apiProvider);
          final exists = await api.checkEmailExists(email.text.trim().toLowerCase());
          if (exists) {
            setState(() { errorText = 'Этот email уже зарегистрирован. Используйте вход или другой email.'; isSubmitting = false; });
            return;
          }
          final result = await api.sendEmailVerificationCode(email.text.trim().toLowerCase());
          setState(() {
            verificationId = result.id;
            emailCodeSent = true;
            isSubmitting = false;
          });
        } catch (e) {
          setState(() { errorText = 'Не удалось отправить код: $e'; isSubmitting = false; });
        }
      } else {
        await _submitRegisterWithCode();
      }
    } else {
      await _submitLogin();
    }
  }

  Future<void> _submitLogin() async {
    setState(() { isSubmitting = true; errorText = null; });
    try {
      final api = ref.read(apiProvider);
      final session = await api.loginClient(email: email.text.trim().toLowerCase(), password: password.text);
      if (!mounted) return;
      await ref.read(appControllerProvider.notifier).handleAuthenticated(session);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Вход выполнен'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() { errorText = 'Email или пароль не подходят.'; isSubmitting = false; });
    }
  }

  Future<void> _submitRegisterWithCode() async {
    setState(() { isSubmitting = true; errorText = null; });
    try {
      final api = ref.read(apiProvider);
      final session = await api.authEmailCode(
        verificationId: verificationId,
        email: email.text.trim().toLowerCase(),
        code: codeController.text.trim(),
        fullName: fullName.text.trim(),
      );
      if (!mounted) return;
      await ref.read(appControllerProvider.notifier).handleAuthenticated(session);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Аккаунт успешно создан'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() { errorText = 'Неверный код. Попробуйте снова.'; isSubmitting = false; });
    }
  }

  Future<void> _sendEmailCode() async {
    setState(() { isSubmitting = true; errorText = null; });
    try {
      final api = ref.read(apiProvider);
      final result = await api.sendEmailVerificationCode(email.text.trim().toLowerCase());
      setState(() {
        verificationId = result.id;
        emailCodeSent = true;
        isSubmitting = false;
      });
    } catch (e) {
      setState(() { errorText = 'Не удалось отправить код: $e'; isSubmitting = false; });
    }
  }

  Future<void> _submitResetPassword() async {
    setState(() { isSubmitting = true; errorText = null; });
    try {
      final api = ref.read(apiProvider);
      await api.resetPassword(
        verificationId: verificationId,
        email: email.text.trim().toLowerCase(),
        code: codeController.text.trim(),
        newPassword: newPassword.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Пароль изменён. Войдите с новым паролем.'), backgroundColor: Colors.green),
      );
      setState(() {
        isForgotPassword = false;
        emailCodeSent = false;
        codeController.clear();
        newPassword.clear();
        confirmNewPassword.clear();
        password.clear();
      });
    } catch (e) {
      setState(() { errorText = 'Неверный код. Попробуйте снова.'; isSubmitting = false; });
    }
  }

  Future<void> _googleSignIn() async {
    setState(() { isSubmitting = true; errorText = null; });
    try {
      final googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      final account = await googleSignIn.signIn();
      if (account == null) {
        setState(() => isSubmitting = false);
        return;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      final api = ref.read(apiProvider);
      AuthSession session;
      if (idToken != null || accessToken != null) {
        session = await api.googleAuth(idToken: idToken, accessToken: accessToken);
      } else if (account.email.isNotEmpty) {
        session = await api.googleAuth(email: account.email, fullName: account.displayName);
      } else {
        setState(() { isSubmitting = false; errorText = 'Не удалось получить токен Google'; });
        return;
      }
      await ref.read(appControllerProvider.notifier).handleAuthenticated(session);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Вход выполнен через Google'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      setState(() => errorText = 'Ошибка входа через Google: $e');
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  Future<void> _appleSignIn() async {
    setState(() { isSubmitting = true; errorText = null; });
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
      );
      final identityToken = credential.identityToken;
      if (identityToken == null) {
        setState(() { isSubmitting = false; errorText = 'Не удалось получить токен Apple'; });
        return;
      }
      final api = ref.read(apiProvider);
      final session = await api.appleAuth(identityToken);
      await ref.read(appControllerProvider.notifier).handleAuthenticated(session);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Вход выполнен через Apple'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      setState(() => errorText = 'Ошибка входа через Apple: $e');
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  String? _passwordValidator(String? value) {
    final trimmed = value ?? '';
    if (trimmed.isEmpty) return 'Введите пароль';
    if (isRegister && trimmed.length < 8) return 'Минимум 8 символов';
    return null;
  }
}

class _SocialAuthButton extends StatelessWidget {
  const _SocialAuthButton({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: ArikoColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, color: iconColor, size: 28),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}



class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.account,
    required this.warranties,
    required this.isLoading,
    required this.onActivate,
    required this.onRefresh,
    required this.onOpenWarranties,
  });

  final UserAccount account;
  final List<WarrantyItem> warranties;
  final bool isLoading;
  final VoidCallback onActivate;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenWarranties;

  @override
  Widget build(BuildContext context) {
    final active = warranties.where((item) => item.status == WarrantyStatus.approved).length;
    final pending = warranties.where((item) => item.status == WarrantyStatus.submitted || item.status == WarrantyStatus.review).length;
    final rejected = warranties.where((item) => item.status == WarrantyStatus.rejected).length;
    final latest = warranties.isEmpty ? null : warranties.first;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          _TopBar(title: 'Главная', subtitle: account.fullName),
          const SizedBox(height: 16),
          BlueGradientPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ChipPill(label: 'Заявка за 3 шага', selected: false, icon: Icons.verified_rounded),
                const SizedBox(height: 16),
                const Text(
                  'Получите гарантию без лишних звонков',
                  style: TextStyle(color: Colors.white, fontSize: 24, height: 1.12, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  'Укажите категорию, артикул, email и скриншот отзыва. Статус и PDF появятся здесь.',
                  style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ArikoColors.primaryDark),
                  onPressed: onActivate,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Подать заявку'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: MetricTile(label: 'Активные', value: '$active', icon: Icons.verified_rounded, color: ArikoColors.success)),
              const SizedBox(width: 10),
              Expanded(child: MetricTile(label: 'На проверке', value: '$pending', icon: Icons.schedule_rounded, color: ArikoColors.warning)),
              const SizedBox(width: 10),
              Expanded(child: MetricTile(label: 'Отказы', value: '$rejected', icon: Icons.error_outline_rounded, color: ArikoColors.error)),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: 'Последняя заявка', action: 'Все', onAction: onOpenWarranties),
          const SizedBox(height: 10),
          if (isLoading && warranties.isEmpty)
            const PremiumCard(child: Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())))
          else if (latest == null)
            EmptyState(
              icon: Icons.assignment_add,
              title: 'Заявок пока нет',
              text: 'Создайте первую заявку, и мы покажем статус проверки на главной.',
              actionLabel: 'Подать заявку',
              onAction: onActivate,
            )
          else
            WarrantyCard(item: latest, compact: true, onOpenCertificate: (_) async {}),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Что проверяет сервис'),
          const SizedBox(height: 10),
          const PremiumCard(
            child: Column(
              children: [
                _TrustRow(icon: Icons.qr_code_2_rounded, title: 'Артикул', text: 'Проверяем позицию и срок гарантии.'),
                Divider(height: 20),
                _TrustRow(icon: Icons.image_rounded, title: 'Скриншот отзыва', text: 'Файл хранится в защищенной базе.'),
                Divider(height: 20),
                _TrustRow(icon: Icons.picture_as_pdf_rounded, title: 'PDF-талон', text: 'Создается автоматически после одобрения.'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: ArikoColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(text, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class ActivateWarrantyScreen extends StatefulWidget {
  const ActivateWarrantyScreen({super.key, required this.api, required this.account});

  final WarrantyApi api;
  final UserAccount account;

  @override
  State<ActivateWarrantyScreen> createState() => _ActivateWarrantyScreenState();
}

class _ActivateWarrantyScreenState extends State<ActivateWarrantyScreen> {
  final formKey = GlobalKey<FormState>();
  final emailCode = TextEditingController();
  final product = TextEditingController();
  final serial = TextEditingController();
  final picker = ImagePicker();

  int step = 0;
  String marketplace = 'Ozon';

  List<String> wbCategories = [];
  bool isLoadingWbCategories = false;
  bool isSubmitting = false;
  String? errorText;

  bool emailVerified = false;
  bool isSendingEmailCode = false;
  bool isVerifyingEmail = false;
  String? emailVerificationId;
  XFile? reviewImage;
  Uint8List? reviewPreviewBytes;
  bool privacyAccepted = false;
  bool offerAccepted = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    emailCode.dispose();
    product.dispose();
    serial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Новая гарантия')),
      bottomNavigationBar: PrimaryActionBar(
        label: step == 3 ? 'Отправить на проверку' : 'Продолжить',
        secondaryLabel: step == 0 ? null : 'Назад',
        onSecondary: step == 0 ? null : () => setState(() => step -= 1),
        onPressed: _nextOrSubmit,
        isLoading: isSubmitting,
      ),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _ProgressHeader(step: step),
            const SizedBox(height: 16),
            if (errorText != null) ...[
              InlineAlert(text: errorText!, kind: AlertKind.error),
              const SizedBox(height: 12),
            ],
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(key: ValueKey(step), child: _stepContent()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepContent() {
    return switch (step) {
              0 => _FormPanel(
          title: 'Категория и покупка',
          text: 'Укажите площадку, категорию и артикул товара.',
          child: Column(
            children: [
              _MarketplaceDropdown(value: marketplace, onChanged: isSubmitting ? null : (value) {
                setState(() {
                  marketplace = value ?? marketplace;
                  wbCategories = [];
                  product.clear();
                });
                if (marketplace == 'Wildberries') _loadWbCategories();
              }),
              if (marketplace == 'Wildberries') ...[
                if (isLoadingWbCategories)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator())
                else if (wbCategories.isNotEmpty)
                  _WbCategoryDropdown(categories: wbCategories, controller: product)
                else
                  _Input(controller: product, label: 'Категория', hint: 'Введите вручную', icon: Icons.category_rounded),
              ] else
                _Input(controller: product, label: 'Категория', hint: 'Перфораторы', icon: Icons.category_rounded),
              _Input(controller: serial, label: 'Артикул', hint: 'ARIKO-HD-X8', icon: Icons.qr_code_2_rounded),
            ],
          ),
        ),
      1 => _FormPanel(
          title: 'Подтверждение email',
          text: 'Код нужен, чтобы связать заявку с вашим аккаунтом.',
          child: _EmailVerificationPanel(
            email: widget.account.email,
            codeController: emailCode,
            isCodeSent: emailVerificationId != null,
            isVerified: emailVerified,
            isSending: isSendingEmailCode,
            isVerifying: isVerifyingEmail,
            onSend: _sendEmailCode,
            onConfirm: _confirmEmailCode,
          ),
        ),
      2 => _FormPanel(
          title: 'Скриншот отзыва',
          text: 'Прикрепите изображение отзыва. Оно будет сохранено как файл заявки.',
          child: _ReviewImagePicker(
            image: reviewImage,
            previewBytes: reviewPreviewBytes,
            isDisabled: isSubmitting,
            onPick: _pickReviewImage,
            onRemove: () => setState(() {
              reviewImage = null;
              reviewPreviewBytes = null;
            }),
          ),
        ),
      _ => _FormPanel(
          title: 'Проверьте заявку',
          text: 'После отправки администратор проверит данные и примет решение.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReviewLine(label: 'Покупатель', value: widget.account.fullName),
              _ReviewLine(label: 'Email', value: widget.account.email),
              _ReviewLine(label: 'Категория', value: product.text.trim().isEmpty ? 'Не указана' : product.text.trim()),
              _ReviewLine(label: 'Артикул', value: serial.text.trim().isEmpty ? 'Не указан' : serial.text.trim()),
              _ReviewLine(label: 'Marketplace', value: marketplace),
              const SizedBox(height: 12),
              _AgreementTile(
                value: privacyAccepted,
                title: 'Согласен с обработкой данных',
                onChanged: isSubmitting ? null : (value) => setState(() => privacyAccepted = value ?? false),
              ),
              _AgreementTile(
                value: offerAccepted,
                title: 'Согласен с условиями гарантийного сервиса',
                onChanged: isSubmitting ? null : (value) => setState(() => offerAccepted = value ?? false),
              ),
            ],
          ),
        ),
    };
  }

  Future<void> _nextOrSubmit() async {
    setState(() => errorText = null);
    if (step == 0) {
      if (!formKey.currentState!.validate()) return;
      setState(() => step = 1);
      return;
    }
    if (step == 1) {
      if (!emailVerified || emailVerificationId == null) {
        setState(() => errorText = 'Подтвердите email кодом.');
        return;
      }
      setState(() => step = 2);
      return;
    }
    if (step == 2) {
      if (reviewImage == null) {
        setState(() => errorText = 'Прикрепите скриншот отзыва.');
        return;
      }
      setState(() => step = 3);
      return;
    }
    await _submit();
  }

  Future<void> _submit() async {
    if (!privacyAccepted || !offerAccepted) {
      setState(() => errorText = 'Подтвердите согласия перед отправкой.');
      return;
    }
    setState(() {
      isSubmitting = true;
      errorText = null;
    });

    try {
      final upload = await widget.api.uploadImage(
        filename: reviewImage!.name,
        bytes: await reviewImage!.readAsBytes(),
        contentType: reviewImage!.mimeType ?? 'image/jpeg',
      );
      final item = await widget.api.registerWarranty(
        WarrantyDraft(
          emailVerificationId: emailVerificationId!,
          productName: product.text.trim(),
          serialNumber: serial.text.trim(),
          marketplace: marketplace,
          reviewFileId: upload.fileId,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(item);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorText = 'Не удалось отправить заявку. Проверьте сервер и попробуйте снова.';
        isSubmitting = false;
      });
    }
  }

  Future<void> _pickReviewImage() async {
    final picked = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1800, imageQuality: 86);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      reviewImage = picked;
      reviewPreviewBytes = bytes;
      errorText = null;
    });
  }

  Future<void> _sendEmailCode() async {
    setState(() {
      isSendingEmailCode = true;
      emailVerified = false;
      emailVerificationId = null;
      emailCode.clear();
      errorText = null;
    });

    try {
      final result = await widget.api.sendEmailVerificationCode(widget.account.email.trim().toLowerCase());
      if (!mounted) return;
      setState(() {
        emailVerificationId = result.id;
        isSendingEmailCode = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorText = 'Не удалось отправить код.';
        isSendingEmailCode = false;
      });
    }
  }

  Future<void> _confirmEmailCode() async {
    if (emailVerificationId == null) {
      setState(() => errorText = 'Сначала отправьте код.');
      return;
    }
    setState(() {
      isVerifyingEmail = true;
      errorText = null;
    });

    try {
      final verified = await widget.api.confirmEmailVerification(
        id: emailVerificationId!,
        email: widget.account.email.trim().toLowerCase(),
        code: emailCode.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        emailVerified = verified;
        isVerifyingEmail = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorText = 'Код не подошел или устарел.';
        emailVerified = false;
        isVerifyingEmail = false;
      });
    }
  }

  Future<void> _loadWbCategories() async {
    setState(() => isLoadingWbCategories = true);
    try {
      final categories = await widget.api.getWbCategories();
      if (!mounted) return;
      setState(() {
        wbCategories = categories;
        isLoadingWbCategories = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoadingWbCategories = false;
        errorText = 'Ошибка загрузки категорий WB: $e';
      });
    }
  }
}

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('Категория', 'Артикул и покупка'),
      ('Email', 'Подтверждение аккаунта'),
      ('Отзыв', 'Изображение отзыва'),
      ('Итог', 'Проверка и отправка'),
    ];

    return PremiumCard(
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            TimelineStep(
              index: i + 1,
              title: steps[i].$1,
              subtitle: steps[i].$2,
              state: i < step ? StepVisualState.done : i == step ? StepVisualState.active : StepVisualState.idle,
            ),
        ],
      ),
    );
  }
}

class _FormPanel extends StatelessWidget {
  const _FormPanel({required this.title, required this.text, required this.child});

  final String title;
  final String text;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _MarketplaceDropdown extends StatelessWidget {
  const _MarketplaceDropdown({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        borderRadius: BorderRadius.circular(10),
        decoration: const InputDecoration(labelText: 'Где купили', prefixIcon: Icon(Icons.storefront_rounded)),
        items: const ['Ozon', 'Wildberries', 'Kaspi', 'Магазин', 'Другое'].map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
        onChanged: onChanged,
      ),
    );
  }
}

class _WbCategoryDropdown extends StatelessWidget {
  const _WbCategoryDropdown({required this.categories, required this.controller});

  final List<String> categories;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: null,
        borderRadius: BorderRadius.circular(10),
        decoration: const InputDecoration(labelText: 'Категория', prefixIcon: Icon(Icons.category_rounded)),
        items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
        onChanged: (v) {
          if (v != null) controller.text = v;
        },
      ),
    );
  }
}

class _EmailVerificationPanel extends StatelessWidget {
  const _EmailVerificationPanel({
    required this.email,
    required this.codeController,
    required this.isCodeSent,
    required this.isVerified,
    required this.isSending,
    required this.isVerifying,
    required this.onSend,
    required this.onConfirm,
  });

  final String email;
  final TextEditingController codeController;
  final bool isCodeSent;
  final bool isVerified;
  final bool isSending;
  final bool isVerifying;
  final VoidCallback onSend;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final isBusy = isSending || isVerifying;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InlineAlert(text: isVerified ? 'Email подтвержден: $email' : 'Код будет отправлен на $email', kind: isVerified ? AlertKind.success : AlertKind.info),
        const SizedBox(height: 12),
        if (!isVerified) ...[
          OutlinedButton.icon(
            onPressed: isBusy ? null : onSend,
            icon: isSending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded),
            label: Text(isCodeSent ? 'Отправить новый код' : 'Отправить код'),
          ),
          if (isCodeSent) ...[
            const SizedBox(height: 12),
            const InlineAlert(text: 'Код отправлен на ваш email', kind: AlertKind.info),
            const SizedBox(height: 12),
            TextField(
              controller: codeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Код подтверждения', hintText: '000000', prefixIcon: Icon(Icons.lock_rounded)),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: isBusy ? null : onConfirm,
              icon: isVerifying ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.verified_rounded),
              label: const Text('Подтвердить email'),
            ),
          ],
        ],
      ],
    );
  }
}

class _ReviewImagePicker extends StatelessWidget {
  const _ReviewImagePicker({
    required this.image,
    required this.previewBytes,
    required this.isDisabled,
    required this.onPick,
    required this.onRemove,
  });

  final XFile? image;
  final Uint8List? previewBytes;
  final bool isDisabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final hasImage = image != null && previewBytes != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: hasImage ? const Color(0xFFF0FDF4) : ArikoColors.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: hasImage ? ArikoColors.success.withValues(alpha: .30) : ArikoColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(hasImage ? Icons.check_circle_rounded : Icons.image_rounded, color: hasImage ? ArikoColors.success : ArikoColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hasImage ? image!.name : 'PNG, JPG или WebP',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
              if (hasImage) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(aspectRatio: 16 / 9, child: Image.memory(previewBytes!, fit: BoxFit.cover)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isDisabled ? null : onPick,
                icon: Icon(hasImage ? Icons.change_circle_rounded : Icons.upload_file_rounded),
                label: Text(hasImage ? 'Заменить' : 'Выбрать изображение'),
              ),
            ),
            if (hasImage) ...[
              const SizedBox(width: 10),
              IconButton.filledTonal(onPressed: isDisabled ? null : onRemove, icon: const Icon(Icons.delete_outline_rounded)),
            ],
          ],
        ),
      ],
    );
  }
}

class _AgreementTile extends StatelessWidget {
  const _AgreementTile({required this.value, required this.title, required this.onChanged});

  final bool value;
  final String title;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.controller,
    required this.label,
    required this.icon,
    required this.hint,
    this.keyboardType,
    this.autofillHints,
    this.validator,
    this.obscureText = false,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String hint;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        autofillHints: autofillHints,
        validator: validator ?? _requiredValidator,
        decoration: InputDecoration(labelText: label, hintText: hint, prefixIcon: Icon(icon), suffixIcon: suffixIcon),
      ),
    );
  }
}

class WarrantiesTab extends StatelessWidget {
  const WarrantiesTab({
    super.key,
    required this.warranties,
    required this.isLoading,
    required this.errorText,
    required this.onRefresh,
    required this.onOpenCertificate,
    required this.onCreate,
  });

  final List<WarrantyItem> warranties;
  final bool isLoading;
  final String? errorText;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String fileId) onOpenCertificate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          _TopBar(title: 'Мои гарантии', subtitle: '${warranties.length} заявок'),
          const SizedBox(height: 14),
          if (errorText != null) ...[
            InlineAlert(text: errorText!, kind: AlertKind.warning),
            const SizedBox(height: 12),
          ],
          ElevatedButton.icon(onPressed: onCreate, icon: const Icon(Icons.add_rounded), label: const Text('Новая заявка')),
          const SizedBox(height: 16),
          if (isLoading && warranties.isEmpty)
            const PremiumCard(child: Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())))
          else if (warranties.isEmpty)
            EmptyState(icon: Icons.inventory_2_outlined, title: 'Гарантий пока нет', text: 'Подайте первую заявку и отслеживайте проверку здесь.', actionLabel: 'Подать заявку', onAction: onCreate)
          else
            for (final warranty in warranties) ...[
              WarrantyCard(item: warranty, onOpenCertificate: onOpenCertificate),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class WarrantyCard extends StatelessWidget {
  const WarrantyCard({
    super.key,
    required this.item,
    this.onOpenCertificate,
    this.compact = false,
  });

  final WarrantyItem item;
  final Future<void> Function(String fileId)? onOpenCertificate;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final adminText = item.visibleAdminText;
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: ArikoColors.primaryDark, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.construction_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.productName, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 3),
                    Text(item.serialNumber, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              StatusBadge(status: item.status),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChipPill(label: item.marketplace, icon: Icons.storefront_rounded),
              if (item.warrantyNumber != null) ChipPill(label: item.warrantyNumber!, icon: Icons.confirmation_number_rounded),
              if (item.expiresAt != null) ChipPill(label: 'до ${item.expiresAt}', icon: Icons.event_available_rounded),
            ],
          ),
          if (!compact && adminText != null) ...[
            const SizedBox(height: 12),
            InlineAlert(text: adminText, kind: item.status == WarrantyStatus.rejected ? AlertKind.error : AlertKind.info),
          ],
          if (!compact && item.hasCertificate) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onOpenCertificate == null ? null : () => onOpenCertificate!(item.certificateFileId!),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('Открыть PDF-талон'),
            ),
          ],
        ],
      ),
    );
  }
}

class WarrantySuccessScreen extends StatelessWidget {
  const WarrantySuccessScreen({super.key, required this.item});

  final WarrantyItem item;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(52)),
                child: const Icon(Icons.check_rounded, color: ArikoColors.success, size: 58),
              ),
              const SizedBox(height: 24),
              Text('Заявка отправлена', style: Theme.of(context).textTheme.headlineLarge, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              const Text(
                'Статус появится в разделе “Мои гарантии”. После одобрения там будет PDF-талон.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ArikoColors.muted, height: 1.4),
              ),
              const Spacer(),
              ElevatedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Понятно')),
            ],
          ),
        ),
      ),
    );
  }
}

class RewardsTab extends ConsumerStatefulWidget {
  const RewardsTab({super.key, required this.defaultName, required this.defaultEmail});

  final String defaultName;
  final String defaultEmail;

  @override
  ConsumerState<RewardsTab> createState() => _RewardsTabState();
}

class _RewardsTabState extends ConsumerState<RewardsTab> {
  final fullName = TextEditingController();
  String interest = 'Профессиональный инструмент';
  bool isSubmitting = false;
  String? resultText;
  bool isError = false;

  @override
  void initState() {
    super.initState();
    fullName.text = widget.defaultName;
  }

  @override
  void dispose() {
    fullName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        const _TopBar(title: 'Marketplace', subtitle: 'Ранний доступ'),
        const SizedBox(height: 16),
        const PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChipPill(label: 'Скоро', icon: Icons.storefront_rounded),
              SizedBox(height: 12),
              Text('Каталог поставщиков Tommy Ariko', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              SizedBox(height: 8),
              Text('Гарантийный сервис собирает первую аудиторию перед запуском marketplace.', style: TextStyle(color: ArikoColors.muted, height: 1.4)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Записаться в лист ожидания', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextField(controller: fullName, decoration: const InputDecoration(labelText: 'Ф.И.О.', prefixIcon: Icon(Icons.person_rounded))),
              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                initialValue: interest,
                decoration: const InputDecoration(labelText: 'Интерес', prefixIcon: Icon(Icons.category_rounded)),
                items: const ['Профессиональный инструмент', 'Сварочное оборудование', 'Генераторы и компрессоры', 'Стройматериалы', 'B2B поставки'].map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
                onChanged: isSubmitting ? null : (value) => setState(() => interest = value ?? interest),
              ),
              if (resultText != null) ...[
                const SizedBox(height: 12),
                InlineAlert(text: resultText!, kind: isError ? AlertKind.error : AlertKind.success),
              ],
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: isSubmitting ? null : _joinWaitlist,
                icon: isSubmitting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.rocket_launch_rounded),
                label: const Text('Записаться'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _joinWaitlist() async {
    setState(() {
      isSubmitting = true;
      resultText = null;
      isError = false;
    });
    try {
      final api = ref.read(apiProvider);
      await api.createAudienceLead(AudienceLeadDraft(fullName: fullName.text.trim(), email: widget.defaultEmail, interest: interest));
      setState(() {
        resultText = 'Готово. Мы сохранили вашу заявку на ранний доступ.';
        isSubmitting = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Вы записаны в лист ожидания'), backgroundColor: Colors.green),
        );
      }
    } catch (_) {
      setState(() {
        resultText = 'Не удалось отправить заявку. Попробуйте позже.';
        isError = true;
        isSubmitting = false;
      });
    }
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.account, required this.onLogout});

  final UserAccount account;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final initials = account.fullName.trim().isEmpty ? 'TA' : account.fullName.trim().split(RegExp(r'\s+')).take(2).map((part) => part.substring(0, 1).toUpperCase()).join();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        const _TopBar(title: 'Профиль', subtitle: 'Аккаунт и поддержка'),
        const SizedBox(height: 16),
        PremiumCard(
          child: Row(
            children: [
              CircleAvatar(radius: 26, backgroundColor: ArikoColors.primaryDark, child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.fullName, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 3),
                    Text(account.email, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PremiumCard(
          child: Column(
            children: [
              _ProfileRow(
                icon: Icons.headset_mic_outlined,
                label: 'Поддержка',
                onTap: () async {
                  final uri = Uri(scheme: 'mailto', path: 'support@ariko.kz', queryParameters: {'subject': 'Поддержка Tommy Ariko'});
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  } else {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Не удалось открыть почтовый клиент')),
                      );
                    }
                  }
                },
              ),
              const Divider(height: 20),
              _ProfileRow(
                icon: Icons.description_outlined,
                label: 'Документы',
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Документы'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.privacy_tip_outlined),
                            title: const Text('Политика конфиденциальности'),
                            onTap: () {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Документ будет доступен после публикации')),
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.gavel_outlined),
                            title: const Text('Пользовательское соглашение'),
                            onTap: () {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Документ будет доступен после публикации')),
                              );
                            },
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть')),
                      ],
                    ),
                  );
                },
              ),
              const Divider(height: 20),
              _ProfileRow(
                icon: Icons.settings_outlined,
                label: 'Настройки',
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    builder: (ctx) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Настройки', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 20),
                          const ListTile(
                            leading: Icon(Icons.info_outline),
                            title: Text('Версия приложения'),
                            trailing: Text('0.1.0', style: TextStyle(color: Colors.grey)),
                          ),
                          const Divider(),
                          ListTile(
                            leading: const Icon(Icons.delete_outline, color: Colors.red),
                            title: const Text('Очистить кэш', style: TextStyle(color: Colors.red)),
                            onTap: () {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Кэш очищен'), backgroundColor: Colors.green),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: onLogout, icon: const Icon(Icons.logout_rounded), label: const Text('Выйти из аккаунта')),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: ArikoColors.primary),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      trailing: const Icon(Icons.chevron_right_rounded, color: ArikoColors.muted),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: ArikoColors.primaryDark, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewLine extends StatelessWidget {
  const _ReviewLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w900))),
        ],
      ),
    );
  }
}

String? _requiredValidator(String? value) {
  if (value == null || value.trim().isEmpty) return 'Заполните поле';
  return null;
}



String? _emailValidator(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'Заполните email';
  if (!trimmed.contains('@') || !trimmed.contains('.')) return 'Введите корректный email';
  return null;
}
