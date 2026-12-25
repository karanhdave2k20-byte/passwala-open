// WhatsApp alerts to the owner about logins and security changes.
import { securitySettings } from '../lib/settings.js';
import { sendWhatsAppMessage } from './whatsapp.js';

/** Tells a business that it is approved. Never fails or slows the request. */
export function tellApproved(vendor) {
  if (!vendor?.phone) return;
  sendWhatsAppMessage(vendor.phone, `${vendor.business_name || 'Your business'} is approved on Passwala. Open the Passwala Business app and start.`)
    .catch((err) => console.warn('approval message not sent:', err.message));
}

/** Sends [text] to the alert numbers (and [extra] numbers). Never fails or slows the request. */
export function alertOwner(text, extra = []) {
  securitySettings()
    .then((s) => Promise.all([...new Set([...s.alertPhones, ...extra])].map((phone) => sendWhatsAppMessage(phone, text)
      .catch((err) => console.error('admin alert not sent:', err.message)))))
    .catch((err) => console.error('admin alert not sent:', err.message));
}
