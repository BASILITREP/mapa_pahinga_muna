import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class MapboxService {
  final String accessToken = "pk.eyJ1IjoiYmFzaWwxLTIzIiwiYSI6ImNtZWFvNW43ZTA0ejQycHBtd3dkMHJ1bnkifQ.Y-IlM-vQAlaGr7pVQnug3Q";
  
  Future<List<dynamic>> searchPlaces(String query) async {
    if (query.isEmpty) return [];
    
    final String url = 
        'https://api.mapbox.com/geocoding/v5/mapbox.places/$query.json?access_token=$accessToken&country=ph&limit=5';
    
    final response = await http.get(Uri.parse(url));
    
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['features'];
    } else {
      throw Exception('Failed to search places: ${response.statusCode}');
    }
  }
}