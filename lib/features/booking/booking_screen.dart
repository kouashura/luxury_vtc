import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:geolocator/geolocator.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> with SingleTickerProviderStateMixin {
  // Contrôleurs
  final TextEditingController _pickupController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final List<TextEditingController> _stopControllers = [];

  // Suggestions
  List<Map<String, dynamic>> _pickupSuggestions = [];
  List<Map<String, dynamic>> _destinationSuggestions = [];
  List<List<Map<String, dynamic>>> _stopSuggestions = [];

  // Coordonnées
  Map<String, double>? _pickupLocation;
  Map<String, double>? _destinationLocation;
  List<Map<String, double>?> _stopLocations = [];

  // États
  bool _isLoading = false;
  bool _isCalculating = false;
  bool _isGettingLocation = false;
  bool _isSearchingDriver = false;
  double _estimatedPrice = 0;
  int _estimatedDuration = 0;
  int _estimatedDistance = 0;
  String? _errorMessage;
  String? _locationStatus;

  // Suivi du chauffeur
  Map<String, dynamic>? _foundDriver;
  String? _rideId;
  String _rideStatus = 'searching';
  Map<String, double>? _driverCurrentLocation;
  List<Map<String, String>> _realRouteSteps = [];
  int _driverETA = 0;
  int _driverDistance = 0;
  Timer? _driverTrackingTimer;

  // Animation
  late AnimationController _animationController;
  late Animation<double> _pulseAnimation;

  // Écouteurs Firebase
  StreamSubscription<DocumentSnapshot>? _rideSubscription;
  StreamSubscription<DocumentSnapshot>? _driverSubscription;

  // Debounce
  Timer? _debounceTimer;

  // Tarifs
  static const double BASE_PRICE = 5000;
  static const double PRICE_PER_KM = 1200;
  static const double PRICE_PER_STOP = 2500;

  List<Map<String, dynamic>> _stops = [];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.3).animate(_animationController);
    _addStop();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _pickupController.dispose();
    _destinationController.dispose();
    for (var controller in _stopControllers) {
      controller.dispose();
    }
    _rideSubscription?.cancel();
    _driverSubscription?.cancel();
    _driverTrackingTimer?.cancel();
    _animationController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  double _calculateDistance(Map<String, double> point1, Map<String, double> point2) {
    const double R = 6371;
    final lat1 = point1['lat']! * pi / 180;
    final lat2 = point2['lat']! * pi / 180;
    final deltaLat = (point2['lat']! - point1['lat']!) * pi / 180;
    final deltaLng = (point2['lng']! - point1['lng']!) * pi / 180;

    final a = sin(deltaLat / 2) * sin(deltaLat / 2) +
        cos(lat1) * cos(lat2) * sin(deltaLng / 2) * sin(deltaLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  // OBTENIR LE VÉRITABLE ITINÉRAIRE ROUTIER AVEC OSRM
  Future<List<Map<String, String>>> _getRealRouteSteps(
      Map<String, double> start,
      Map<String, double> end,
      ) async {
    try {
      final String url =
          'http://router.project-osrm.org/route/v1/driving/'
          '${start['lng']},${start['lat']};${end['lng']},${end['lat']}'
          '?overview=full&geometries=geojson&steps=true&alternatives=false';

      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];

      final data = json.decode(response.body);
      if (data['code'] != 'Ok') return [];

      final route = data['routes'][0];
      final legs = route['legs'][0];
      final steps = legs['steps'];
      final double totalDistance = route['distance'] / 1000;

      final List<Map<String, String>> routeSteps = [];
      double cumulativeDistance = 0.0;

      for (int i = 0; i < steps.length; i++) {
        final step = steps[i];
        final double distance = (step['distance'] ?? 0.0) / 1000.0;
        final String instruction = step['maneuver']['instruction'] ?? 'Continuer tout droit';
        final String name = step['name']?.toString() ?? '';

        cumulativeDistance += distance;

        String stepName = '';
        if (name.isNotEmpty && name != 'unclassified' && name != 'road') {
          stepName = name;
        } else {
          final words = instruction.split(' ');
          if (words.length > 3) {
            stepName = words.sublist(words.length - 2, words.length).join(' ');
          } else {
            stepName = instruction.length > 40 ? instruction.substring(0, 40) : instruction;
          }
        }

        final double progress = totalDistance > 0 ? (cumulativeDistance / totalDistance) * 100 : 0;

        if (routeSteps.isEmpty ||
            distance > 1.5 ||
            i == 0 ||
            i == steps.length - 1 ||
            step['maneuver']['type'] == 'depart' ||
            step['maneuver']['type'] == 'arrive' ||
            step['maneuver']['type'] == 'turn') {
          routeSteps.add({
            'name': stepName,
            'type': step['maneuver']['type'] ?? 'road',
            'city': _extractCityFromStep(step),
            'distance': cumulativeDistance.toStringAsFixed(1),
            'progress': progress.toStringAsFixed(0),
          });
        }
      }

      if (routeSteps.length > 12) {
        final compressed = <Map<String, String>>[];
        for (int i = 0; i < routeSteps.length; i++) {
          if (i == 0 ||
              i == routeSteps.length - 1 ||
              i % (routeSteps.length ~/ 10) == 0) {
            compressed.add(routeSteps[i]);
          }
        }
        return compressed;
      }

      return routeSteps;
    } catch (e) {
      print('Erreur OSRM: $e');
      return [];
    }
  }

  String _extractCityFromStep(Map<String, dynamic> step) {
    if (step['destinations'] != null && step['destinations'].toString().isNotEmpty) {
      return step['destinations'].toString();
    }
    if (step['name'] != null && step['name'].toString().isNotEmpty) {
      return step['name'].toString();
    }
    return 'Route principale';
  }

  IconData _getIconForStepType(String type) {
    switch (type) {
      case 'depart': return Icons.my_location_rounded;
      case 'arrive': return Icons.flag_rounded;
      case 'turn': return Icons.turn_right;
      case 'merge': return Icons.merge_type;
      case 'fork': return Icons.shuffle;
      default: return Icons.directions_car;
    }
  }

  String _findNearestCity(double lat, double lng) {
    return 'Position actuelle';
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isGettingLocation = true;
      _errorMessage = null;
      _locationStatus = 'Vérification des permissions...';
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _errorMessage = 'Activez le GPS pour détecter votre position';
          _isGettingLocation = false;
          _locationStatus = null;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _errorMessage = 'Permission de localisation nécessaire';
            _isGettingLocation = false;
            _locationStatus = null;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _errorMessage = 'Activez la localisation dans les paramètres';
          _isGettingLocation = false;
          _locationStatus = null;
        });
        return;
      }

      _locationStatus = 'Recherche de votre position...';
      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.bestForNavigation,
        timeLimit: const Duration(seconds: 15),
      );

      final double lat = position.latitude;
      final double lng = position.longitude;

      _locationStatus = 'Position trouvée...';
      final addressData = await _getAddressWithFallback(lat, lng);

      if (mounted) {
        setState(() {
          _pickupController.text = addressData['display_name'];
          _pickupLocation = {'lat': lat, 'lng': lng};
          _locationStatus = null;
        });

        _pickupSuggestions = [];
        _calculateEstimation();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('📍 ${addressData['display_name']}')),
              ],
            ),
            backgroundColor: const Color(0xFF2ECC71),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Impossible de détecter votre position';
        _locationStatus = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _getAddressWithFallback(double lat, double lng) async {
    try {
      final url = 'https://nominatim.openstreetmap.org/reverse?'
          'lat=$lat&lon=$lng'
          '&format=json'
          '&addressdetails=1'
          '&accept-language=fr'
          '&zoom=18';

      final response = await http.get(Uri.parse(url), headers: {
        'User-Agent': 'LuxuryVTCApp/1.0',
      }).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data != null && data['display_name'] != null) {
          String address = data['display_name'];
          if (address.length > 80) address = address.substring(0, 80);
          return {'display_name': address, 'lat': lat, 'lng': lng};
        }
      }
    } catch (e) {}

    return {
      'display_name': '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
      'lat': lat,
      'lng': lng,
    };
  }

  Future<void> _searchLocations(String query, String type, [int? stopIndex]) async {
    if (query.isEmpty || query.length < 2) {
      setState(() {
        if (type == 'pickup') _pickupSuggestions = [];
        else if (type == 'destination') _destinationSuggestions = [];
        else if (type == 'stop' && stopIndex != null && _stopSuggestions.length > stopIndex) {
          _stopSuggestions[stopIndex] = [];
        }
      });
      return;
    }

    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      await _performSearch(query, type, stopIndex);
    });
  }

  Future<void> _performSearch(String query, String type, [int? stopIndex]) async {
    try {
      final encodedQuery = Uri.encodeComponent(query);
      final url = 'https://nominatim.openstreetmap.org/search?'
          'q=$encodedQuery'
          '&format=json'
          '&limit=10'
          '&addressdetails=1'
          '&accept-language=fr'
          '&countrycodes=ci';

      final response = await http.get(Uri.parse(url), headers: {
        'User-Agent': 'LuxuryVTCApp/1.0',
      }).timeout(const Duration(seconds: 5));

      final onlineResults = <Map<String, dynamic>>[];
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        for (var item in data) {
          String displayName = item['name'] ?? item['display_name'].split(',')[0];
          String subTitle = '';
          if (item['address'] != null) {
            final addr = item['address'];
            if (addr['suburb'] != null) subTitle = addr['suburb'];
            else if (addr['city'] != null) subTitle = addr['city'];
          }
          onlineResults.add({
            'display_name': displayName,
            'subtitle': subTitle,
            'lat': double.parse(item['lat'].toString()),
            'lon': double.parse(item['lon'].toString()),
            'icon': Icons.location_on_rounded,
            'isLocal': false,
          });
        }
      }

      if (mounted) {
        setState(() {
          if (type == 'pickup') {
            _pickupSuggestions = List<Map<String, dynamic>>.from(onlineResults);
          } else if (type == 'destination') {
            _destinationSuggestions = List<Map<String, dynamic>>.from(onlineResults);
          } else if (type == 'stop' && stopIndex != null) {
            while (_stopSuggestions.length <= stopIndex) {
              _stopSuggestions.add([]);
            }
            _stopSuggestions[stopIndex] = List<Map<String, dynamic>>.from(onlineResults);
          }
        });
      }
    } catch (e) {}
  }

  void _selectLocation(Map<String, dynamic> suggestion, String type, [int? stopIndex]) {
    setState(() {
      if (type == 'pickup') {
        _pickupController.text = suggestion['display_name'];
        _pickupLocation = {'lat': suggestion['lat'] as double, 'lng': suggestion['lon'] as double};
        _pickupSuggestions = [];
      } else if (type == 'destination') {
        _destinationController.text = suggestion['display_name'];
        _destinationLocation = {'lat': suggestion['lat'] as double, 'lng': suggestion['lon'] as double};
        _destinationSuggestions = [];
      } else if (type == 'stop' && stopIndex != null) {
        _stopControllers[stopIndex].text = suggestion['display_name'];
        while (_stopLocations.length <= stopIndex) {
          _stopLocations.add(null);
        }
        _stopLocations[stopIndex] = {'lat': suggestion['lat'] as double, 'lng': suggestion['lon'] as double};
        while (_stopSuggestions.length <= stopIndex) {
          _stopSuggestions.add([]);
        }
        _stopSuggestions[stopIndex] = [];
      }
    });
    _calculateEstimation();
  }

  int _calculateDuration(double distanceKm) => (distanceKm * 2).toInt();

  Future<void> _calculateEstimation() async {
    if (_pickupLocation == null || _destinationLocation == null) return;
    setState(() => _isCalculating = true);

    try {
      double totalDistance = _calculateDistance(_pickupLocation!, _destinationLocation!);
      int totalDuration = _calculateDuration(totalDistance);
      final validStops = _stopLocations.where((loc) => loc != null).toList();

      for (int i = 0; i < validStops.length; i++) {
        final prevLoc = i == 0 ? _pickupLocation! : validStops[i - 1]!;
        final stopDistance = _calculateDistance(prevLoc, validStops[i]!);
        totalDistance += stopDistance;
        totalDuration += _calculateDuration(stopDistance) + 5;
      }

      if (validStops.isNotEmpty) {
        final stopDistance = _calculateDistance(validStops.last!, _destinationLocation!);
        totalDistance += stopDistance;
        totalDuration += _calculateDuration(stopDistance);
      }

      double price = BASE_PRICE + totalDistance * PRICE_PER_KM + validStops.length * PRICE_PER_STOP;
      price = (price / 100).ceil() * 100;

      setState(() {
        _estimatedPrice = price;
        _estimatedDuration = totalDuration;
        _estimatedDistance = totalDistance.toInt();
        _isCalculating = false;
      });
    } catch (e) {
      setState(() => _isCalculating = false);
    }
  }

  Future<void> _searchForDriver() async {
    if (!_validateForm()) return;

    setState(() {
      _isSearchingDriver = true;
      _errorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Utilisateur non connecté');

      final validStopsText = _stopControllers.where((c) => c.text.isNotEmpty).map((c) => c.text).toList();
      final allStopsLocations = _stopLocations.where((loc) => loc != null).toList();

      _realRouteSteps.clear();
      if (_pickupLocation != null && _destinationLocation != null) {
        _realRouteSteps = await _getRealRouteSteps(_pickupLocation!, _destinationLocation!);
      }

      final rideData = {
        'clientId': user.uid,
        'clientName': user.displayName ?? 'Client',
        'clientPhone': user.phoneNumber ?? '',
        'pickupAddress': _pickupController.text,
        'pickupLocation': {'lat': _pickupLocation!['lat'], 'lng': _pickupLocation!['lng']},
        'dropoffAddress': _destinationController.text,
        'dropoffLocation': {'lat': _destinationLocation!['lat'], 'lng': _destinationLocation!['lng']},
        'stops': validStopsText,
        'stopsLocations': allStopsLocations.map((loc) => {'lat': loc!['lat'], 'lng': loc['lng']}).toList(),
        'routeSteps': _realRouteSteps,
        'vehicleType': 'VIP Taxi',
        'estimatedPrice': _estimatedPrice.toInt(),
        'estimatedDistance': _estimatedDistance,
        'estimatedDuration': _estimatedDuration,
        'finalPrice': _estimatedPrice.toInt(),
        'status': 'pending',
        'driverId': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final docRef = await FirebaseFirestore.instance.collection('rides').add(rideData);
      _rideId = docRef.id;

      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'totalRides': FieldValue.increment(1),
      });

      _rideSubscription = FirebaseFirestore.instance
          .collection('rides')
          .doc(_rideId)
          .snapshots()
          .listen((snapshot) async {
        if (snapshot.exists && mounted) {
          final data = snapshot.data() as Map<String, dynamic>;
          final status = data['status'];

          if (status == 'accepted' && data['driverId'] != null) {
            final driverDoc = await FirebaseFirestore.instance
                .collection('drivers')
                .doc(data['driverId'])
                .get();

            if (driverDoc.exists && mounted) {
              setState(() {
                _foundDriver = driverDoc.data();
                _rideStatus = 'driver_assigned';
                _isSearchingDriver = false;
              });

              await snapshot.reference.update({
                'status': 'driver_assigned',
                'updatedAt': FieldValue.serverTimestamp(),
              });

              _startDriverTracking(data['driverId']);
            }
          } else if (status == 'driver_arrived' && mounted) {
            setState(() => _rideStatus = 'driver_arrived');
            _showDriverArrivedNotification();
          } else if (status == 'started' && mounted) {
            setState(() => _rideStatus = 'started');
          } else if (status == 'completed' && mounted) {
            _rideSubscription?.cancel();
            _driverSubscription?.cancel();
            _driverTrackingTimer?.cancel();
            context.go('/home');
          } else if (status == 'cancelled' && mounted) {
            setState(() {
              _isSearchingDriver = false;
              _foundDriver = null;
              _rideId = null;
              _rideStatus = 'searching';
            });
          }
        }
      });

      _simulateDriverSearch();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Course enregistrée ! Recherche d\'un chauffeur...'),
          backgroundColor: Color(0xFF2ECC71),
          duration: Duration(seconds: 2),
        ),
      );

    } catch (e) {
      setState(() {
        _isSearchingDriver = false;
        _errorMessage = 'Erreur: ${e.toString()}';
      });
    }
  }

  void _startDriverTracking(String driverId) {
    _driverSubscription = FirebaseFirestore.instance
        .collection('drivers')
        .doc(driverId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && mounted) {
        final data = snapshot.data() as Map<String, dynamic>;
        if (data['currentLocation'] != null) {
          final lat = data['currentLocation']['lat'] as double;
          final lng = data['currentLocation']['lng'] as double;

          setState(() {
            _driverCurrentLocation = {'lat': lat, 'lng': lng};

            if (_pickupLocation != null) {
              _driverDistance = _calculateDistance(_driverCurrentLocation!, _pickupLocation!).toInt();
              _driverETA = (_driverDistance * 2).toInt();

              if (_driverDistance < 0.1 && _rideStatus == 'driver_assigned') {
                _updateRideStatus('driver_arrived');
              }
            }
          });
        }
      }
    });

    _driverTrackingTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (_driverCurrentLocation != null && _pickupLocation != null && _rideStatus == 'driver_assigned') {
        final newLat = _driverCurrentLocation!['lat']! +
            (_pickupLocation!['lat']! - _driverCurrentLocation!['lat']!) * 0.05;
        final newLng = _driverCurrentLocation!['lng']! +
            (_pickupLocation!['lng']! - _driverCurrentLocation!['lng']!) * 0.05;

        setState(() {
          _driverCurrentLocation = {'lat': newLat, 'lng': newLng};
          _driverDistance = _calculateDistance(_driverCurrentLocation!, _pickupLocation!).toInt();
          _driverETA = (_driverDistance * 2).toInt();

          if (_driverDistance < 0.1) {
            _updateRideStatus('driver_arrived');
            timer.cancel();
          }
        });
      }
    });
  }

  Future<void> _updateRideStatus(String status) async {
    if (_rideId != null) {
      await FirebaseFirestore.instance.collection('rides').doc(_rideId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      setState(() => _rideStatus = status);
    }
  }

  void _showDriverArrivedNotification() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.event_available, color: Color(0xFF2ECC71)),
            SizedBox(width: 12),
            Text('🚗 Votre chauffeur est arrivé !'),
          ],
        ),
        backgroundColor: Color(0xFF2ECC71),
        duration: Duration(seconds: 5),
      ),
    );
  }

  void _simulateDriverSearch() {
    Future.delayed(const Duration(seconds: 3), () async {
      if (_rideId != null && mounted && _isSearchingDriver) {
        final dummyDriver = {
          'name': 'Jean Kouadio',
          'phone': '+225 07 00 00 00 01',
          'vehicleModel': 'Mercedes Classe E (Noir)',
          'vehiclePlate': 'AB 123 CD',
          'photoUrl': '',
          'rating': 4.9,
          'totalRides': 1250,
          'currentLocation': {'lat': 5.3400, 'lng': -4.0300},
        };

        await FirebaseFirestore.instance.collection('drivers').doc('driver_123').set(dummyDriver);

        await FirebaseFirestore.instance.collection('rides').doc(_rideId).update({
          'driverId': 'driver_123',
          'status': 'accepted',
          'driverInfo': dummyDriver,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          setState(() {
            _foundDriver = dummyDriver;
            _isSearchingDriver = false;
          });
          _startDriverTracking('driver_123');
        }
      }
    });
  }

  void _cancelSearch() async {
    if (_rideId != null) {
      await FirebaseFirestore.instance.collection('rides').doc(_rideId).update({
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _rideSubscription?.cancel();
      _driverSubscription?.cancel();
      _driverTrackingTimer?.cancel();
    }
    setState(() {
      _isSearchingDriver = false;
      _foundDriver = null;
      _rideId = null;
      _rideStatus = 'searching';
    });
  }

  bool _validateForm() {
    if (_pickupController.text.isEmpty) {
      setState(() => _errorMessage = 'Adresse de départ requise');
      return false;
    }
    if (_destinationController.text.isEmpty) {
      setState(() => _errorMessage = 'Destination requise');
      return false;
    }
    setState(() => _errorMessage = null);
    return true;
  }

  void _addStop() {
    setState(() {
      _stopControllers.add(TextEditingController());
      _stopLocations.add(null);
      _stopSuggestions.add([]);
      _stops.add({'address': '', 'order': _stops.length + 1});
    });
  }

  void _removeStop(int index) {
    setState(() {
      _stopControllers[index].dispose();
      _stopControllers.removeAt(index);
      _stopLocations.removeAt(index);
      _stopSuggestions.removeAt(index);
      _stops.removeAt(index);
    });
    _calculateEstimation();
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return remainingMinutes == 0 ? '$hours h' : '$hours h $remainingMinutes min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A0A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Color(0xFFC9A84C)),
          onPressed: () {
            if (_rideStatus == 'searching') {
              context.go('/home');
            } else {
              _cancelSearch();
            }
          },
        ),
        title: Text(
          _rideStatus == 'searching' ? 'VIP TAXI' :
          _rideStatus == 'driver_assigned' ? 'CHAUFFEUR EN ROUTE' :
          _rideStatus == 'driver_arrived' ? 'CHAUFFEUR ARRIVÉ' :
          _rideStatus == 'started' ? 'COURSE EN COURS' : 'VIP TAXI',
          style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 2),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isSearchingDriver) return _buildSearchingScreen();
    if (_rideStatus == 'driver_assigned') return _buildDriverTrackingScreen();
    if (_rideStatus == 'driver_arrived') return _buildDriverArrivedScreen();
    if (_rideStatus == 'started') return _buildRideInProgressScreen();
    if (_foundDriver != null) return _buildDriverFoundScreen();
    return _buildBookingForm();
  }

  Widget _buildSearchingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [Color(0xFFC9A84C), Color(0xFFE8C97A)]),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFC9A84C).withOpacity(0.3),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: const Icon(Icons.search, color: Color(0xFF0A0A0A), size: 40),
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            'RECHERCHE DE CHAUFFEUR VIP',
            style: TextStyle(color: Color(0xFFC9A84C), fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 2),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1600),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${_estimatedPrice.toStringAsFixed(0)} FCFA',
              style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${_estimatedDistance} km • ${_formatDuration(_estimatedDuration)}',
            style: const TextStyle(color: Color(0xFF6B6660)),
          ),
          const SizedBox(height: 48),
          ElevatedButton(
            onPressed: _cancelSearch,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              side: const BorderSide(color: Color(0xFFE74C3C)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('ANNULER', style: TextStyle(color: Color(0xFFE74C3C))),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverFoundScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1E1600), Color(0xFF141414)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC9A84C).withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 70, height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [Color(0xFFC9A84C), Color(0xFFE8C97A)]),
                      ),
                      child: const Center(
                        child: Icon(Icons.person, color: Color(0xFF0A0A0A), size: 40),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_foundDriver!['name'] ?? 'Chauffeur VIP',
                              style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 20, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.star, color: Color(0xFFC9A84C), size: 16),
                              const SizedBox(width: 4),
                              Text('${_foundDriver!['rating'] ?? 4.9} ★', style: const TextStyle(color: Color(0xFFADA89D))),
                              const SizedBox(width: 12),
                              const Icon(Icons.verified, color: Color(0xFF2ECC71), size: 14),
                              const SizedBox(width: 4),
                              const Text('VIP Certifié', style: TextStyle(color: Color(0xFF2ECC71), fontSize: 11)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(color: Color(0xFF2A2A2A), height: 24),
                _infoRow(Icons.directions_car, 'Véhicule', _foundDriver!['vehicleModel'] ?? 'Mercedes Classe E'),
                const SizedBox(height: 12),
                _infoRow(Icons.emoji_transportation, 'Plaque', _foundDriver!['vehiclePlate'] ?? 'AB 123 CD'),
                const SizedBox(height: 12),
                _infoRow(Icons.phone, 'Contact', _foundDriver!['phone'] ?? '+225 XX XX XX XX'),
                const SizedBox(height: 12),
                _infoRow(Icons.timeline, 'Courses', '${_foundDriver!['totalRides'] ?? 1250}+'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _cancelSearch,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    side: const BorderSide(color: Color(0xFFE74C3C)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('ANNULER', style: TextStyle(color: Color(0xFFE74C3C))),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFC9A84C), Color(0xFFE8C97A)]),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('EN ATTENTE', style: TextStyle(color: Color(0xFF0A0A0A), fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Le chauffeur a été notifié et arrive vers vous',
            style: TextStyle(color: Color(0xFF6B6660), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverTrackingScreen() {
    final validStops = _stopControllers.where((c) => c.text.isNotEmpty).toList();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Carte du chauffeur
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF1E1600), Color(0xFF141414)]),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFC9A84C).withOpacity(0.3)),
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFC9A84C).withOpacity(0.3), width: 2),
                            ),
                            child: const Icon(Icons.directions_car, color: Color(0xFFC9A84C), size: 50),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Color(0xFF2ECC71),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check, color: Colors.white, size: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'CHAUFFEUR EN ROUTE',
                        style: TextStyle(color: Color(0xFFC9A84C), fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 2),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFC9A84C).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.timer, color: Color(0xFFC9A84C), size: 16),
                                const SizedBox(width: 4),
                                Text(_formatDuration(_driverETA), style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 13)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFC9A84C).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.route, color: Color(0xFFC9A84C), size: 16),
                                const SizedBox(width: 4),
                                Text('${_driverDistance} km', style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ITINÉRAIRE ROUTIER RÉEL
                if (_realRouteSteps.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            Icon(Icons.route_outlined, color: Color(0xFFC9A84C), size: 20),
                            SizedBox(width: 8),
                            Text(
                              'ITINÉRAIRE ROUTIER',
                              style: TextStyle(color: Color(0xFFC9A84C), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Départ
                      _buildRouteCard(
                        icon: Icons.my_location_rounded,
                        name: 'DÉPART',
                        address: _pickupController.text,
                        distance: '0 km',
                        progress: '0%',
                        isStart: true,
                      ),

                      // Étapes intermédiaires
                      ..._realRouteSteps.asMap().entries.map((entry) {
                        final index = entry.key;
                        final step = entry.value;

                        return Column(
                          children: [
                            Container(
                              width: 2,
                              height: 20,
                              color: const Color(0xFFC9A84C).withOpacity(0.3),
                            ),
                            _buildRouteCard(
                              icon: _getIconForStepType(step['type']!),
                              name: step['name']!,
                              address: step['city']!,
                              distance: '${step['distance']} km',
                              progress: '${step['progress']}%',
                              isStart: false,
                            ),
                          ],
                        );
                      }),

                      // Arrivée
                      Container(
                        width: 2,
                        height: 20,
                        color: const Color(0xFFC9A84C).withOpacity(0.3),
                      ),
                      _buildRouteCard(
                        icon: Icons.flag_rounded,
                        name: 'DESTINATION',
                        address: _destinationController.text,
                        distance: '${_estimatedDistance} km',
                        progress: '100%',
                        isStart: false,
                        isEnd: true,
                      ),
                    ],
                  ),

                const SizedBox(height: 24),

                // Arrêts demandés
                if (validStops.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141414),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF2A2A2A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.pause_circle_outlined, color: Color(0xFFC9A84C), size: 20),
                            const SizedBox(width: 8),
                            const Text(
                              'ARRÊTS DEMANDÉS',
                              style: TextStyle(color: Color(0xFF6B6660), fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...List.generate(validStops.length, (idx) =>
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 24, height: 24,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFC9A84C).withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Center(
                                      child: Text('${idx + 1}', style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 11, fontWeight: FontWeight.w600)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      validStops[idx].text,
                                      style: const TextStyle(color: Color(0xFFADA89D), fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Barre de progression
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF111111),
            border: const Border(top: BorderSide(color: Color(0xFF1E1E1E))),
          ),
          child: Column(
            children: [
              LinearProgressIndicator(
                value: _driverDistance > 0 ?
                max(0, min(1, 1 - (_driverDistance / _estimatedDistance))) : 0,
                backgroundColor: const Color(0xFF2A2A2A),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFC9A84C)),
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 12),
              Text(
                'Le chauffeur arrive dans ${_formatDuration(_driverETA)}',
                style: const TextStyle(color: Color(0xFFADA89D), fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRouteCard({
    required IconData icon,
    required String name,
    required String address,
    required String distance,
    required String progress,
    bool isStart = false,
    bool isEnd = false,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isStart || isEnd ? const Color(0xFF1E1E1E) : const Color(0xFF141414),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isStart ? const Color(0xFFC9A84C).withOpacity(0.5) :
          isEnd ? const Color(0xFF2ECC71).withOpacity(0.5) :
          const Color(0xFF2A2A2A),
          width: isStart || isEnd ? 1.5 : 1,
        ),
        boxShadow: isStart || isEnd ? [
          BoxShadow(
            color: isStart ? const Color(0xFFC9A84C).withOpacity(0.1) : const Color(0xFF2ECC71).withOpacity(0.1),
            blurRadius: 8,
          ),
        ] : [],
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: (isStart ? const Color(0xFFC9A84C) : isEnd ? const Color(0xFF2ECC71) : const Color(0xFFC9A84C)).withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: isStart ? const Color(0xFFC9A84C) : isEnd ? const Color(0xFF2ECC71) : const Color(0xFFC9A84C), size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: isStart || isEnd ? const Color(0xFFF5F0E8) : const Color(0xFFC9A84C),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  address,
                  style: const TextStyle(color: Color(0xFFADA89D), fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                distance,
                style: TextStyle(
                  color: isStart || isEnd ? const Color(0xFFC9A84C) : const Color(0xFF6B6660),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFC9A84C).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  progress,
                  style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDriverArrivedScreen() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 100, height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF2ECC71).withOpacity(0.1),
                      border: Border.all(color: const Color(0xFF2ECC71), width: 3),
                    ),
                    child: const Icon(Icons.event_available, color: Color(0xFF2ECC71), size: 50),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'CHAUFFEUR ARRIVÉ',
                  style: TextStyle(color: Color(0xFF2ECC71), fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Votre chauffeur vous attend',
                  style: TextStyle(color: Color(0xFFADA89D), fontSize: 14),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141414),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.directions_car, color: Color(0xFFC9A84C), size: 20),
                          const SizedBox(width: 8),
                          Text(_foundDriver?['vehicleModel'] ?? 'Mercedes Classe E', style: const TextStyle(color: Color(0xFFF5F0E8))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.emoji_transportation, color: Color(0xFFC9A84C), size: 20),
                          const SizedBox(width: 8),
                          Text(_foundDriver?['vehiclePlate'] ?? 'AB 123 CD', style: const TextStyle(color: Color(0xFFF5F0E8))),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1600),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.hourglass_empty, color: Color(0xFFC9A84C), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Le chauffeur va démarrer la course',
                        style: TextStyle(color: Color(0xFFADA89D), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRideInProgressScreen() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.directions_car, color: Color(0xFFC9A84C), size: 80),
                const SizedBox(height: 24),
                const Text(
                  'COURSE EN COURS',
                  style: TextStyle(color: Color(0xFFC9A84C), fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 2),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Suivez votre trajet en temps réel',
                  style: TextStyle(color: Color(0xFFADA89D), fontSize: 14),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141414),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFC9A84C).withOpacity(0.3)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Départ', style: TextStyle(color: Color(0xFFC9A84C), fontSize: 12)),
                          Expanded(
                            child: Text(
                              _pickupController.text.split(',').first,
                              style: const TextStyle(color: Color(0xFFADA89D), fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Icon(Icons.arrow_downward, color: Color(0xFF6B6660), size: 20),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Arrivée', style: TextStyle(color: Color(0xFF2ECC71), fontSize: 12)),
                          Expanded(
                            child: Text(
                              _destinationController.text.split(',').first,
                              style: const TextStyle(color: Color(0xFFADA89D), fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBookingForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_locationStatus != null)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E1600), Color(0xFF141414)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC9A84C))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_locationStatus!, style: const TextStyle(color: Color(0xFFADA89D), fontSize: 13))),
                ],
              ),
            ),

          if (_estimatedPrice > 0)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E1600), Color(0xFF141414)]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFC9A84C).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 55, height: 55,
                    decoration: BoxDecoration(color: const Color(0xFFC9A84C).withOpacity(0.1), borderRadius: BorderRadius.circular(15)),
                    child: const Icon(Icons.receipt_long_outlined, color: Color(0xFFC9A84C), size: 30),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ESTIMATION VIP', style: TextStyle(color: Color(0xFF6B6660), fontSize: 10, letterSpacing: 2)),
                        Text('${_estimatedPrice.toStringAsFixed(0)} FCFA', style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 28, fontWeight: FontWeight.w700)),
                        Text('${_estimatedDistance} km • ${_formatDuration(_estimatedDuration)}', style: const TextStyle(color: Color(0xFFADA89D), fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1600),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC9A84C).withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 60, height: 60,
                  decoration: BoxDecoration(color: const Color(0xFFC9A84C).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.directions_car_outlined, color: Color(0xFFC9A84C), size: 32),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('VIP TAXI', style: TextStyle(color: Color(0xFFF5F0E8), fontSize: 16, fontWeight: FontWeight.w600)),
                      Text('Mercedes Classe E • Noir', style: TextStyle(color: Color(0xFFADA89D), fontSize: 12)),
                      Text('5 000 FCFA + 1 200 FCFA/km', style: TextStyle(color: Color(0xFFC9A84C), fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          _buildLocationFieldWithGPS(
            controller: _pickupController,
            label: 'DÉPART',
            hint: 'Votre position actuelle',
            icon: Icons.my_location_rounded,
            suggestions: _pickupSuggestions,
            onChanged: (v) => _searchLocations(v, 'pickup'),
            onSelect: (s) => _selectLocation(s, 'pickup'),
            onGPSPressed: _getCurrentLocation,
            isGettingLocation: _isGettingLocation,
          ),

          const SizedBox(height: 16),

          _buildLocationField(
            controller: _destinationController,
            label: 'DESTINATION',
            hint: 'Où allez-vous ?',
            icon: Icons.flag_rounded,
            suggestions: _destinationSuggestions,
            onChanged: (v) => _searchLocations(v, 'destination'),
            onSelect: (s) => _selectLocation(s, 'destination'),
          ),

          const SizedBox(height: 24),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('ARRÊTS', style: TextStyle(color: Color(0xFF6B6660), fontSize: 10, letterSpacing: 2)),
              GestureDetector(
                onTap: _addStop,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9A84C).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.add, color: Color(0xFFC9A84C), size: 16),
                      SizedBox(width: 4),
                      Text('Ajouter', style: TextStyle(color: Color(0xFFC9A84C), fontSize: 11)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _stopControllers.length,
            itemBuilder: (context, index) => _buildStopCard(index),
          ),

          const SizedBox(height: 32),

          GestureDetector(
            onTap: _searchForDriver,
            child: Container(
              width: double.infinity,
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFC9A84C), Color(0xFFE8C97A), Color(0xFFC9A84C)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text(
                  "RÉSERVER MON VIP TAXI",
                  style: TextStyle(color: Color(0xFF0A0A0A), fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 2),
                ),
              ),
            ),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFE74C3C).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE74C3C).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_rounded, color: Color(0xFFE74C3C), size: 18),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_errorMessage!, style: const TextStyle(color: Color(0xFFE74C3C), fontSize: 13))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required List<Map<String, dynamic>> suggestions,
    required Function(String) onChanged,
    required Function(Map<String, dynamic>) onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141414),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF2A2A2A)),
          ),
          child: Column(
            children: [
              TextField(
                controller: controller,
                onChanged: onChanged,
                style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 14),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(color: Color(0xFF3A3A3A)),
                  prefixIcon: Icon(icon, color: const Color(0xFFC9A84C), size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
              ),
              if (suggestions.isNotEmpty)
                _buildSuggestionsList(suggestions, onSelect),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLocationFieldWithGPS({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required List<Map<String, dynamic>> suggestions,
    required Function(String) onChanged,
    required Function(Map<String, dynamic>) onSelect,
    required VoidCallback onGPSPressed,
    required bool isGettingLocation,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141414),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF2A2A2A)),
          ),
          child: Column(
            children: [
              TextField(
                controller: controller,
                onChanged: onChanged,
                style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 14),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(color: Color(0xFF3A3A3A)),
                  prefixIcon: Icon(icon, color: const Color(0xFFC9A84C), size: 20),
                  suffixIcon: IconButton(
                    icon: isGettingLocation
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC9A84C)))
                        : const Icon(Icons.gps_fixed_rounded, color: Color(0xFFC9A84C), size: 22),
                    onPressed: onGPSPressed,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
              ),
              if (suggestions.isNotEmpty)
                _buildSuggestionsList(suggestions, onSelect),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSuggestionsList(List<Map<String, dynamic>> suggestions, Function(Map<String, dynamic>) onSelect) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: suggestions.length,
        itemBuilder: (context, index) {
          final suggestion = suggestions[index];
          return GestureDetector(
            onTap: () => onSelect(suggestion),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: const Color(0xFF2A2A2A),
                    width: index == suggestions.length - 1 ? 0 : 0.5,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(suggestion['icon'] ?? Icons.location_on_rounded, color: const Color(0xFFC9A84C), size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          suggestion['display_name'],
                          style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 14, fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (suggestion['subtitle'] != null && suggestion['subtitle'].toString().isNotEmpty)
                          Text(
                            suggestion['subtitle'],
                            style: const TextStyle(color: Color(0xFF6B6660), fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStopCard(int index) {
    final List<Map<String, dynamic>> suggestions = _stopSuggestions.length > index ? _stopSuggestions[index] : [];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF141414),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF2A2A2A)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9A84C).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text('${index + 1}', style: const TextStyle(color: Color(0xFFC9A84C), fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _stopControllers[index],
                    onChanged: (v) => _searchLocations(v, 'stop', index),
                    style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Ajouter un arrêt',
                      hintStyle: TextStyle(color: Color(0xFF3A3A3A)),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _removeStop(index),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE74C3C).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.close_rounded, color: Color(0xFFE74C3C), size: 16),
                  ),
                ),
              ],
            ),
          ),
          if (suggestions.isNotEmpty)
            _buildSuggestionsList(suggestions, (s) => _selectLocation(s, 'stop', index)),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFC9A84C), size: 20),
        const SizedBox(width: 12),
        SizedBox(width: 70, child: Text(label, style: const TextStyle(color: Color(0xFF6B6660), fontSize: 12))),
        Expanded(child: Text(value, style: const TextStyle(color: Color(0xFFF5F0E8), fontSize: 13))),
      ],
    );
  }
}