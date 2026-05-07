import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

class TrackingScreen extends StatelessWidget {
  final String rideId;
  const TrackingScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('rides')
          .doc(rideId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            backgroundColor: Color(0xFF0A0A0A),
            body: Center(
              child: CircularProgressIndicator(
                valueColor:
                AlwaysStoppedAnimation<Color>(Color(0xFFC9A84C)),
              ),
            ),
          );
        }

        final ride = snapshot.data!.data() as Map<String, dynamic>?;
        if (ride == null) {
          return Scaffold(
            backgroundColor: const Color(0xFF0A0A0A),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Trajet introuvable',
                      style: TextStyle(color: Color(0xFF6B6660))),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('Retour',
                        style: TextStyle(color: Color(0xFFC9A84C))),
                  ),
                ],
              ),
            ),
          );
        }

        final status = ride['status'] ?? 'pending';
        final pickup = ride['pickupAddress'] ?? '';
        final dropoff = ride['dropoffAddress'] ?? '';
        final price = ride['estimatedPrice'] ?? 0;
        final vehicleClass = ride['vehicleClass'] ?? 'executive';

        return Scaffold(
          backgroundColor: const Color(0xFF0A0A0A),
          body: SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => context.go('/home'),
                        child: const Icon(Icons.arrow_back_ios_rounded,
                            color: Color(0xFFC9A84C), size: 20),
                      ),
                      const SizedBox(width: 16),
                      const Text(
                        'SUIVI DU TRAJET',
                        style: TextStyle(
                            color: Color(0xFFC9A84C), fontSize: 11,
                            fontWeight: FontWeight.w600, letterSpacing: 3),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Status banner
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _StatusBanner(status: status),
                ),

                const SizedBox(height: 24),

                // Carte simulée (placeholder pour Google Maps)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF141414),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: const Color(0xFF2A2A2A), width: 0.5),
                      ),
                      child: Stack(
                        children: [
                          // Fond grille simulant une carte
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: CustomPaint(
                              painter: _MapGridPainter(),
                              child: Container(),
                            ),
                          ),

                          // Marqueurs
                          const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.location_on_rounded,
                                    color: Color(0xFFC9A84C), size: 48),
                                SizedBox(height: 8),
                                Text(
                                  'Carte Google Maps',
                                  style: TextStyle(
                                      color: Color(0xFF4A4540), fontSize: 13),
                                ),
                                Text(
                                  'Configurez votre clé API Google Maps\npour activer le suivi en temps réel',
                                  style: TextStyle(
                                      color: Color(0xFF3A3A3A),
                                      fontSize: 11,
                                      height: 1.5),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),

                          // Indicateur de chauffeur en route (si accepté)
                          if (status == 'accepted' || status == 'enroute')
                            Positioned(
                              bottom: 16,
                              right: 16,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A1A1A),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: const Color(0xFF2A2A2A),
                                      width: 0.5),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.navigation_rounded,
                                        color: Color(0xFFC9A84C), size: 16),
                                    SizedBox(width: 6),
                                    Text('8 min',
                                        style: TextStyle(
                                            color: Color(0xFFF5F0E8),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Panel infos trajet
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141414),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: const Color(0xFF2A2A2A), width: 0.5),
                  ),
                  child: Column(
                    children: [
                      // Itinéraire
                      _RoutePoint(
                          icon: Icons.radio_button_checked_rounded,
                          color: const Color(0xFFC9A84C),
                          label: 'Départ',
                          address: pickup),
                      Container(
                        margin: const EdgeInsets.only(left: 7),
                        width: 1,
                        height: 20,
                        color: const Color(0xFF2A2A2A),
                      ),
                      _RoutePoint(
                          icon: Icons.location_on_rounded,
                          color: const Color(0xFFE74C3C),
                          label: 'Destination',
                          address: dropoff),

                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFF2A2A2A), height: 1),
                      const SizedBox(height: 16),

                      // Détails
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _DetailItem(
                            label: 'CLASSE',
                            value: vehicleClass.toUpperCase(),
                          ),
                          _DetailItem(
                            label: 'ESTIMATION',
                            value:
                            '${price.toInt()} FCFA',
                          ),
                          _DetailItem(
                            label: 'DURÉE',
                            value: '~15 min',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Bouton annuler si en attente
                if (status == 'pending') ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: GestureDetector(
                      onTap: () async {
                        await FirebaseFirestore.instance
                            .collection('rides')
                            .doc(rideId)
                            .update({'status': 'cancelled'});
                        if (context.mounted) context.go('/home');
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: const Color(0xFFE74C3C).withOpacity(0.3),
                              width: 0.5),
                        ),
                        child: const Center(
                          child: Text(
                            'ANNULER LA COURSE',
                            style: TextStyle(
                                color: Color(0xFFE74C3C),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String status;
  const _StatusBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    String message;
    String sub;
    Color color;
    IconData icon;

    switch (status) {
      case 'pending':
        message = 'Recherche d\'un chauffeur';
        sub = 'Nous trouvons le meilleur chauffeur disponible...';
        color = const Color(0xFFF39C12);
        icon = Icons.search_rounded;
        break;
      case 'accepted':
        message = 'Chauffeur assigné';
        sub = 'Votre chauffeur est en route vers vous';
        color = const Color(0xFF3498DB);
        icon = Icons.directions_car_outlined;
        break;
      case 'enroute':
        message = 'En route';
        sub = 'Votre chauffeur est arrivé';
        color = const Color(0xFFC9A84C);
        icon = Icons.navigation_rounded;
        break;
      case 'completed':
        message = 'Trajet terminé';
        sub = 'Merci d\'avoir voyagé avec Luxury VTC';
        color = const Color(0xFF2ECC71);
        icon = Icons.check_circle_outline_rounded;
        break;
      case 'cancelled':
        message = 'Trajet annulé';
        sub = 'Ce trajet a été annulé';
        color = const Color(0xFFE74C3C);
        icon = Icons.cancel_outlined;
        break;
      default:
        message = status;
        sub = '';
        color = const Color(0xFF6B6660);
        icon = Icons.info_outline;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2), width: 0.5),
      ),
      child: Row(
        children: [
          status == 'pending'
              ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          )
              : Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message,
                    style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty)
                  Text(sub,
                      style: const TextStyle(
                          color: Color(0xFF6B6660), fontSize: 11, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutePoint extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String address;

  const _RoutePoint({
    required this.icon,
    required this.color,
    required this.label,
    required this.address,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Color(0xFF4A4540),
                      fontSize: 9,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                address.isNotEmpty ? address : '—',
                style: const TextStyle(
                    color: Color(0xFFF5F0E8),
                    fontSize: 13,
                    fontWeight: FontWeight.w300),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                color: Color(0xFF4A4540),
                fontSize: 9,
                letterSpacing: 2,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Color(0xFFF5F0E8),
                fontSize: 13,
                fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1A1A1A)
      ..strokeWidth = 0.5;

    // Lignes horizontales
    for (double y = 0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // Lignes verticales
    for (double x = 0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Quelques "routes" simulées
    final roadPaint = Paint()
      ..color = const Color(0xFF222222)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
        Offset(0, size.height * 0.35),
        Offset(size.width, size.height * 0.35),
        roadPaint);
    canvas.drawLine(
        Offset(size.width * 0.4, 0),
        Offset(size.width * 0.4, size.height),
        roadPaint);
    canvas.drawLine(
        Offset(0, size.height * 0.65),
        Offset(size.width, size.height * 0.65),
        roadPaint..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}