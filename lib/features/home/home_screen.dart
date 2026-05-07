import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    _HomeTab(),
    _RidesTab(),
    _ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: _LuxuryBottomNav(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ONGLET ACCUEIL
// ─────────────────────────────────────────────
class _HomeTab extends StatelessWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user?.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final userData = snapshot.data?.data() as Map<String, dynamic>?;
        final name = userData?['name'] ?? user?.displayName ?? 'Client';
        final tier = userData?['membershipTier'] ?? 'standard';
        final firstName = name.split(' ').first;

        return SafeArea(
          child: CustomScrollView(
            slivers: [
              // AppBar custom
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(),
                            style: const TextStyle(
                                color: Color(0xFF6B6660), fontSize: 12,
                                letterSpacing: 1),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            firstName,
                            style: const TextStyle(
                                color: Color(0xFFF5F0E8), fontSize: 24,
                                fontWeight: FontWeight.w300, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          // Badge membership
                          _MembershipBadge(tier: tier),
                          const SizedBox(width: 12),
                          // Avatar
                          GestureDetector(
                            onTap: () {},
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: const Color(0xFFC9A84C), width: 0.5),
                                color: const Color(0xFF1A1A1A),
                              ),
                              child: user?.photoURL != null
                                  ? ClipOval(
                                child: Image.network(user!.photoURL!,
                                    fit: BoxFit.cover),
                              )
                                  : Center(
                                child: Text(
                                  firstName.isNotEmpty
                                      ? firstName[0].toUpperCase()
                                      : 'U',
                                  style: const TextStyle(
                                      color: Color(0xFFC9A84C),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Hero Booking Card
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _BookingHeroCard(),
                ),
              ),

              // Titre catégories
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Row(
                    children: [
                      Text(
                        'NOS SERVICES',
                        style: TextStyle(
                            color: Color(0xFF6B6660), fontSize: 10,
                            fontWeight: FontWeight.w600, letterSpacing: 3),
                      ),
                    ],
                  ),
                ),
              ),

              // Catégories services (VIP Taxi et VIP Location) - SANS PRIX
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ServiceCard(
                          name: 'VIP TAXI',
                          description: 'Transport luxueux avec chauffeur',
                          icon: Icons.directions_car_outlined,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _ServiceCard(
                          name: 'VIP LOCATION',
                          description: 'Location de véhicules de prestige',
                          icon: Icons.diamond_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Trajets récents
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 28, 24, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TRAJETS RÉCENTS',
                        style: TextStyle(
                            color: Color(0xFF6B6660), fontSize: 10,
                            fontWeight: FontWeight.w600, letterSpacing: 3),
                      ),
                      Text(
                        'Voir tout',
                        style: TextStyle(color: Color(0xFFC9A84C), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),

              // Liste trajets
              _RecentRidesSliver(),

              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        );
      },
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'BONJOUR';
    if (h < 18) return 'BON APRÈS-MIDI';
    return 'BONSOIR';
  }
}

// ─────────────────────────────────────────────
// CARTE SERVICE (VIP TAXI / VIP LOCATION) - SANS PRIX
// ─────────────────────────────────────────────
class _ServiceCard extends StatelessWidget {
  final String name;
  final String description;
  final IconData icon;

  const _ServiceCard({
    required this.name,
    required this.description,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (name == 'VIP TAXI') {
          context.go('/booking');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Service $name bientôt disponible'),
              backgroundColor: const Color(0xFFC9A84C),
            ),
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E1600), Color(0xFF141414)],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFC9A84C).withOpacity(0.3),
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon,
                color: const Color(0xFFC9A84C),
                size: 28),
            const SizedBox(height: 12),
            Text(
              name,
              style: const TextStyle(
                color: Color(0xFFF5F0E8),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(
                  color: Color(0xFF6B6660), fontSize: 11, height: 1.3),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// CARTE HERO RÉSERVATION
// ─────────────────────────────────────────────
class _BookingHeroCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E1600), Color(0xFF141414)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: const Color(0xFFC9A84C).withOpacity(0.2), width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RÉSERVER UN VIP TAXI',
            style: TextStyle(
              color: Color(0xFFC9A84C),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 16),

          // Champ destination
          GestureDetector(
            onTap: () => context.go('/booking'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0A0A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: const Color(0xFF2A2A2A), width: 0.5),
              ),
              child: const Row(
                children: [
                  Icon(Icons.search_rounded,
                      color: Color(0xFF4A4540), size: 18),
                  SizedBox(width: 12),
                  Text(
                    'Votre destination...',
                    style: TextStyle(
                        color: Color(0xFF4A4540),
                        fontSize: 14,
                        fontWeight: FontWeight.w300),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Bouton réserver
          GestureDetector(
            onTap: () => context.go('/booking'),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFC9A84C),
                    Color(0xFFE8C97A),
                    Color(0xFFC9A84C)
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.directions_car_outlined,
                      color: Color(0xFF0A0A0A), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'RÉSERVER MAINTENANT',
                    style: TextStyle(
                      color: Color(0xFF0A0A0A),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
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
}

// ─────────────────────────────────────────────
// TRAJETS RÉCENTS (Firebase)
// ─────────────────────────────────────────────
class _RecentRidesSliver extends StatelessWidget {
  final user = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('rides')
            .where('clientId', isEqualTo: user?.uid)
            .orderBy('createdAt', descending: true)
            .limit(5)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: _EmptyRidesWidget(),
            );
          }

          return ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, i) {
              final ride = snapshot.data!.docs[i].data()
              as Map<String, dynamic>;
              return _RideCard(ride: ride);
            },
          );
        },
      ),
    );
  }
}

class _RideCard extends StatelessWidget {
  final Map<String, dynamic> ride;
  const _RideCard({required this.ride});

  @override
  Widget build(BuildContext context) {
    final status = ride['status'] ?? 'completed';
    final pickup = ride['pickupAddress'] ?? 'Départ';
    final dropoff = ride['dropoffAddress'] ?? 'Arrivée';
    final price = ride['finalPrice'] ?? ride['estimatedPrice'] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF141414),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2A2A2A), width: 0.5),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1E1E1E),
              border: Border.all(
                  color: const Color(0xFFC9A84C).withOpacity(0.3), width: 0.5),
            ),
            child: const Icon(Icons.directions_car_outlined,
                color: Color(0xFFC9A84C), size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dropoff,
                  style: const TextStyle(
                      color: Color(0xFFF5F0E8),
                      fontSize: 13,
                      fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  'De: $pickup',
                  style: const TextStyle(
                      color: Color(0xFF6B6660), fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${price.toString()} FCFA',
                style: const TextStyle(
                    color: Color(0xFFC9A84C),
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              _StatusBadge(status: status),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status) {
      case 'completed':
        color = const Color(0xFF2ECC71); label = 'VIP'; break;
      case 'pending':
        color = const Color(0xFFF39C12); label = 'En attente'; break;
      case 'cancelled':
        color = const Color(0xFFE74C3C); label = 'Annulé'; break;
      default:
        color = const Color(0xFF6B6660); label = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3), width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _EmptyRidesWidget extends StatelessWidget {
  const _EmptyRidesWidget();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: const Color(0xFF141414),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2A2A2A), width: 0.5),
      ),
      child: const Column(
        children: [
          Icon(Icons.route_outlined, color: Color(0xFF3A3A3A), size: 40),
          SizedBox(height: 12),
          Text(
            'Aucun trajet VIP pour le moment',
            style: TextStyle(color: Color(0xFF6B6660), fontSize: 13),
          ),
          SizedBox(height: 4),
          Text(
            'Réservez votre premier VIP Taxi',
            style: TextStyle(color: Color(0xFF3A3A3A), fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ONGLET TRAJETS
// ─────────────────────────────────────────────
class _RidesTab extends StatelessWidget {
  const _RidesTab();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MES TRAJETS VIP',
                    style: TextStyle(
                        color: Color(0xFFC9A84C), fontSize: 10,
                        fontWeight: FontWeight.w600, letterSpacing: 3)),
                SizedBox(height: 8),
                Text('Historique',
                    style: TextStyle(
                        color: Color(0xFFF5F0E8), fontSize: 28,
                        fontWeight: FontWeight.w300)),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('rides')
                  .where('clientId', isEqualTo: user?.uid)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text('Aucun trajet VIP',
                        style: TextStyle(color: Color(0xFF6B6660))),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, i) {
                    final ride = snapshot.data!.docs[i].data()
                    as Map<String, dynamic>;
                    return _RideCard(ride: ride);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ONGLET PROFIL
// ─────────────────────────────────────────────
class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return SafeArea(
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user?.uid)
            .snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() as Map<String, dynamic>?;
          final name = data?['name'] ?? user?.displayName ?? 'Client';
          final email = data?['email'] ?? user?.email ?? '';
          final tier = data?['membershipTier'] ?? 'standard';
          final totalRides = data?['totalRides'] ?? 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 24),

                // Avatar grand format
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFFC9A84C), width: 1),
                        color: const Color(0xFF1A1A1A),
                      ),
                      child: Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'U',
                          style: const TextStyle(
                              color: Color(0xFFC9A84C),
                              fontSize: 32,
                              fontWeight: FontWeight.w300),
                        ),
                      ),
                    ),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFC9A84C),
                      ),
                      child: const Icon(Icons.edit_outlined,
                          color: Color(0xFF0A0A0A), size: 14),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Text(name,
                    style: const TextStyle(
                        color: Color(0xFFF5F0E8),
                        fontSize: 22,
                        fontWeight: FontWeight.w300)),
                const SizedBox(height: 4),
                Text(email,
                    style: const TextStyle(
                        color: Color(0xFF6B6660), fontSize: 13)),
                const SizedBox(height: 8),
                _MembershipBadge(tier: tier),

                const SizedBox(height: 28),

                // Stats
                Row(
                  children: [
                    Expanded(
                        child: _StatCard(
                            value: totalRides.toString(), label: 'Trajets VIP')),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: _StatCard(value: '5.0 ⭐', label: 'Note VIP')),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _StatCard(
                            value: tier == 'platinum'
                                ? 'Platinum'
                                : tier == 'gold'
                                ? 'Gold'
                                : 'Standard',
                            label: 'Statut')),
                  ],
                ),

                const SizedBox(height: 28),

                // Paramètres
                _ProfileMenuItem(
                    icon: Icons.person_outline,
                    label: 'Informations personnelles',
                    onTap: () {}),
                _ProfileMenuItem(
                    icon: Icons.credit_card_outlined,
                    label: 'Moyens de paiement',
                    onTap: () {}),
                _ProfileMenuItem(
                    icon: Icons.location_on_outlined,
                    label: 'Adresses sauvegardées',
                    onTap: () {}),
                _ProfileMenuItem(
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    onTap: () {}),
                _ProfileMenuItem(
                    icon: Icons.security_outlined,
                    label: 'Sécurité & confidentialité',
                    onTap: () {}),
                _ProfileMenuItem(
                    icon: Icons.help_outline,
                    label: 'Aide & support',
                    onTap: () {}),

                const SizedBox(height: 8),
                const Divider(color: Color(0xFF2A2A2A)),
                const SizedBox(height: 8),

                // Déconnexion
                _ProfileMenuItem(
                  icon: Icons.logout_outlined,
                  label: 'Se déconnecter',
                  isDestructive: true,
                  onTap: () async {
                    await FirebaseAuth.instance.signOut();
                    if (context.mounted) context.go('/login');
                  },
                ),

                const SizedBox(height: 100),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  const _StatCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF141414),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2A2A2A), width: 0.5),
      ),
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Color(0xFFC9A84C),
                  fontSize: 18,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  color: Color(0xFF6B6660), fontSize: 11)),
        ],
      ),
    );
  }
}

class _ProfileMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _ProfileMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive
        ? const Color(0xFFE74C3C)
        : const Color(0xFFADA89D);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(
          border: Border(
              bottom: BorderSide(color: Color(0xFF1A1A1A), width: 0.5)),
        ),
        child: Row(
          children: [
            Icon(icon, color: isDestructive ? color : const Color(0xFF4A4540),
                size: 20),
            const SizedBox(width: 16),
            Expanded(
              child: Text(label, style: TextStyle(color: color, fontSize: 14)),
            ),
            if (!isDestructive)
              const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFF3A3A3A), size: 18),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// BOTTOM NAV LUXE
// ─────────────────────────────────────────────
class _LuxuryBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _LuxuryBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF111111),
        border: Border(top: BorderSide(color: Color(0xFF1E1E1E), width: 0.5)),
      ),
      child: SafeArea(
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _NavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Accueil',
                  isActive: currentIndex == 0,
                  onTap: () => onTap(0)),
              _NavItem(
                  icon: Icons.route_outlined,
                  activeIcon: Icons.route_rounded,
                  label: 'Trajets',
                  isActive: currentIndex == 1,
                  onTap: () => onTap(1)),
              _NavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Profil',
                  isActive: currentIndex == 2,
                  onTap: () => onTap(2)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              color: isActive
                  ? const Color(0xFFC9A84C)
                  : const Color(0xFF4A4540),
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive
                    ? const Color(0xFFC9A84C)
                    : const Color(0xFF4A4540),
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// BADGE MEMBERSHIP
// ─────────────────────────────────────────────
class _MembershipBadge extends StatelessWidget {
  final String tier;
  const _MembershipBadge({required this.tier});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (tier) {
      case 'platinum':
        color = const Color(0xFF88C9E0); label = '◆ PLATINUM VIP'; break;
      case 'gold':
        color = const Color(0xFFC9A84C); label = '◆ GOLD VIP'; break;
      default:
        color = const Color(0xFF6B6660); label = '◆ STANDARD';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3), width: 0.5),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 9, fontWeight: FontWeight.w700,
              letterSpacing: 2)),
    );
  }
}