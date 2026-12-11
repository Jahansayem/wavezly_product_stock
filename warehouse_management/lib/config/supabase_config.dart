import 'package:supabase_flutter/supabase_flutter.dart';

/// Self-hosted Supabase on the Halkhata VPS (api.halkhata.io).
class SupabaseConfig {
  static const String supabaseUrl = 'https://api.halkhata.io';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoiYW5vbiIsImlzcyI6InN1cGFiYXNlIiwiaWF0IjoxNzk3MDEwMTY5LCJleHAiOjIxMTIzNzAxNjl9.gfQXogt70WqGlGluEcKZLw1qEWcSMcIMkA_uwqv2hDk';

  static bool _isInitialized = false;

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
    _isInitialized = true;
  }

  static bool get isInitialized => _isInitialized;

  static SupabaseClient get client => Supabase.instance.client;
}
