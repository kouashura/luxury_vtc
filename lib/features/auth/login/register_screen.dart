import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _acceptTerms = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptTerms) {
      setState(() => _errorMessage = 'Veuillez accepter les conditions.');
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      await cred.user?.updateDisplayName(_nameController.text.trim());

      await FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .set({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'photoUrl': '',
        'membershipTier': 'standard',
        'savedAddresses': [],
        'totalRides': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) context.go('/home');
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = _mapError(e.code));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _mapError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Cet email est déjà utilisé.';
      case 'weak-password':
        return 'Mot de passe trop faible (min 6 caractères).';
      case 'invalid-email':
        return 'Adresse email invalide.';
      default:
        return 'Erreur lors de l\'inscription. Réessayez.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () => context.go('/login'),
                  child: const Icon(Icons.arrow_back_ios_rounded,
                      color: Color(0xFFC9A84C), size: 20),
                ),
                const SizedBox(height: 40),
                const Text('◆',
                    style: TextStyle(color: Color(0xFFC9A84C), fontSize: 20)),
                const SizedBox(height: 20),
                const Text(
                  'Créer votre\ncompte privé',
                  style: TextStyle(
                    color: Color(0xFFF5F0E8),
                    fontSize: 34,
                    fontWeight: FontWeight.w300,
                    height: 1.2,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Accédez à une expérience de transport unique',
                  style: TextStyle(color: Color(0xFF6B6660), fontSize: 13),
                ),
                const SizedBox(height: 40),
                _buildField(
                  controller: _nameController,
                  label: 'NOM COMPLET',
                  hint: 'Jean Dupont',
                  icon: Icons.person_outline,
                  validator: (v) => v == null || v.isEmpty ? 'Nom requis' : null,
                ),
                const SizedBox(height: 16),
                _buildField(
                  controller: _emailController,
                  label: 'ADRESSE EMAIL',
                  hint: 'votre@email.com',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Email requis';
                    if (!v.contains('@')) return 'Email invalide';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _buildField(
                  controller: _phoneController,
                  label: 'TÉLÉPHONE',
                  hint: '+225 07 00 00 00 00',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (v) => v == null || v.isEmpty ? 'Téléphone requis' : null,
                ),
                const SizedBox(height: 16),
                _buildField(
                  controller: _passwordController,
                  label: 'MOT DE PASSE',
                  hint: '••••••••',
                  icon: Icons.lock_outline,
                  obscureText: _obscurePassword,
                  suffixIcon: GestureDetector(
                    onTap: () => setState(() => _obscurePassword = !_obscurePassword),
                    child: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: const Color(0xFF6B6660),
                      size: 18,
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Mot de passe requis';
                    if (v.length < 6) return 'Minimum 6 caractères';
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () => setState(() => _acceptTerms = !_acceptTerms),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: _acceptTerms
                                ? const Color(0xFFC9A84C)
                                : const Color(0xFF3A3A3A),
                            width: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(2),
                          color: _acceptTerms
                              ? const Color(0xFFC9A84C).withOpacity(0.1)
                              : Colors.transparent,
                        ),
                        child: _acceptTerms
                            ? const Icon(Icons.check,
                            color: Color(0xFFC9A84C), size: 14)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          "J'accepte les conditions d'utilisation et la politique de confidentialité",
                          style: TextStyle(color: Color(0xFF6B6660), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE74C3C).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: const Color(0xFFE74C3C).withOpacity(0.3),
                          width: 0.5),
                    ),
                    child: Text(_errorMessage!,
                        style: const TextStyle(color: Color(0xFFE74C3C), fontSize: 13)),
                  ),
                ],
                const SizedBox(height: 32),
                GestureDetector(
                  onTap: _isLoading ? null : _register,
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: _isLoading
                          ? null
                          : const LinearGradient(
                        colors: [
                          Color(0xFFC9A84C),
                          Color(0xFFE8C97A),
                          Color(0xFFC9A84C)
                        ],
                        stops: [0.0, 0.5, 1.0],
                      ),
                      color: _isLoading ? const Color(0xFF2A2A2A) : null,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Center(
                      child: _isLoading
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                              Color(0xFFC9A84C)),
                        ),
                      )
                          : const Text(
                        "CRÉER MON COMPTE",
                        style: TextStyle(
                          color: Color(0xFF0A0A0A),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Déjà membre ? ',
                          style: TextStyle(color: Color(0xFF6B6660), fontSize: 13)),
                      GestureDetector(
                        onTap: () => context.go('/login'),
                        child: const Text('Se connecter',
                            style: TextStyle(
                                color: Color(0xFFC9A84C),
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6B6660),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 2.5,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          validator: validator,
          style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF3A3A3A), fontSize: 14),
            prefixIcon: Icon(icon, color: const Color(0xFF4A4540), size: 18),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: const Color(0xFF141414),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: Color(0xFF2A2A2A), width: 0.5),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: Color(0xFF2A2A2A), width: 0.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: Color(0xFFC9A84C), width: 1),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: Color(0xFFE74C3C), width: 0.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: Color(0xFFE74C3C), width: 1),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            errorStyle: const TextStyle(color: Color(0xFFE74C3C), fontSize: 11),
          ),
        ),
      ],
    );
  }
}