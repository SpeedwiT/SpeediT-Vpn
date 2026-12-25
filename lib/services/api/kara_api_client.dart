import 'dart:convert';
import 'package:http/http.dart' as http;

/// An error the server reported. [message] is already in Persian so the UI can
/// show it to the user verbatim.
class KaraApiException implements Exception {
  final int status;
  final String code;
  final String message;
  const KaraApiException(this.status, this.code, this.message);

  @override
  String toString() => 'KaraApiException($status, $code): $message';
}

class KaraApiClient {
  final String baseUrl;
  String? token;
  String? adminToken;

  KaraApiClient({required this.baseUrl});

  /// Checks that [url] really is a KARA server. Used by the first-run screen, so a typo in the
  /// address is caught before the customer tries to sign in.
  ///
  /// It talks to [url] directly (not to [baseUrl]) because this runs before the address is saved.
  static Future<bool> checkServer(String url) async {
    var target = url.trim();
    while (target.endsWith('/')) {
      target = target.substring(0, target.length - 1);
    }
    if (target.isEmpty) return false;
    final res = await http
        .get(Uri.parse('$target/healthz'))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode < 200 || res.statusCode >= 300) return false;
    final body = jsonDecode(res.body);
    return body is Map && body['ok'] == true;
  }

  /// Turns a non-2xx response into a [KaraApiException] carrying the server's
  /// Persian message, so callers never have to inspect the raw body.
  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> body;
    try {
      final decoded = jsonDecode(res.body);
      body = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      body = <String, dynamic>{};
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final detail = body['detail'];
    if (detail is Map) {
      throw KaraApiException(
        res.statusCode,
        '${detail['code'] ?? 'error'}',
        '${detail['message'] ?? 'خطایی رخ داد.'}',
      );
    }
    if (detail is String && detail.isNotEmpty) {
      throw KaraApiException(res.statusCode, 'error', detail);
    }
    throw KaraApiException(res.statusCode, 'error', 'خطایی رخ داد. (${res.statusCode})');
  }

  Future<Map<String, dynamic>> loginWithPhone(String phone) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/phone'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phone': phone}),
    );
    return _decode(res);
  }

  Future<Map<String, dynamic>> verifyOtp(String phone, String code) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phone': phone, 'code': code}),
    );
    final data = _decode(res);
    if (data['token'] != null) {
      token = data['token'];
    }
    return data;
  }

  /// The newest published build of the app, and whether the running one is behind it.
  Future<Map<String, dynamic>> checkAppVersion() async {
    final res = await http.get(Uri.parse('$baseUrl/api/app/version'));
    return _decode(res);
  }

  /// Continue as a guest, without an account. The pass opens only the public parts
  /// of the app; the server still refuses the requests that need a signed-in user.
  Future<Map<String, dynamic>> loginAsGuest() async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/guest'),
      headers: {'Content-Type': 'application/json'},
      body: '{}',
    );
    final data = _decode(res);
    return data;
  }

  /// Sign in with Google. [idToken] is the verified id-token issued by Google;
  /// the server reads the `sub`/`email` claims from it and links the account.
  Future<Map<String, dynamic>> loginWithGoogle({
    required String idToken,
    String? subject,
    String? email,
    String? name,
    String? photoUrl,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/google'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_token': idToken,
        if (subject != null && subject.isNotEmpty) 'sub': subject,
        if (email != null && email.isNotEmpty) 'email': email,
        if (name != null && name.isNotEmpty) 'name': name,
        if (photoUrl != null && photoUrl.isNotEmpty) 'photo': photoUrl,
      }),
    );
    final data = _decode(res);
    final issued = data['token'];
    if (issued is String && issued.isNotEmpty) token = issued;
    return data;
  }

  /// Sign in with an email address and a password.
  Future<Map<String, dynamic>> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/email/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    final data = _decode(res);
    final issued = data['token'];
    if (issued is String && issued.isNotEmpty) token = issued;
    return data;
  }

  /// Create an account with an email address and a password.
  Future<Map<String, dynamic>> registerWithEmail({
    required String email,
    required String password,
    String? name,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/email/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        if (name != null && name.isNotEmpty) 'name': name,
      }),
    );
    final data = _decode(res);
    final issued = data['token'];
    if (issued is String && issued.isNotEmpty) token = issued;
    return data;
  }

  /// Change the password of an email account.
  Future<Map<String, dynamic>> changeEmailPassword({
    required String email,
    required String currentPassword,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/email/password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'current_password': currentPassword,
        'password': password,
      }),
    );
    return _decode(res);
  }

  /// End the session on the server (best effort — the local token is cleared
  /// by the caller either way).
  Future<void> logout() async {
    try {
      await _post('/api/auth/logout', const {});
    } catch (_) {
      // Offline logout must still succeed locally.
    }
  }

  Map<String, String> _headersFor(String path) {
    final useAdmin = path.startsWith('/api/admin/') &&
        !path.startsWith('/api/admin/login') &&
        adminToken != null &&
        adminToken!.isNotEmpty;
    final bearer = useAdmin ? adminToken : token;
    return {
      'Content-Type': 'application/json',
      if (bearer != null && bearer.isNotEmpty) 'Authorization': 'Bearer $bearer',
    };
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final res = await http.get(uri, headers: _headersFor(path));
    return _decode(res);
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final res = await http.post(
      Uri.parse('$baseUrl$path'),
      headers: _headersFor(path),
      body: jsonEncode(body),
    );
    return _decode(res);
  }

  Future<Map<String, dynamic>> _postMultipart(String path, Map<String, String> fields, List<Map<String, dynamic>> files) async {
    final bearer = path.startsWith('/api/admin/') && (adminToken?.isNotEmpty ?? false) ? adminToken : token;
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    if (bearer != null && bearer.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $bearer';
    }
    fields.forEach((k, v) => req.fields[k] = v);
    for (final f in files) {
      // MultipartFile.fromPath signature is (field, filePath)
      req.files.add(await http.MultipartFile.fromPath(f['field'] as String, f['path'] as String));
    }
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    return _decode(res);
  }

  /// Public wrappers so screens can reach endpoints that have no dedicated
  /// helper yet (admin audit log, admin logout, …).
  Future<Map<String, dynamic>> get(String path, [Map<String, String>? query]) => _get(path, query);

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic> body = const {}]) =>
      _post(path, body);

  // ------------------------------------------------------------------ account

  Future<Map<String, dynamic>> getDashboard() async => _get('/api/account/dashboard');

  Future<Map<String, dynamic>> getProfile() async => _get('/api/account/profile');

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async =>
      _post('/api/account/profile', data);

  /// In-app notification feed (payment receipts, ticket replies, ad approvals…).
  Future<List<Map<String, dynamic>>> getNotifications() async {
    final data = await _get('/api/account/notifications');
    final items = data['items'];
    if (items is List) {
      return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return const [];
  }

  /// Mark one notification as read.
  Future<void> markNotificationRead(int notificationId) async {
    await _post('/api/account/notifications/$notificationId/read', const {});
  }

  // ------------------------------------------------------------------ vpn

  Future<Map<String, dynamic>> getVpnPlans() async => _get('/api/vpn/plans');

  Future<Map<String, dynamic>> getVpnSubscription() async => _get('/api/vpn/subscription');

  /// Buy a plan with the wallet balance. The server delivers the panel account
  /// in the same request, so the config is ready the moment this returns.
  Future<Map<String, dynamic>> buyVpnPlan(int planId, {String? username}) async =>
      _post('/api/vpn/buy', {
        'plan_id': planId,
        if (username != null && username.isNotEmpty) 'username': username,
      });

  Future<Map<String, dynamic>> renewVpnPlan(int planId, {int? serviceId}) async =>
      _post('/api/vpn/renew', {
        'plan_id': planId,
        if (serviceId != null) 'service_id': serviceId,
      });

  // ------------------------------------------------------------------ wallet

  Future<Map<String, dynamic>> getWallet() async => _get('/api/wallet');

  Future<Map<String, dynamic>> getTransactions({int page = 1, int limit = 30}) async =>
      _get('/api/wallet/transactions', {'page': '$page', 'limit': '$limit'});

  Future<Map<String, dynamic>> chargeWallet(String gateway, int amount) async =>
      _post('/api/wallet/charge', {'gateway': gateway, 'amount': amount});

  /// Returns a redirect URL for the online gateways (zarinpal / cubipal / crypto).
  Future<Map<String, dynamic>> createPaymentIntent(String gateway, int amount) async =>
      _post('/api/wallet/payment-intent', {'gateway': gateway, 'amount': amount});

  /// Card-to-card: uploads the receipt image and the payer reference.
  Future<Map<String, dynamic>> submitCardReceipt({
    required int amount,
    required String receiptPath,
    String? note,
    String? cardNumber,
  }) async =>
      _postMultipart('/api/wallet/card-receipt', {
        'amount': '$amount',
        if (note != null && note.isNotEmpty) 'note': note,
        if (cardNumber != null && cardNumber.isNotEmpty) 'card_number': cardNumber,
      }, [
        {'path': receiptPath, 'field': 'receipt'}
      ]);

  /// Crypto (NowPayments): creates a payment request and returns the address + amount.
  Future<Map<String, dynamic>> createCryptoPayment(int amount, String currency) async =>
      _post('/api/wallet/crypto-payment', {'amount': amount, 'currency': currency});

  // ------------------------------------------------------------------ classifieds

  Future<Map<String, dynamic>> getClassifieds({String? category, String? query, String? city, String? neighborhood}) async =>
      _get('/api/classifieds', {
        if (category != null && category.isNotEmpty) 'category': category,
        if (query != null && query.isNotEmpty) 'q': query,
        if (city != null && city.isNotEmpty) 'city': city,
        if (neighborhood != null && neighborhood.isNotEmpty) 'neighborhood': neighborhood,
      });

  Future<Map<String, dynamic>> getClassifiedCategories() async => _get('/api/classifieds/categories');

  Future<Map<String, dynamic>> getClassifiedCities() async => _get('/api/classifieds/locations');

  Future<Map<String, dynamic>> getClassified(int id) async => _get('/api/classifieds/$id');

  Future<Map<String, dynamic>> createClassified(Map<String, dynamic> data) async =>
      _post('/api/classifieds', data);

  Future<Map<String, dynamic>> createClassifiedPhotos(int adId, List<String> paths) async =>
      _postMultipart('/api/classifieds/$adId/photos', const {}, paths
          .map((p) => <String, dynamic>{'path': p, 'field': 'photos'}).toList());

  Future<Map<String, dynamic>> favoriteClassified(int id, bool favorite) async =>
      _post('/api/classifieds/$id/favorite', {'favorite': favorite});

  // ------------------------------------------------------------------ stay

  Future<Map<String, dynamic>> getHotels({String? city, String? checkIn, String? checkOut, int? guests}) async =>
      _get('/api/hotels', {
        if (city != null && city.isNotEmpty) 'city': city,
        if (checkIn != null && checkIn.isNotEmpty) 'check_in': checkIn,
        if (checkOut != null && checkOut.isNotEmpty) 'check_out': checkOut,
        if (guests != null) 'guests': '$guests',
      });

  Future<Map<String, dynamic>> getHotel(int id) async => _get('/api/hotels/$id');

  Future<Map<String, dynamic>> bookHotel(Map<String, dynamic> data) async =>
      _post('/api/hotels/book', data);

  Future<Map<String, dynamic>> getBookings() async => _get('/api/hotels/bookings');

  // ------------------------------------------------------------------ rates

  Future<Map<String, dynamic>> getExchangeRates() async => _get('/api/rates');

  // ------------------------------------------------------------------ ai chat

  Future<Map<String, dynamic>> sendAiMessage(String message, List<Map<String, String>> history) async =>
      _post('/api/ai/chat', {'message': message, 'history': history});

  // ------------------------------------------------------------------ tickets

  Future<Map<String, dynamic>> getTickets({String? status}) async =>
      _get('/api/tickets', {if (status != null && status.isNotEmpty) 'status': status});

  Future<Map<String, dynamic>> getTicket(int id) async => _get('/api/tickets/$id');

  Future<Map<String, dynamic>> createTicket(String subject, String message, {String? category}) async =>
      _post('/api/tickets', {'subject': subject, 'message': message, if (category != null) 'category': category});

  Future<Map<String, dynamic>> replyTicket(int id, String message, {bool admin = false}) async =>
      _post('/api/tickets/$id/reply', {'message': message, 'admin': admin});

  // ------------------------------------------------------------------ admin

  /// Sign in to the admin panel. The owner key is the second factor; it is
  /// required on the first setup and on any device that is not trusted.
  Future<Map<String, dynamic>> adminLogin(
    String username,
    String password, {
    String? ownerKey,
    bool trustDevice = false,
    String? deviceId,
  }) =>
      _post('/api/admin/login', {
        'username': username,
        'password': password,
        if (ownerKey != null && ownerKey.isNotEmpty) 'owner_key': ownerKey,
        'trust_device': trustDevice,
        if (deviceId != null && deviceId.isNotEmpty) 'device_id': deviceId,
      });

  /// Revoke the session behind the current token.
  Future<Map<String, dynamic>> adminLogout() => _post('/api/admin/logout', const {});

  /// The admin's live sessions (device, ip, expiry).
  Future<Map<String, dynamic>> adminSessions() => _get('/api/admin/sessions');

  /// Change the panel password. Every other session is revoked afterwards.
  Future<Map<String, dynamic>> adminChangePassword(String newPassword, {String? currentPassword}) =>
      _post('/api/admin/password', {
        'password': newPassword,
        if (currentPassword != null && currentPassword.isNotEmpty) 'current_password': currentPassword,
      });

  Future<Map<String, dynamic>> adminStats() async => _get('/api/admin/stats');

  Future<Map<String, dynamic>> adminUsers({int page = 1, String? query}) async =>
      _get('/api/admin/users', {'page': '$page', if (query != null && query.isNotEmpty) 'q': query});

  Future<Map<String, dynamic>> adminSetUserStatus(int id, bool active) async =>
      _post('/api/admin/users/$id/status', {'active': active});

  Future<Map<String, dynamic>> adminPlans() async => _get('/api/admin/vpn/plans');

  Future<Map<String, dynamic>> adminSavePlan(Map<String, dynamic> plan) async =>
      _post('/api/admin/vpn/plans', plan);

  Future<Map<String, dynamic>> adminDeletePlan(int id) async =>
      _post('/api/admin/vpn/plans/$id/delete', const {});

  Future<Map<String, dynamic>> adminTickets({String? status}) async =>
      _get('/api/admin/tickets', {if (status != null && status.isNotEmpty) 'status': status});

  Future<Map<String, dynamic>> adminReplyTicket(int id, String message) async =>
      _post('/api/admin/tickets/$id/reply', {'message': message});

  Future<Map<String, dynamic>> adminAds({String? status}) async =>
      _get('/api/admin/classifieds', {if (status != null && status.isNotEmpty) 'status': status});

  Future<Map<String, dynamic>> adminModerateAd(int id, String action) async =>
      _post('/api/admin/classifieds/$id/moderate', {'action': action});

  Future<Map<String, dynamic>> adminPayments({String? status}) async =>
      _get('/api/admin/payments', {if (status != null && status.isNotEmpty) 'status': status});

  Future<Map<String, dynamic>> adminConfirmPayment(int id) async =>
      _post('/api/admin/payments/$id/confirm', const {});

  Future<Map<String, dynamic>> adminRejectPayment(int id) async =>
      _post('/api/admin/payments/$id/reject', const {});

  Future<Map<String, dynamic>> adminBookings() async => _get('/api/admin/bookings');

  Future<Map<String, dynamic>> adminSettings() async => _get('/api/admin/settings');

  Future<Map<String, dynamic>> adminSaveSettings(Map<String, dynamic> data) async =>
      _post('/api/admin/settings', data);

  Future<Map<String, dynamic>> adminServers() async => _get('/api/admin/servers');

  Future<Map<String, dynamic>> adminHealth() async => _get('/api/admin/health');

  Future<Map<String, dynamic>> adminBackup() async => _get('/api/admin/backup');

  Future<Map<String, dynamic>> adminVersions() async => _get('/api/admin/versions');

  Future<Map<String, dynamic>> adminSmsLog() async => _get('/api/admin/sms/log');

  Future<Map<String, dynamic>> adminSmsSend(String phone, String message) async =>
      _post('/api/admin/sms/send', {'phone': phone, 'message': message});

  // ------------------------------------------------------------------ license

  /// The bot's license: active / expired, the expiry date, the remaining days and the
  /// seller's contact details (so the customer can buy a new license).
  Future<Map<String, dynamic>> getLicense() async => _get('/api/license/status');

  /// Enter a license code and activate it from inside the app.
  Future<Map<String, dynamic>> activateLicense(String code) async =>
      _post('/api/license/activate', {'code': code});

  /// Ask the seller's license server whether the license is still valid (refreshes the state).
  Future<Map<String, dynamic>> checkLicense() async => _post('/api/license/check', const {});

  // ------------------------------------------------------------------ own shop

  /// The customer's own shop: the categories and the products they added themselves.
  Future<Map<String, dynamic>> getShopCategories() async => _get('/api/shop/categories');

  Future<Map<String, dynamic>> getShopProducts(int categoryId) async =>
      _get('/api/shop/products', {'category_id': '$categoryId'});

  Future<Map<String, dynamic>> getShopProduct(int id) async => _get('/api/shop/products/$id');

  /// Buy one of the customer's own products with the wallet balance.
  Future<Map<String, dynamic>> buyShopProduct(int productId, {String? customerInput, String? code}) async =>
      _post('/api/shop/buy', {
        'product_id': productId,
        if (customerInput != null && customerInput.isNotEmpty) 'customer_input': customerInput,
        if (code != null && code.isNotEmpty) 'code': code,
      });

  /// The virtual orders of the signed-in user.
  Future<Map<String, dynamic>> getMyShopOrders() async => _get('/api/shop/my-orders');

  // ------------------------------------------------------------------ admin shop

  /// Every product of the customer's own shop (admin side).
  Future<Map<String, dynamic>> adminShopProducts() async => _get('/api/admin/shop/products');

  /// Create or update one of the customer's own products.
  Future<Map<String, dynamic>> adminSaveShopProduct(Map<String, dynamic> product) async =>
      _post('/api/admin/shop/products', product);

  /// Create or update a category of the customer's own shop.
  Future<Map<String, dynamic>> adminSaveShopCategory(Map<String, dynamic> category) async =>
      _post('/api/admin/shop/categories', category);

  /// The orders waiting for delivery.
  Future<Map<String, dynamic>> adminShopOrders() async => _get('/api/admin/shop/orders');

  /// Deliver an order (the config, the account, the note…).
  Future<Map<String, dynamic>> adminDeliverShopOrder(int serviceId, String text) async =>
      _post('/api/admin/shop/orders/$serviceId/deliver', {'text': text});

  /// Reject an order: the buyer is refunded.
  Future<Map<String, dynamic>> adminRejectShopOrder(int serviceId, String reason) async =>
      _post('/api/admin/shop/orders/$serviceId/reject', {'reason': reason});
}
