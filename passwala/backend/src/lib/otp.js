// The code and the limits of one mobile OTP. This file is the same in the
// customer and the vendor server.
//
// Test phones (UNLIMITED_PHONES in config/env.js) can get 100 OTPs a day, with
// no wait between them and no freeze after wrong codes. When an SMS key is set
// they always get a real code by SMS, also while OTP_TEST_MODE is on.
import crypto from 'crypto';
import { env } from '../config/env.js';
import { smsConfig } from '../services/whatsapp.js';
import { fail } from './http.js';

const RESEND_SECONDS = 60;
const MAX_PER_HOUR = 5;       // OTPs one phone can receive per hour
const MAX_ATTEMPTS = 3;       // wrong guesses before the phone is locked
const LOCK_MINUTES = 24 * 60; // one day
export const TEST_PHONE_PER_DAY = 100;

export const isTestPhone = (phone) => env.unlimitedPhones.includes(String(phone ?? '').replace(/\D/g, '').slice(-10));

/** The limits for the "issue an OTP" database function. */
export const otpIssueLimits = (phone) => (isTestPhone(phone)
  ? { p_resend_seconds: 0, p_max_per_hour: TEST_PHONE_PER_DAY }
  : { p_resend_seconds: RESEND_SECONDS, p_max_per_hour: MAX_PER_HOUR });

/** The limits for the "check an OTP" database function. */
export const otpCheckLimits = (phone) => (isTestPhone(phone)
  ? { p_max_attempts: 100000, p_lock_minutes: 0 }
  : { p_max_attempts: MAX_ATTEMPTS, p_lock_minutes: LOCK_MINUTES });

// OTPs sent to each test phone today (India time): SMS costs money.
const sentToday = new Map();
function countTestOtp(phone) {
  const day = new Date(Date.now() + 330 * 60_000).toISOString().slice(0, 10);
  const key = String(phone).slice(-10);
  const used = sentToday.get(key);
  const count = used?.day === day ? used.count : 0;
  if (count >= TEST_PHONE_PER_DAY) fail(429, `This number got ${TEST_PHONE_PER_DAY} OTPs today. Please try again tomorrow.`);
  sentToday.set(key, { day, count: count + 1 });
}

/** A new 6 digit code for [phone]: the fixed one in test mode, else a random one. */
export async function newOtpCode(phone) {
  const test = isTestPhone(phone);
  if (test) countTestOtp(phone);
  if (env.otpTestCode && !(test && await smsConfig())) return env.otpTestCode;
  return crypto.randomInt(100000, 1000000).toString();
}

/** Answers "could not send"; a test phone also sees why (no balance, wrong key...). */
export function failSend(phone, err, what = 'OTP') {
  const why = isTestPhone(phone) ? ` (${String(err?.message ?? err).slice(0, 200)})` : '';
  fail(502, `Could not send the ${what} right now. Please try again.${why}`);
}
