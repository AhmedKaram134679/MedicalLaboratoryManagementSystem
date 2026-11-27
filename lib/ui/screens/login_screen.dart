import 'package:flutter/material.dart';
import '../../core/localization/app_localizations.dart';
import 'package:lab_managment_system/models/user_model.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../services/user_service.dart';
import '../../utils/clinical_utils.dart';
import '../../services/app_log.dart';
import 'forgot_password_screen.dart';


AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    setState(() => _isLoading = true);

    try {
      final user = await UserService().login(
        _usernameController.text,
        _passwordController.text,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (user != null) {
        if (!mounted) return;
        final isDefaultAdmin = _usernameController.text.trim().toLowerCase() == 'admin' &&
            _passwordController.text == 'admin';

        if (isDefaultAdmin && !user.forcePasswordChange) {
          final shouldChangeNow = await _showDefaultAdminWarningDialog();
          if (!mounted) return;
          if (shouldChangeNow == true) {
            _showForcePasswordChangeDialog(user);
            return;
          }
        }

        if (user.forcePasswordChange) {
          _showForcePasswordChangeDialog(user);
        } else {
          Provider.of<AppProvider>(context, listen: false).login(user);
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_l10n(context).invalidUsernameOrPassword),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } on AccountLockedException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final lockedUsername = _usernameController.text.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Theme.of(context).colorScheme.tertiary,
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'طلب إلغاء القفل',
            textColor: Theme.of(context).colorScheme.onPrimary,
            onPressed: () async {
              if (lockedUsername.isNotEmpty) {
                try {
                  await UserService().createAccountUnlockRequest(lockedUsername);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(_l10n(context).unlockRequestSentSuccess),
                        backgroundColor: Theme.of(context).colorScheme.secondary,
                      ),
                    );
                  }
                } catch (e) {
                  AppLog.warning('Failed to create account unlock request in LoginScreen: $e');
                }
              }
            },
          ),
        ),
      );
    } on AccountSuspendedException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppLog.error('LoginScreen Authentication Exception: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_l10n(context).loginUnavailableError),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // Branding Side
          Expanded(
            child: Container(
              color: Theme.of(context).primaryColor,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.science, size: 100, color: Theme.of(context).colorScheme.onPrimary),
                  const SizedBox(height: 24),
                  Text(
                    _l10n(context).mlmsSystemTitle,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Login Form Side
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(64.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _l10n(context).loginHeader,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 48),
                  TextField(
                    controller: _usernameController,
                    decoration: InputDecoration(
                      labelText: _l10n(context).username,
                      prefixIcon: const Icon(Icons.person_outline),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: _l10n(context).password,
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      ),
                      child: _isLoading
                          ? CircularProgressIndicator(color: Theme.of(context).colorScheme.onPrimary)
                          : Text(_l10n(context).signInAction, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ForgotPasswordScreen(),
                          ),
                        );
                      },
                      child: Text(_l10n(context).forgotPasswordLink),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showDefaultAdminWarningDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.tertiary, size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(_l10n(context).securityWarningDefaultAdmin)),
          ],
        ),
        content: const Text(
          'لقد قمت بتسجيل الدخول باستخدام بيانات المشرف الافتراضية (admin / admin).\n\n'
          'لضمان أمان النظام وحماية بيانات المختبر، يُنصح بشدة بتحديث كلمة المرور أو إنشاء حساب مشرف جديد ببيانات مخصصة.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_l10n(context).continueToLogin),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.tertiary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            ),
            child: Text(_l10n(context).changePasswordNow),
          ),
        ],
      ),
    );
  }

  void _showForcePasswordChangeDialog(UserModel user) {
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isUpdating = false;
    String? errorMessage;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (innerDialogContext, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.security, color: Theme.of(context).colorScheme.tertiary),
              const SizedBox(width: 8),
              Text(_l10n(context).mandatoryPasswordChangeTitle),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _l10n(context).mustChangeDefaultPasswordDesc,
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newPasswordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _l10n(context).newPassword,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _l10n(context).confirmPasswordLabel,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock_outline),
                  ),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMessage!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isUpdating
                  ? null
                  : () {
                      Navigator.pop(dialogContext);
                    },
              child: Text(_l10n(context).cancel),
            ),
            ElevatedButton(
              onPressed: isUpdating
                  ? null
                  : () async {
                      final newPass = newPasswordController.text;
                      final confirmPass = confirmPasswordController.text;

                      final complexityError = ClinicalUtils.validatePasswordComplexity(newPass);
                      if (complexityError != null) {
                        setDialogState(() {
                          errorMessage = complexityError;
                        });
                        return;
                      }

                      if (newPass != confirmPass) {
                        setDialogState(() {
                          errorMessage = 'كلمتا المرور غير متطابقتين';
                        });
                        return;
                      }

                      setDialogState(() {
                        isUpdating = true;
                        errorMessage = null;
                      });

                      try {
                        final updatedUser = UserModel(
                          id: user.id,
                          username: user.username,
                          password: newPass, // will be salted & hashed in updateUser
                          role: user.role,
                          fullName: user.fullName,
                          forcePasswordChange: false,
                        );

                        await UserService().updateUser(
                          updatedUser,
                          currentUserId: user.id,
                          currentUsername: user.username,
                        );
                        if (user.id != null) {
                          await UserService().clearForcePasswordChange(user.id!);
                        }

                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }

                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(_l10n(context).passwordChangedWelcome),
                            backgroundColor: Theme.of(context).colorScheme.secondary,
                          ),
                        );

                        Provider.of<AppProvider>(context, listen: false).login(updatedUser);
                      } catch (e) {
                        setDialogState(() {
                          isUpdating = false;
                          errorMessage = 'حدث خطأ أثناء التحديث: $e';
                        });
                      }
                    },
              child: isUpdating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_l10n(context).saveAndContinueAction),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      newPasswordController.dispose();
      confirmPasswordController.dispose();
    });
  }
}
