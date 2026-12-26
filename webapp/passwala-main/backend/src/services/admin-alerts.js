// A WhatsApp line to the admin alert numbers saved in the admin panel (Settings).
import { db } from '../config/supabase.js';
import { sendWhatsAppMessage } from './whatsapp.js';

/** Never throws, never blocks the customer. */
export async function alertAdminsText(text) {
  try {
    const { data } = await db.from('app_settings').select('value').eq('key', 'admin_security').maybeSingle();
    const phones = Array.isArray(data?.value?.alertPhones) ? data.value.alertPhones.filter(Boolean) : [];
    for (const phone of phones) {
      try { await sendWhatsAppMessage(phone, text); } catch { /* try the next number */ }
    }
  } catch (e) {
    console.error('Admin alert failed:', e?.message || e);
  }
}
