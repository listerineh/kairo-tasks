import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/exceptions.dart';
import '../errors/failures.dart';
import 'reachability.dart';

/// How long a request may take before it counts as unreachable.
const remoteTimeout = Duration(seconds: 15);

/// Runs one Supabase call and maps what can go wrong to two exceptions:
/// [NetworkException] when the server was never reached (offline, lie-fi,
/// timeout) and [ServerException] when it answered with an error. Reports
/// the outcome to [Reachability].
Future<T> guardRemote<T>(
  Future<T> Function() run, {
  Duration timeout = remoteTimeout,
}) async {
  try {
    final result = await run().timeout(timeout);
    Reachability.instance.reportReached();
    return result;
  } on Failure {
    // A domain answer thrown on purpose (e.g. username taken): the server
    // was reached.
    Reachability.instance.reportReached();
    rethrow;
  } on ServerException {
    // Already mapped by a nested guard.
    Reachability.instance.reportReached();
    rethrow;
  } on NetworkException {
    Reachability.instance.reportUnreachable();
    rethrow;
  } on PostgrestException catch (e) {
    Reachability.instance.reportReached();
    throw ServerException(message: e.message, code: e.code);
  } on AuthRetryableFetchException catch (e) {
    Reachability.instance.reportUnreachable();
    throw NetworkException(message: e.message);
  } on StorageException catch (e) {
    Reachability.instance.reportReached();
    throw ServerException(message: e.message);
  } on FunctionException catch (e) {
    Reachability.instance.reportReached();
    throw ServerException(message: '${e.status}: ${e.reasonPhrase}');
  } on AuthException catch (e) {
    Reachability.instance.reportReached();
    throw ServerException(message: e.message);
  } on TimeoutException {
    Reachability.instance.reportUnreachable();
    throw const NetworkException(message: 'Timed out');
  } on SocketException catch (e) {
    Reachability.instance.reportUnreachable();
    throw NetworkException(message: e.message);
  } on Exception catch (e) {
    // HTTP client errors (`ClientException`, handshake): never reached.
    Reachability.instance.reportUnreachable();
    throw NetworkException(message: e.toString());
  }
}
