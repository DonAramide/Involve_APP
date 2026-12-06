class UomException implements Exception {
  final String message;
  final String code;
  final int? statusCode;

  const UomException(this.message, {this.code = 'UOM_ERROR', this.statusCode});

  @override
  String toString() => message;
}

class UomOfflineMutationException extends UomException {
  const UomOfflineMutationException()
      : super(
          'You are offline. Unit settings can be viewed from cache but cannot be changed until you reconnect.',
          code: 'UOM_OFFLINE_MUTATION',
        );
}

class UomPersistenceUnavailableException extends UomException {
  const UomPersistenceUnavailableException([
    String message =
        'Unit settings service is temporarily unavailable. Please try again shortly.',
  ]) : super(message, code: 'UOM_PERSISTENCE_UNAVAILABLE', statusCode: 503);
}

class UomForbiddenException extends UomException {
  const UomForbiddenException([
    String message = 'You do not have permission to manage units of measurement.',
  ]) : super(message, code: 'UOM_FORBIDDEN', statusCode: 403);
}

class UomCacheEmptyException extends UomException {
  const UomCacheEmptyException()
      : super(
          'No cached unit catalog is available offline. Connect to the internet to load settings.',
          code: 'UOM_CACHE_EMPTY',
        );
}
