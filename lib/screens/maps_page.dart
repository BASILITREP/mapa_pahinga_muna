import 'dart:typed_data';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mapa_pahinga_muna/helpers/mapbox_service.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';


class MapsPage extends StatefulWidget {
  const MapsPage({super.key});

  @override
  State<MapsPage> createState() => MapsPageState();
}

class MapsPageState extends State<MapsPage> {
  MapboxMap? mapboxMap;

  final TextEditingController _searchController = TextEditingController();
  final MapboxService _mapboxService = MapboxService();
  List<dynamic> _searchResults = [];
  bool _isSearching = false;
  PolylineAnnotationManager? _polylineAnnotationManager;
  PolylineAnnotation? _routeAnnotation;

  List<geo.Position> polylinePoints = [
    geo.Position(
      latitude: 14.588690,
      longitude: 121.007646,
      timestamp: DateTime.now(),
      accuracy: 0.0,
      altitude: 0.0,
      altitudeAccuracy: 0.0,
      heading: 0.0,
      headingAccuracy: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
    ),
    geo.Position(
      latitude: 14.581826,
      longitude: 121.000781,
      timestamp: DateTime.now(),
      accuracy: 0.0,
      altitude: 0.0,
      altitudeAccuracy: 0.0,
      heading: 0.0,
      headingAccuracy: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
    )
  ];


  



  // Annotation state
  PointAnnotationManager? _pointAnnotationManager;
  PointAnnotation? _placeAnnotation;
  Uint8List? _markerBytes;


  @override
  void initState() {
    super.initState();
  }
  

  //create map
  void _onMapCreated(MapboxMap controller) {
    mapboxMap = controller;

    mapboxMap?.loadStyleURI(MapboxStyles.MAPBOX_STREETS).then((_) async {
      await _initAnnotations();
    // Initialize polyline manager once style is loaded
    _polylineAnnotationManager =
      await mapboxMap!.annotations.createPolylineAnnotationManager();
    });
  }




 Future<void> _goToUserLocation() async {
    try {
      // Check for location permission
      geo.LocationPermission permission = await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied) {
          // Handle permission denied
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permissions are denied')),
          );
          return;
        }
      }
      
      if (permission == geo.LocationPermission.deniedForever) {
        // Handle permanently denied
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permissions are permanently denied, we cannot request permissions.'),
          ),
        );
        return;
      }
      
      // Get current position
      final geo.Position position = await geo.Geolocator.getCurrentPosition(
        desiredAccuracy: geo.LocationAccuracy.high
      );
      
      // Move camera to user location
      final userLocation = Position(position.longitude, position.latitude);
      
      mapboxMap?.setCamera(
        CameraOptions(
          center: Point(coordinates: userLocation),
          zoom: 15.0,
        ),
      );
      
      // Show marker at user's location
      await _showMarkerAt(position.longitude, position.latitude);
      
    } catch (e) {
      print('Error getting location: $e');
      // Fallback to default location if there's an error
      final defaultLocation = Position(120.9842, 14.5995); // Manila
      
      mapboxMap?.setCamera(
        CameraOptions(
          center: Point(coordinates: defaultLocation),
          zoom: 15.0,
        ),
      );
    }
  }

  void _searchPlace(String query) async {
    setState(() {
      _isSearching = true;
    });
    
    try {
      final places = await _mapboxService.searchPlaces(query);
      setState(() {
        _searchResults = places;
        _isSearching = false;
      });
    } catch (e) {
      print('Error searching for places: $e');
      setState(() {
        _isSearching = false;
      });
    }
  }

  Future<void> _initAnnotations() async {
    if (mapboxMap == null) return;

    _pointAnnotationManager =
  await mapboxMap!.annotations.createPointAnnotationManager();

    // Preload your marker image (make sure it's added to pubspec.yaml)
    try {
      _markerBytes = await _loadMarkerImage();
    } catch (_) {
      // If the asset is missing, you can still set it later
    }
  }

  Future<Uint8List> _loadMarkerImage() async {
    final data = await rootBundle.load('assets/gps.png');
    return data.buffer.asUint8List();
  }

  Future<void> _showMarkerAt(double lon, double lat) async {
    if (_pointAnnotationManager == null) {
      await _initAnnotations();
    }

    // Remove previous marker
    if (_placeAnnotation != null) {
      await _pointAnnotationManager?.delete(_placeAnnotation!);
      _placeAnnotation = null;
    }

    final bytes = _markerBytes ?? await _loadMarkerImage();

    final options = PointAnnotationOptions(
      geometry: Point(coordinates: Position(lon, lat)),
      image: bytes,
      iconSize: 0.4,
    );

    final created = await _pointAnnotationManager!.create(options);
    _placeAnnotation = created;
  }

  Future<void> _drawRouteFromUserTo(double destLon, double destLat) async {
    try {
      // Ensure polyline manager exists
      if (mapboxMap == null) return;
  if (_polylineAnnotationManager == null) {
    _polylineAnnotationManager =
    await mapboxMap!.annotations.createPolylineAnnotationManager();
  }

      // Permissions and current location
      geo.LocationPermission permission = await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied) return;
      }
      if (permission == geo.LocationPermission.deniedForever) return;

      final geo.Position user = await geo.Geolocator.getCurrentPosition(
        desiredAccuracy: geo.LocationAccuracy.high,
      );

      final coords = [
        Position(user.longitude, user.latitude),
        Position(destLon, destLat),
      ];

      // Remove previous route
      if (_routeAnnotation != null) {
        await _polylineAnnotationManager!.delete(_routeAnnotation!);
        _routeAnnotation = null;
      }

      final routeOptions = PolylineAnnotationOptions(
        geometry: LineString(coordinates: coords),
        lineColor: Colors.blue.value,
        lineWidth: 5.0,
      );

  final created = await _polylineAnnotationManager!.create(routeOptions);
  _routeAnnotation = created;
    } catch (e) {
      debugPrint('Failed to draw route: $e');
    }
  }

  //add marker
  Future<void> _goToPlace(dynamic place) async {
    final coordinates = List<double>.from(place['center']); // [lon, lat]

    mapboxMap?.setCamera(
      CameraOptions(
        center: Point(coordinates: Position(coordinates[0], coordinates[1])),
        zoom: 15.0,

      ),
    );

    await _showMarkerAt(coordinates[0], coordinates[1]);
  await _drawRouteFromUserTo(coordinates[0], coordinates[1]);


    // Clear results after selection
    setState(() {
      _searchResults = [];
      _searchController.text = place['place_name'];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Map Widget
          MapWidget(
          key: const ValueKey("mapWidget"),
          onMapCreated: _onMapCreated,
          
          cameraOptions: CameraOptions(
            center: Point(coordinates: Position(120.9842, 14.5995)), // Manila
            zoom: 12.0,
          ),
        ),

          // Search bar
          Positioned(
            top: 40,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4.0,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,

                    decoration: InputDecoration(
                      hintText: 'Search for a place',
                      //image icon
                      prefixIcon: Container(
                        margin: EdgeInsets.symmetric(horizontal: 12),
                        child: Image.asset(
                          'assets/equicomLogo.png',
                          width: 30,
                          height: 30,
                        ),
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchResults = [];
                                });
                              },
                            )
                          : null,
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color:Color(0xFFCF9830))
                      ),
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                    onChanged: (value) {
                      if (value.length > 2) {
                        _searchPlace(value);
                      } else if (value.isEmpty) {
                        setState(() {
                          _searchResults = [];
                        });
                      }
                    },
                  ),
                ),
                
                // Search results
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 4.0,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    constraints: BoxConstraints(maxHeight: 200),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final place = _searchResults[index];
                        return ListTile(
                          title: Text(place['text']),
                          subtitle: Text(
                            place['place_name'],
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _goToPlace(place),
                        );
                      },
                    ),
                  ),
                
                // Loading indicator
                if (_isSearching)
                  Container(
                    margin: EdgeInsets.only(top: 4),
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),

          // User location button
          Positioned(
            bottom: 100,
            right: 30,
            child: FloatingActionButton(
              backgroundColor: Color(0xFFCF9830),
              onPressed: () {
                // Implement user location tracking here
                _goToUserLocation();
                print('User location button pressed');
              },
              child: Icon(Icons.my_location, color: Colors.white),
            ),
          ),
          Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  color: Color(0xFFCF9830),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      spreadRadius: 2,
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.home, color: Colors.white),
                      onPressed: () {},
                    ),
                    IconButton(
                      icon: const Icon(Icons.grid_view, color: Colors.white),
                      onPressed: () {},
                    ),
                    IconButton(
                      icon: const Icon(Icons.notifications, color: Colors.white),
                      onPressed: () {},
                    ),
                    IconButton(
                      icon: const Icon(Icons.person, color: Colors.white),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}