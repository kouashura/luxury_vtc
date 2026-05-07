import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingData> _pages = const [
    _OnboardingData(
      icon: Icons.diamond_outlined,
      tag: 'EXCELLENCE',
      title: 'Voyagez\nen première classe',
      subtitle: 'Une flotte de véhicules d\'exception pour chaque déplacement. Mercedes, BMW, Audi — le luxe à votre service.',
    ),
    _OnboardingData(
      icon: Icons.schedule_rounded,
      tag: 'PONCTUALITÉ',
      title: 'À l\'heure,\ntout le temps',
      subtitle: 'Votre chauffeur privé vous attend. Suivi en temps réel, notifications instantanées. Zéro attente.',
    ),
    _OnboardingData(
      icon: Icons.security_rounded,
      tag: 'SÉCURITÉ',
      title: 'Discrétion &\ntranquillité',
      subtitle: 'Chauffeurs certifiés, trajets assurés, paiement sécurisé. Votre confidentialité est sacrée.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          // Background gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF140F00), Color(0xFF0A0A0A), Color(0xFF050505)],
                stops: [0.0, 0.5, 1.0],
              ),
            ),
          ),

          Column(
            children: [
              // Skip button
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 24, top: 8),
                    child: _currentPage < 2
                        ? TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text(
                        'Passer',
                        style: TextStyle(
                          color: Color(0xFF6B6660),
                          fontSize: 13,
                          letterSpacing: 1,
                        ),
                      ),
                    )
                        : const SizedBox(height: 48),
                  ),
                ),
              ),

              // Pages
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemCount: _pages.length,
                  itemBuilder: (context, i) => _OnboardingPage(data: _pages[i]),
                ),
              ),

              // Bottom section
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 48),
                child: Column(
                  children: [
                    // Dots
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _pages.length,
                            (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _currentPage == i ? 24 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: _currentPage == i
                                ? const Color(0xFFC9A84C)
                                : const Color(0xFF333333),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 36),

                    // Bouton principal
                    GestureDetector(
                      onTap: () {
                        if (_currentPage < _pages.length - 1) {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeInOut,
                          );
                        } else {
                          context.go('/login');
                        }
                      },
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFC9A84C), Color(0xFFE8C97A), Color(0xFFC9A84C)],
                            stops: [0.0, 0.5, 1.0],
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Center(
                          child: Text(
                            _currentPage < _pages.length - 1
                                ? 'CONTINUER'
                                : 'COMMENCER',
                            style: const TextStyle(
                              color: Color(0xFF0A0A0A),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Lien connexion
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Déjà membre ? ',
                          style: TextStyle(color: Color(0xFF6B6660), fontSize: 13),
                        ),
                        GestureDetector(
                          onTap: () => context.go('/login'),
                          child: const Text(
                            'Se connecter',
                            style: TextStyle(
                              color: Color(0xFFC9A84C),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  final _OnboardingData data;
  const _OnboardingPage({required this.data});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icône dans un cercle doré
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFC9A84C).withOpacity(0.3),
                width: 1,
              ),
              color: const Color(0xFF1A1A1A),
            ),
            child: Icon(data.icon, color: const Color(0xFFC9A84C), size: 32),
          ),

          const SizedBox(height: 32),

          // Tag
          Text(
            data.tag,
            style: const TextStyle(
              color: Color(0xFFC9A84C),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 4,
            ),
          ),

          const SizedBox(height: 16),

          // Titre
          Text(
            data.title,
            style: const TextStyle(
              color: Color(0xFFF5F0E8),
              fontSize: 36,
              fontWeight: FontWeight.w300,
              height: 1.2,
              letterSpacing: 0.5,
            ),
          ),

          const SizedBox(height: 24),

          // Ligne décorative
          Container(
            width: 40,
            height: 1,
            color: const Color(0xFFC9A84C).withOpacity(0.5),
          ),

          const SizedBox(height: 20),

          // Sous-titre
          Text(
            data.subtitle,
            style: const TextStyle(
              color: Color(0xFFADA89D),
              fontSize: 15,
              height: 1.7,
              fontWeight: FontWeight.w300,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingData {
  final IconData icon;
  final String tag;
  final String title;
  final String subtitle;
  const _OnboardingData({
    required this.icon,
    required this.tag,
    required this.title,
    required this.subtitle,
  });
}