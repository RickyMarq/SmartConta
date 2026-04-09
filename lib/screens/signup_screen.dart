import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/chat_firestore_service.dart';
import '../ui/theme.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _email = TextEditingController();
  final _pass  = TextEditingController();
  final _pass2 = TextEditingController();
  bool _showPass = false;
  bool _loading  = false;
  final _formKey = GlobalKey<FormState>();

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _email.text.trim(),
        password: _pass.text,
      );
      await ChatFirestoreService.createUserProfile(cred.user!);
      if (mounted) Navigator.of(context).pop(); 
    } on FirebaseAuthException catch (e) {
      _showError(_friendly(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _friendly(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use': return 'Este e-mail já está em uso.';
      case 'invalid-email':        return 'E-mail inválido.';
      case 'weak-password':        return 'Senha fraca (mín. 6 caracteres).';
      default: return 'Erro ao criar conta: ${e.message ?? e.code}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Criar conta')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bool isTablet = width >= 720;
          final double cardWidth =
              (width < 600 ? width * .92 : width * .4).clamp(340.0, 640.0);
          final double horizontalPadding = width < 500 ? 20 : 48;
          final double verticalPadding = width < 500 ? 24 : 48;
          final double cardPadding = isTablet ? 32 : 20;
          final double fieldSpacing = isTablet ? 18 : 12;
          final double buttonHeight = isTablet ? 56 : 48;

          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: cardWidth),
                child: Container(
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
                      mainAxisSize: MainAxisSize.min,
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
                            labelText: 'Senha (mín. 6)',
                            labelStyle: const TextStyle(color: Colors.white),
                            floatingLabelStyle: const TextStyle(color: Colors.white),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _showPass = !_showPass),
                              icon:
                                  Icon(_showPass ? Icons.visibility_off : Icons.visibility),
                            ),
                          ),
                          validator: (v) =>
                              (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
                        ),
                        SizedBox(height: fieldSpacing),

                        // Confirmar senha
                        TextFormField(
                          controller: _pass2,
                          obscureText: !_showPass,
                          cursorColor: AppTheme.brand,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(
                            labelText: 'Confirmar senha',
                            labelStyle: TextStyle(color: Colors.white),
                            floatingLabelStyle: TextStyle(color: Colors.white),
                          ),
                          validator: (v) =>
                              (v != _pass.text) ? 'As senhas não coincidem' : null,
                        ),

                        SizedBox(height: fieldSpacing + 4),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _loading ? null : _signUp,
                            icon: _loading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.person_add_alt_1),
                            label: const Text('Criar conta'),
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
              ),
            ),
          );
        },
      ),
    );
  }
}
