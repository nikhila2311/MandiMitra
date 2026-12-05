import 'dart:async';
import 'dart:io';

import '../features/auth/auth_repository.dart';
import '../l10n/app_localizations.dart';

bool isNetworkError(Object e) {
  if (e is SocketException || e is TimeoutException) return true;
  final s = e.toString();
  return s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException') ||
      s.contains('Connection refused') ||
      s.contains('Network is unreachable') ||
      s.contains('AuthRetryableFetchException');
}

String friendlyError(AppLocalizations l, Object e) {
  if (e is SignInCancelled) return l.errSignInCancelled;
  if (isNetworkError(e)) return l.errNoInternet;
  return l.errGeneric;
}
