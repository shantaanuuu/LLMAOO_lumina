import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final key = 'AIzaSyCbW89vG04VIFsNIIusF5pVi6kXc6xcb-o'; // User's key
  final endpoint = 'https://generativelanguage.googleapis.com/v1beta/models?key=$key';

  final response = await http.get(Uri.parse(endpoint));

  print(response.statusCode);
  print(response.body);
}
