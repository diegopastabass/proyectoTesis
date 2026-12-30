import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/nutrition/open_food_facts.dart';
import '../../core/strength/catalog.dart';
import '../../l10n/l10n.dart';
import '../repositories.dart';

/// Open Food Facts (datos ODbL) e instrucciones de free-exercise-db, por HTTP.
class HttpLookupRepository implements LookupRepository {
  HttpLookupRepository([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;

  static const _fields = 'code,product_name,product_name_es,generic_name,brands,nutriments,serving_quantity';
  static const _timeout = Duration(seconds: 8);

  /// La API pide identificar la app; en la web se usaba X-User-Agent porque el
  /// navegador no deja cambiar User-Agent.
  static const _userAgent = 'AsistenteDeportivo/0.1 (proyecto de titulo; iOS)';

  @override
  Future<OffDraft?> lookupBarcode(String code) async {
    final data = await _off(Uri.https(_offHost, '/api/v2/product/$code.json', {'fields': _fields}));
    final product = data['product'];
    if (data['status'] != 1 || product is! Map<String, dynamic>) return null;
    return mapOffProduct(code, product);
  }

  @override
  Future<List<OffDraft>> searchProducts(String query) async => mapOffSearch(await _off(Uri.https(_offHost, '/cgi/search.pl', {
        'search_terms': query,
        'search_simple': '1',
        'action': 'process',
        'json': '1',
        'page_size': '15',
        'fields': _fields,
      })));

  static const _offHost = 'world.openfoodfacts.org';

  Future<Map<String, dynamic>> _off(Uri uri) async {
    http.Response res;
    try {
      res = await _client.get(uri, headers: {'User-Agent': _userAgent}).timeout(_timeout);
    } on Exception {
      throw LookupException(l10n.common.offUnreachable);
    }
    // Bajo carga o al superar el límite (15 lecturas o 10 búsquedas por minuto), responde HTML.
    if (!(res.headers['content-type'] ?? '').contains('json')) {
      throw LookupException(l10n.common.offBusy);
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  @override
  Future<List<String>> exerciseInstructions(String exerciseId) async {
    final res = await _client.get(Uri.parse(exerciseSourceUrl(exerciseId))).timeout(_timeout);
    if (res.statusCode != 200) throw LookupException(l10n.common.serverError(res.statusCode));
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (data['instructions'] as List? ?? const []).cast<String>();
  }
}

class LookupException implements Exception {
  const LookupException(this.message);

  final String message;

  @override
  String toString() => message;
}
