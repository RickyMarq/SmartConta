import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../ui/theme.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass  = TextEditingController();
  bool _showPass = false;
  bool _loading  = false;

  final _formKey = GlobalKey<FormState>();

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _pass.text,
      );
    } on FirebaseAuthException catch (e) {
      _showError(_friendly(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      _showError('Informe seu e-mail para enviar o link.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enviamos um link de redefinição para seu e-mail.')),
      );
    } on FirebaseAuthException catch (e) {
      _showError(_friendly(e));
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _friendly(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found': return 'Usuário não encontrado.';
      case 'wrong-password': return 'Senha incorreta.';
      case 'invalid-email':  return 'E-mail inválido.';
      default: return 'Erro ao autenticar: ${e.message ?? e.code}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bool isTablet = width >= 720;
          final bool isDesktop = width >= 1100;
          final double cardWidth =
              (width < 600 ? width * .92 : width * .4).clamp(360.0, 680.0);
          final double horizontalPadding = width < 500 ? 20 : 36;
          final double verticalPadding = width < 500 ? 32 : 56;
          final double cardPadding = isTablet ? 32 : 20;
          final double fieldSpacing = isTablet ? 18 : 12;
          final double logoSize = isDesktop ? 88 : (isTablet ? 72 : 60);
          final double titleSize = isDesktop ? 32 : (isTablet ? 26 : 22);
          final double buttonHeight = isTablet ? 56 : 48;

          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: cardWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ===== Logo + título =====
                    Container(
                      width: logoSize,
                      height: logoSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.brand,
                        border:
                            Border.all(color: Colors.black.withOpacity(.25), width: 0.5),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.image_not_supported, color: Colors.white),
                        ),
                      ),
                    ),
                    SizedBox(height: isTablet ? 18 : 12),
                    Text(
                      'SmartConta',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: isTablet ? 34 : 24),

                    // ===== Card do formulário =====
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: cardPadding,
                        vertical: cardPadding + 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(isTablet ? 22 : 18),
                        border: Border.all(color: AppTheme.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(.25),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          )
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            // E-mail
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              cursorColor: AppTheme.brand,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                labelText: 'E-mail',
                                labelStyle: TextStyle(color: Colors.white),
                                floatingLabelStyle: TextStyle(color: Colors.white),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Informe o e-mail' : null,
                            ),
                            SizedBox(height: fieldSpacing),

                            // Senha
                            TextFormField(
                              controller: _pass,
                              obscureText: !_showPass,
                              cursorColor: AppTheme.brand,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Senha',
                                labelStyle: const TextStyle(color: Colors.white),
                                floatingLabelStyle: const TextStyle(color: Colors.white),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(() => _showPass = !_showPass),
                                  icon: Icon(
                                      _showPass ? Icons.visibility_off : Icons.visibility),
                                ),
                              ),
                              validator: (v) =>
                                  (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
                            ),
                            SizedBox(height: fieldSpacing - 4),

                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _loading ? null : _resetPassword,
                                child: const Text('Esqueci a senha'),
                              ),
                            ),
                            SizedBox(height: fieldSpacing),

                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _loading ? null : _signIn,
                                icon: _loading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.login),
                                label: const Text('Entrar'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: cs.primary,
                                  foregroundColor: Colors.white,
                                  minimumSize: Size(double.infinity, buttonHeight),
                                  textStyle: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: isTablet ? 16 : 15,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(height: isTablet ? 22 : 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Não tem conta?',
                          style: TextStyle(color: Colors.white),
                        ),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => const SignupScreen()),
                                  );
                                },
                          child: const Text('Criar conta'),
                        )
                      ],
                    )
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
