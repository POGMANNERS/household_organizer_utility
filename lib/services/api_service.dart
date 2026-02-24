import 'dart:convert';

import 'package:house_management_app/models/utilities/utility_data.dart';
import 'package:http/http.dart' as http;

class ApiService 
{
  static const String baseURL = "http://192.168.0.100:8080/utilities/Electric";

  Future<List<UtilityData>> fetchData() async
  {
    final response = await http.get(Uri.parse(baseURL));
    print(response.statusCode);
    try {
      final response = await http.get(Uri.parse(baseURL));

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => UtilityData.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching data: $e');
    }
  }

}