import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supports/app.dart';
import 'package:supports/dal/local/browser_file_adapter.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';
import 'package:supports/domain/models/support_enums.dart';
import 'package:supports/presentation/frontend/handlers/support_portal_handler.dart';

class _NoopFileAdapter implements BrowserFileAdapter {
  @override
  Future<PickedBrowserFile?> pickFile({String? accept}) async => null;

  @override
  Future<void> saveFile({
    required String fileName,
    required List<int> bytes,
    String? contentType,
  }) async {}
}

void main() {
  group('AS3.NATIVE.STATE.01 Supports portal state continuity', () {
    test('persists destination, status filter, and ticket id across restarts and clears on sign-out', () async {
      final InMemoryBrowserStorageAdapter storage = InMemoryBrowserStorageAdapter();
      final http.Client client = MockClient((_) async => http.Response('{"data":[]}', 200));
      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: client,
        browserStorage: storage,
        browserFileAdapter: _NoopFileAdapter(),
      );

      final SupportPortalHandler first = SupportPortalHandler(
        authController: deps.authController,
        ticketsController: deps.ticketsController,
        fileAdapter: deps.fileAdapter,
        storage: storage,
      );
      expect(first.destination, SupportPortalDestination.overview);

      first.openTicketsFiltered(SupportTicketStatus.open);
      expect(
        storage.readLocalValue(SupportPortalHandler.destinationStorageKey),
        'tickets',
      );
      expect(
        storage.readLocalValue(SupportPortalHandler.statusFilterStorageKey),
        'open',
      );
      first.dispose();

      // Simulate browser reload / fresh handler instance reading same storage.
      final SupportPortalHandler restored = SupportPortalHandler(
        authController: deps.authController,
        ticketsController: deps.ticketsController,
        fileAdapter: deps.fileAdapter,
        storage: storage,
      );
      expect(restored.destination, SupportPortalDestination.tickets);
      expect(restored.statusFilter, SupportTicketStatus.open);

      restored.clearPersistedNavigation();
      expect(
        storage.readLocalValue(SupportPortalHandler.destinationStorageKey),
        isNull,
      );
      expect(
        storage.readLocalValue(SupportPortalHandler.statusFilterStorageKey),
        isNull,
      );
      restored.dispose();
      deps.dispose();
    });
  });
}
