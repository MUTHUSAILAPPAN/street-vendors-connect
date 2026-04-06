import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../shared/models/user_model.dart';

class PhoneAuthSession {
  const PhoneAuthSession({
    required this.phoneNumber,
    required this.verificationId,
    required this.resendToken,
  });

  final String phoneNumber;
  final String verificationId;
  final int? resendToken;
}

class PhoneAuthRequestResult {
  const PhoneAuthRequestResult({
    this.session,
    this.userCredential,
  });

  final PhoneAuthSession? session;
  final UserCredential? userCredential;

  bool get isAutoVerified => userCredential != null;
}

class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<PhoneAuthRequestResult> requestPhoneOtp({
    required String phoneNumber,
    required UserRole preferredRole,
    int? forceResendingToken,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final completer = Completer<PhoneAuthRequestResult>();

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: timeout,
      forceResendingToken: forceResendingToken,
      verificationCompleted: (credential) async {
        try {
          final userCredential = await _auth.signInWithCredential(credential);
          await _ensureUserDocument(
            userCredential.user,
            phoneNumber: phoneNumber,
            preferredRole: preferredRole,
          );
          if (!completer.isCompleted) {
            completer.complete(
              PhoneAuthRequestResult(userCredential: userCredential),
            );
          }
        } catch (error) {
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        }
      },
      verificationFailed: (FirebaseAuthException exception) {
        if (!completer.isCompleted) {
          completer.completeError(exception);
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!completer.isCompleted) {
          completer.complete(
            PhoneAuthRequestResult(
              session: PhoneAuthSession(
                phoneNumber: phoneNumber,
                verificationId: verificationId,
                resendToken: resendToken,
              ),
            ),
          );
        }
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        if (!completer.isCompleted) {
          completer.complete(
            PhoneAuthRequestResult(
              session: PhoneAuthSession(
                phoneNumber: phoneNumber,
                verificationId: verificationId,
                resendToken: forceResendingToken,
              ),
            ),
          );
        }
      },
    );

    return completer.future;
  }

  Future<UserCredential> verifyOtpCode({
    required String verificationId,
    required String smsCode,
    required String phoneNumber,
    required UserRole preferredRole,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );

    final userCredential = await _auth.signInWithCredential(credential);
    await _ensureUserDocument(
      userCredential.user,
      phoneNumber: phoneNumber,
      preferredRole: preferredRole,
    );
    return userCredential;
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  Future<void> _ensureUserDocument(
    User? user, {
    required String phoneNumber,
    required UserRole preferredRole,
  }) async {
    if (user == null) {
      return;
    }

    final docRef = _firestore.collection('users').doc(user.uid);
    final existing = await docRef.get();

    if (!existing.exists) {
      await docRef.set({
        'phone': phoneNumber,
        'displayName': preferredRole == UserRole.vendor ? 'Street Vendor' : 'New Resident',
        'role': preferredRole.value,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
        'profileCompleted': false,
      });
      return;
    }

    final data = existing.data();
    final role = data?['role'];

    await docRef.update({
      'phone': phoneNumber,
      if (role == null) 'role': preferredRole.value,
      'lastLoginAt': FieldValue.serverTimestamp(),
      if (existing.data()?['profileCompleted'] == null) 'profileCompleted': false,
    });
  }
}
