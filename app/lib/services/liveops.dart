import 'dart:convert';
import 'dart:io';

import 'package:ol1n_liveops/ol1n_liveops.dart';
import 'package:path_provider/path_provider.dart';

/// Kept equal to `version` in pubspec.yaml (checked by a test).
const kAppVersion = '0.2.0';

/// Numeric App Store id (`apple_id` in StoreMetrics `apps.yaml`).
const kAppStoreId = '6841283545';

/// The app's main action (`core_action`): a mutant hatched.
const kCoreAction = 'mutant_hatched';

/// Review prompt rules shared by all ol1n apps. Mutant is a kids app: no
/// automatic prompt, nothing measured, the store page only from the parent
/// zone.
Future<void> initLiveOps() async {
  try {
    await Ol1nLiveOps.init(
      LiveOpsConfig(
        app: 'mutant',
        appVersion: kAppVersion,
        appStoreId: kAppStoreId,
        store: await FileLiveOpsStore.open(),
        kids: true,
      ),
    );
  } catch (_) {
    // LiveOps is optional; the game runs without it.
  }
}

/// LiveOps values as one small JSON file in the app documents directory.
class FileLiveOpsStore implements LiveOpsStore {
  FileLiveOpsStore(this._file, this._values);

  static Future<FileLiveOpsStore> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/liveops.json');
    var values = <String, String>{};
    try {
      if (await file.exists()) {
        values = (jsonDecode(await file.readAsString()) as Map).map(
          (k, v) => MapEntry('$k', '$v'),
        );
      }
    } catch (_) {
      // Unreadable state only resets the review counters.
    }
    return FileLiveOpsStore(file, values);
  }

  final File _file;
  final Map<String, String> _values;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
    await _save();
  }

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
    await _save();
  }

  Future<void> _save() => _file.writeAsString(jsonEncode(_values));
}
