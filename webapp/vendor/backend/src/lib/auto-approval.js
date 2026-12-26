// Opens the accounts that waited AUTO_APPROVE_MINUTES, also when their app is
// closed, and tells the business on WhatsApp and by email.
import { db } from '../config/supabase.js';
import { sendApprovedEmail } from '../services/mailer.js';
import { sendWhatsAppMessage } from '../services/whatsapp.js';
import { AUTO_APPROVE_MINUTES } from './approval.js';

/** "You are approved". Never throws: a message must not stop the approval. */
export async function tellApproved(vendor) {
  const name = vendor.business_name || 'Your business';
  const results = await Promise.allSettled([
    vendor.phone ? sendWhatsAppMessage(vendor.phone, `${name} is approved on Passwala. Open the Passwala Business app and start.`) : null,
    vendor.email && vendor.email_verified_at ? sendApprovedEmail(vendor.email, name) : null,
  ]);
  for (const r of results) if (r.status === 'rejected') console.warn('approval message not sent:', r.reason?.message);
}

/** Approves everyone whose waiting time is over. Returns how many. */
export async function approveWaiting() {
  try {
    const cutoff = new Date(Date.now() - AUTO_APPROVE_MINUTES * 60 * 1000).toISOString();
    const { data: waiting, error } = await db.from('app_vendors').select('id')
      .is('approved_at', null).lt('submitted_at', cutoff).limit(50);
    if (error) return 0; // columns not there yet, or the database is away
    let count = 0;
    for (const { id } of waiting) {
      // Only the one who really changes the row sends the message.
      const { data } = await db.from('app_vendors').update({ approved_at: new Date().toISOString(), approved_by: 'auto' })
        .eq('id', id).is('approved_at', null).select('*').maybeSingle();
      if (!data) continue;
      count += 1;
      if (data.status === 'active' && !data.deleted_at) await tellApproved(data);
    }
    return count;
  } catch (e) {
    console.error('auto approval failed:', e?.message || e);
    return 0;
  }
}

export function startApprovalTimer() {
  approveWaiting();
  setInterval(approveWaiting, 60 * 1000).unref();
}
