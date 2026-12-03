/// GIPHY configuration. Replace the placeholder before running the app.
/// For production, move authenticated requests behind your own backend proxy.
class GiphyConfig {
  GiphyConfig._();

  static const String apiKey = 'EVteqbzZxojJ9MTTm0WE0yl23eGnQAyC';
  static const String baseUrl = 'https://api.giphy.com/v1/stickers';
  static const int defaultLimit = 25;
  static const String rating = 'g';
  static const Duration requestTimeout = Duration(seconds: 18);
  static const Duration searchDebounce = Duration(milliseconds: 450);
}
