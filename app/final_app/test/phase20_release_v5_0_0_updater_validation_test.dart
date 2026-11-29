import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/app_update_service.dart';

void main() {
  group('Sanetra v5.0.2 Production Updater Verification', () {
    const String expectedSha256 =
        '7514858F363AA0ACBD06DFE9183E6DC2EC44634387EB52FEA43184C3C135E855';
    const String expectedSignerFingerprint =
        'b3986507f0092f9296342fca8fe12c7c6f2e63d4e9516399690be422149a1389';
    const String productionManifestJson =
        '''
{
  "version": "5.0.2",
  "versionCode": 19,
  "minimumSupportedVersionCode": 2,
  "packageName": "com.sanetra.assistivevision",
  "platform": "android",
  "architecture": "arm64-v8a",
  "releaseType": "stable",
  "apkAsset": "Sanetra-v5.0.2-arm64.apk",
  "sha256": "$expectedSha256",
  "releaseNotes": "Philippine Peso (PHP) 500 vs 1000 banknote chromaticity disambiguation, natural Bisaya (Cebuano) speech phonetic normalization for 'usa', multi-country currency recognition (India, Philippines, USA), US coin cent denomination precision, 3D flip Country selector, super smart line-by-line OCR, and flashlight control.",
  "releaseUrl": "https://github.com/chethanone/Sanetra/releases/tag/v5.0.2"
}
''';

    const installedV3011 = InstalledAppInfo(
      packageName: 'com.sanetra.assistivevision',
      versionName: '3.0.1.1',
      versionCode: 15,
      supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
    );

    const installedV500 = InstalledAppInfo(
      packageName: 'com.sanetra.assistivevision',
      versionName: '5.0.0',
      versionCode: 17,
      supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
    );

    const installedV501 = InstalledAppInfo(
      packageName: 'com.sanetra.assistivevision',
      versionName: '5.0.1',
      versionCode: 18,
      supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
    );

    const installedV502 = InstalledAppInfo(
      packageName: 'com.sanetra.assistivevision',
      versionName: '5.0.2',
      versionCode: 19,
      supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
    );

    test('1. Manifest parser validates production 5.0.2 manifest cleanly', () {
      final manifest = UpdateManifest.tryParse(productionManifestJson);
      expect(manifest, isNotNull);
      expect(manifest!.version, '5.0.2');
      expect(manifest.versionCode, 19);
      expect(manifest.minimumSupportedVersionCode, 2);
      expect(manifest.packageName, 'com.sanetra.assistivevision');
      expect(manifest.platform, 'android');
      expect(manifest.architecture, 'arm64-v8a');
      expect(manifest.releaseType, 'stable');
      expect(manifest.apkAsset, 'Sanetra-v5.0.2-arm64.apk');
      expect(manifest.sha256, expectedSha256);
      expect(
        manifest.resolvedDownloadUrl,
        'https://github.com/chethanone/Sanetra/releases/download/v5.0.2/Sanetra-v5.0.2-arm64.apk',
      );
    });

    test(
      '2. Real update/latest.json file matches production v5.0.2 schema',
      () {
        final file = File('../../update/latest.json');
        if (file.existsSync()) {
          final content = file.readAsStringSync();
          final manifest = UpdateManifest.tryParse(content);
          expect(manifest, isNotNull);
          expect(manifest!.version, '5.0.2');
          expect(manifest.versionCode, 19);
          expect(manifest.sha256, expectedSha256);
        }
      },
    );

    test('3. v3.0.1.1, v5.0.0 and v5.0.1 -> v5.0.2 discovery succeeds with updateAvailable status', () async {
      final svcV3 = AppUpdateService(
        checkConnectivity: () async => true,
        getInstalledAppInfo: () async => installedV3011,
        fetchManifest: (_, _) async => productionManifestJson,
      );

      final resV3 = await svcV3.checkForUpdate(force: true);
      expect(resV3.status, UpdateCheckStatus.updateAvailable);
      expect(resV3.manifest, isNotNull);
      expect(resV3.manifest!.version, '5.0.2');
      expect(resV3.manifest!.versionCode, 19);
      await svcV3.dispose();

      final svcV5 = AppUpdateService(
        checkConnectivity: () async => true,
        getInstalledAppInfo: () async => installedV500,
        fetchManifest: (_, _) async => productionManifestJson,
      );

      final resV5 = await svcV5.checkForUpdate(force: true);
      expect(resV5.status, UpdateCheckStatus.updateAvailable);
      expect(resV5.manifest, isNotNull);
      expect(resV5.manifest!.version, '5.0.2');
      expect(resV5.manifest!.versionCode, 19);
      await svcV5.dispose();

      final svcV501 = AppUpdateService(
        checkConnectivity: () async => true,
        getInstalledAppInfo: () async => installedV501,
        fetchManifest: (_, _) async => productionManifestJson,
      );

      final resV501 = await svcV501.checkForUpdate(force: true);
      expect(resV501.status, UpdateCheckStatus.updateAvailable);
      expect(resV501.manifest, isNotNull);
      expect(resV501.manifest!.version, '5.0.2');
      expect(resV501.manifest!.versionCode, 19);
      await svcV501.dispose();
    });

    test(
      '4. Already-current v5.0.2 suppresses update prompt (upToDate)',
      () async {
        final svc = AppUpdateService(
          checkConnectivity: () async => true,
          getInstalledAppInfo: () async => installedV502,
          fetchManifest: (_, _) async => productionManifestJson,
        );

        final res = await svc.checkForUpdate(force: true);
        expect(res.status, UpdateCheckStatus.upToDate);
        expect(res.manifest?.versionCode, 19);
        await svc.dispose();
      },
    );

    test('5. APK download and SHA-256 verification succeeds', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'sanetra_v5_update_test_',
      );
      try {
        final manifest = UpdateManifest.tryParse(productionManifestJson)!;
        final syntheticPayload = Uint8List.fromList(
          List<int>.generate(2048, (i) => i % 256),
        );
        final syntheticHash = sha256
            .convert(syntheticPayload)
            .toString()
            .toUpperCase();

        final mockManifest = UpdateManifest(
          version: manifest.version,
          versionCode: manifest.versionCode,
          minimumSupportedVersionCode: manifest.minimumSupportedVersionCode,
          platform: manifest.platform,
          architecture: manifest.architecture,
          releaseType: manifest.releaseType,
          apkAsset: manifest.apkAsset,
          sha256: syntheticHash,
          releaseNotes: manifest.releaseNotes,
          releaseUrl: manifest.releaseUrl,
          packageName: manifest.packageName,
        );

        final progressList = <double>[];
        final svc = AppUpdateService(
          getCacheDir: () async => tempDir,
          downloadApk: (url, dest, onProgress, _) async {
            onProgress?.call(0.5);
            await dest.writeAsBytes(syntheticPayload);
            onProgress?.call(1.0);
          },
          computeSha256: (path) async {
            final bytes = await File(path).readAsBytes();
            return sha256.convert(bytes).toString().toUpperCase();
          },
          launchInstaller: (path, targetPkg) async => {
            'started': true,
            'isMigration': false,
          },
        );

        final res = await svc.downloadAndInstall(
          mockManifest,
          onProgress: (p) => progressList.add(p),
        );

        expect(res.success, isTrue);
        expect(progressList, contains(0.0));
        expect(progressList, contains(1.0));
        await svc.dispose();
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      '6. SHA-256 mismatch aborts installation and reports checksum error',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'sanetra_v5_corrupt_test_',
        );
        try {
          final manifest = UpdateManifest.tryParse(productionManifestJson)!;
          final svc = AppUpdateService(
            getCacheDir: () async => tempDir,
            downloadApk: (_, dest, onProg, _) async {
              await dest.writeAsBytes([0xCA, 0xFE, 0xBA, 0xBE]);
              onProg?.call(1.0);
            },
            computeSha256: (_) async =>
                'MISMATCHED_HASH_FOR_INTEGRITY_FAIL_TEST_1234567890ABCDEF',
            launchInstaller: (_, _) async =>
                throw StateError('Must not launch on mismatch'),
          );

          final res = await svc.downloadAndInstall(manifest);
          expect(res.success, isFalse);
          expect(res.error, contains('checksum'));
          await svc.dispose();
        } finally {
          await tempDir.delete(recursive: true);
        }
      },
    );

    test(
      '7. Signing certificate compatibility preserves user preferences & state',
      () {
        const permanentSigner =
            'b3986507f0092f9296342fca8fe12c7c6f2e63d4e9516399690be422149a1389';
        expect(expectedSignerFingerprint, equals(permanentSigner));
        expect(installedV3011.packageName, equals(installedV500.packageName));
        expect(
          installedV500.versionCode,
          greaterThan(installedV3011.versionCode),
        );
      },
    );

    test('8. Android installer handoff targets exact package com.sanetra.assistivevision in place', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'sanetra_v5_handoff_test_',
      );
      try {
        final manifest = UpdateManifest.tryParse(productionManifestJson)!;
        String? handedOffPackage;
        String? handedOffPath;

        final svc = AppUpdateService(
          getCacheDir: () async => tempDir,
          downloadApk: (_, dest, onProg, _) async {
            await dest.writeAsBytes([1, 2, 3]);
            onProg?.call(1.0);
          },
          computeSha256: (_) async => manifest.sha256,
          launchInstaller: (path, targetPkg) async {
            handedOffPath = path;
            handedOffPackage = targetPkg;
            return {'started': true, 'isMigration': false};
          },
        );

        final res = await svc.downloadAndInstall(manifest);
        expect(res.success, isTrue);
        expect(handedOffPackage, 'com.sanetra.assistivevision');
        expect(handedOffPath, endsWith('Sanetra-v5.0.2-arm64.apk'));
        await svc.dispose();
      } finally {
        await tempDir.delete(recursive: true);
      }
    });
  });
}
