import 'dart:convert';
import 'package:house_management_app/models/subscription_data.dart';
import 'package:house_management_app/models/utilities/utility_data.dart';
import 'package:http/http.dart' as http;

class ServerInterface
{
  static const String mainUrl = "http://192.168.0.100:8080";

  static Future<List<UtilityData>> getAllUtilities() async
  {
    final response = await http.get(Uri.parse('$mainUrl/utilities'));

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = jsonDecode(response.body);
      final List<UtilityData> data = jsonList.map((json) => UtilityData.fromJson(json)).toList();

      return data;
    }
    else
      {
        throw Exception('Server loading error, code: ${response.statusCode}');
      }
  }

  static Future<List<SubscriptionData>> getAllSubscriptions() async
  {
    final response = await http.get(Uri.parse('$mainUrl/subscriptions'));

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = jsonDecode(response.body);
      final List<SubscriptionData> data = jsonList.map((json) => SubscriptionData.fromJson(json)).toList();

      return data;
    }
    else
    {
      throw Exception('Server loading error, code: ${response.statusCode}');
    }
  }

  static Future<UtilityData> sendNewUtility(UtilityData utility) async
  {
    final response = await http.post(
        Uri.parse('$mainUrl/utilities'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(utility.toJson()),
    );

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      return UtilityData.fromJson(json);
    }
    else
    {
      throw Exception('Failed to create utility, code: ${response.statusCode}');
    }
  }
}