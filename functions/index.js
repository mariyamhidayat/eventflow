const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('crypto');

admin.initializeApp();

const OTP_EXPIRY_MS = 5 * 60 * 1000;
const MAX_ATTEMPTS = 5;

function normalizeEmail(email) {
  return String(email).trim().toLowerCase();
}

function emailDocId(email) {
  return crypto.createHash('sha256').update(normalizeEmail(email)).digest('hex');
}

function generateOtp() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

function hashOtp(email, otp) {
  return crypto
    .createHash('sha256')
    .update(`${normalizeEmail(email)}:${String(otp).trim()}`)
    .digest('hex');
}

async function queueOtpEmail(email, otp) {
  await admin.firestore().collection('mail').add({
    to: email,
    message: {
      subject: 'EventFlow Password Reset Code',
      text: `Your EventFlow verification code is ${otp}. It expires in 5 minutes.`,
      html: `<p>Your EventFlow verification code is <strong>${otp}</strong>.</p><p>It expires in 5 minutes.</p>`,
    },
  });
}

async function validateOtpDocument(normalized, otp) {
  const ref = admin
    .firestore()
    .collection('password_reset_otps')
    .doc(emailDocId(normalized));
  const snap = await ref.get();

  if (!snap.exists) {
    throw new functions.https.HttpsError(
      'not-found',
      'Verification code expired. Request a new code.',
    );
  }

  const doc = snap.data();
  if ((doc.attempts || 0) >= MAX_ATTEMPTS) {
    throw new functions.https.HttpsError(
      'resource-exhausted',
      'Too many attempts. Request a new code.',
    );
  }

  if (doc.expiresAt.toDate() < new Date()) {
    await ref.delete();
    throw new functions.https.HttpsError(
      'deadline-exceeded',
      'Verification code expired. Request a new code.',
    );
  }

  if (doc.otpHash !== hashOtp(normalized, otp)) {
    await ref.update({
      attempts: admin.firestore.FieldValue.increment(1),
    });
    throw new functions.https.HttpsError(
      'permission-denied',
      'Invalid verification code.',
    );
  }

  return ref;
}

exports.requestPasswordResetOtp = functions.https.onCall(async (data) => {
  const email = data && data.email;
  if (!email || typeof email !== 'string') {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Email is required.',
    );
  }

  const normalized = normalizeEmail(email);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalized)) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'The email address is not valid.',
    );
  }

  try {
    await admin.auth().getUserByEmail(normalized);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      throw new functions.https.HttpsError(
        'not-found',
        'No account found for this email.',
      );
    }
    throw new functions.https.HttpsError(
      'internal',
      'Could not verify email. Please try again.',
    );
  }

  const otp = generateOtp();
  const ref = admin
    .firestore()
    .collection('password_reset_otps')
    .doc(emailDocId(normalized));

  await ref.set({
    otpHash: hashOtp(normalized, otp),
    expiresAt: admin.firestore.Timestamp.fromDate(
      new Date(Date.now() + OTP_EXPIRY_MS),
    ),
    attempts: 0,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  try {
    await queueOtpEmail(normalized, otp);
  } catch (error) {
    functions.logger.error('Failed to queue OTP email', error);
  }

  return { success: true };
});

exports.verifyPasswordResetOtp = functions.https.onCall(async (data) => {
  const email = data && data.email;
  const otp = data && data.otp;

  if (!email || typeof email !== 'string') {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Email is required.',
    );
  }
  if (!otp || String(otp).trim().length !== 6) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Enter the 6-digit verification code.',
    );
  }

  await validateOtpDocument(normalizeEmail(email), otp);
  return { success: true };
});

exports.resetPasswordWithOtp = functions.https.onCall(async (data) => {
  const email = data && data.email;
  const otp = data && data.otp;
  const newPassword = data && data.newPassword;

  if (!email || typeof email !== 'string') {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Email is required.',
    );
  }
  if (!otp || String(otp).trim().length !== 6) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Enter the 6-digit verification code.',
    );
  }
  if (!newPassword || String(newPassword).length < 8) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Password must be at least 8 characters long.',
    );
  }

  const normalized = normalizeEmail(email);
  const ref = await validateOtpDocument(normalized, otp);

  const user = await admin.auth().getUserByEmail(normalized);
  await admin.auth().updateUser(user.uid, {
    password: String(newPassword),
  });
  await ref.delete();

  return { success: true };
});
