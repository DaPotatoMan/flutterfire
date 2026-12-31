// Copyright 2027, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_auth_web/src/utils/web_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_js_sdk.dart';

void main() {
  // The credential the Auth JS SDK reads from a failed sign-in.
  late JSObject errorCredential;

  setUp(() {
    errorCredential = JSObject();
    errorCredential['providerId'] = 'apple.com'.toJS;
    errorCredential['signInMethod'] = 'apple.com'.toJS;
    errorCredential['idToken'] = 'used-id-token'.toJS;
    errorCredential['pendingToken'] = 'pending-token'.toJS;

    // `new OAuthProvider(id).credential(options)` returns its options, so a
    // credential that is built from Dart fields can be told apart.
    final provider = JSObject();
    provider['credential'] = ((JSObject options) => options).toJS;
    final oauthProvider = jsConstructor(provider);
    oauthProvider['credentialFromError'] = ((JSAny _) => errorCredential).toJS;

    final firebaseAuth = JSObject();
    firebaseAuth['OAuthProvider'] = oauthProvider;
    globalContext['firebase_auth'] = firebaseAuth;
  });

  test('hands back the web credential of a FirebaseAuthException', () {
    final exception = getFirebaseAuthException(
      jsError(
        'Firebase: Error (auth/credential-already-in-use).',
        code: 'auth/credential-already-in-use',
      ),
    );

    final credential = exception.credential!;
    expect(credential.providerId, 'apple.com');

    // The Dart credential has no pending token. Only the web credential that
    // came with the error can finish the sign-in.
    final webCredential = convertPlatformCredential(credential)! as JSObject;
    expect(webCredential.strictEquals(errorCredential).toDart, isTrue);
    expect(
      webCredential.getProperty<JSString>('pendingToken'.toJS).toDart,
      'pending-token',
    );
  });

  test('builds a web credential from any other OAuthCredential', () {
    final credential = OAuthProvider(
      'apple.com',
    ).credential(idToken: 'fresh-id-token', rawNonce: 'raw-nonce');

    final webCredential = convertPlatformCredential(credential)! as JSObject;
    expect(webCredential.strictEquals(errorCredential).toDart, isFalse);
    expect(
      webCredential.getProperty<JSString>('idToken'.toJS).toDart,
      'fresh-id-token',
    );
    expect(
      webCredential.getProperty<JSString>('rawNonce'.toJS).toDart,
      'raw-nonce',
    );
  });
}
