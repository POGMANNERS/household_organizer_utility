/*import 'package:flutter/material.dart';
import 'package:house_management_app/models/utilities/utility_data.dart';
import 'package:house_management_app/services/api_service.dart';
import 'package:http/http.dart'; // Import to handle ClientException

class DatatestPage extends StatefulWidget {
  DatatestPage({super.key});

  @override
  State<DatatestPage> createState() => _DatatestPageState();
}

class _DatatestPageState extends State<DatatestPage> {
  late Future<List<UtilityData>>? futureData;

  @override
  void initState()
  {
    super.initState();
    futureData = ApiService().fetchData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Data from API')),
      body: FutureBuilder<List<UtilityData>>(
        future: futureData,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            String errorMessage;
            if (snapshot.error is ClientException) {
              errorMessage = 'Failed to fetch data. Please check your network connection.';
            } else {
              errorMessage = 'Error: ${snapshot.error}';
            }
            return Center(
              child: Text(
                errorMessage,
                style: TextStyle(color: Colors.red),
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(child: Text('No data available'));
          }

          final dataList = snapshot.data!;
          return ListView.builder(
            itemCount: dataList.length,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text(dataList[index].id),
                subtitle: Text('ID: ${dataList[index].provider}')
              );
            },
          );
        },
      ),
    );
  }
}
*/