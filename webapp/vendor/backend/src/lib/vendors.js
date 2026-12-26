import { AUTO_APPROVE_MINUTES, PROFILE_STEPS, approvalOf, missingSteps } from './approval.js';

/** The vendor fields the vendor app is allowed to see. */
export function publicVendor(v) {
  const missing = missingSteps(v);
  const approval = approvalOf(v);
  return {
    id: v.id,
    phone: v.phone,
    phoneNumber: v.phone ? `+91${v.phone}` : null,
    email: v.email,
    name: v.full_name,
    businessName: v.business_name,
    vendorType: v.vendor_type,
    gstNumber: v.gst_number,
    licenceNumber: v.licence_number,
    aadhaarLast4: v.aadhaar_last4,
    // Checked from the UIDAI-signed QR on the Aadhaar (not just typed).
    aadhaarVerified: Boolean(v.aadhaar_verified_at),
    aadhaarVerifiedAt: v.aadhaar_verified_at || null,
    aadhaarVerifiedName: v.aadhaar_verified_name || null,
    address: v.address_line
      ? { addressLine: v.address_line, city: v.city, state: v.state, pincode: v.pincode }
      : null,
    status: v.status,
    hasPassword: Boolean(v.password_hash),
    emailVerified: Boolean(v.email && v.email_verified_at),
    photoUrl: v.photo_url || null,
    // How much of the profile is filled; the app asks for the missing steps.
    profile: {
      percent: Math.round(((PROFILE_STEPS.length - missing.length) / PROFILE_STEPS.length) * 100),
      steps: PROFILE_STEPS,
      missing,
    },
    // incomplete → pending (admin approves, or it opens by itself) → approved
    approval: {
      state: approval.state,
      submittedAt: v.submitted_at || null,
      autoApproveAt: approval.autoApproveAt || null,
      approvedAt: approval.approvedAt || null,
      approvedBy: approval.approvedBy === 'auto' ? 'auto' : approval.approvedBy ? 'admin' : null,
      autoApproveMinutes: AUTO_APPROVE_MINUTES,
    },
    createdAt: v.created_at,
    rider: v.vendor_type === 'rider'
      ? {
        vehicleType: v.vehicle_type || null,
        vehicleNumber: v.vehicle_number || null,
        online: Boolean(v.rider_online),
        // The account number is never sent back in full.
        bank: v.bank_account_last4
          ? { holder: v.bank_holder, bankName: v.bank_name, accountLast4: v.bank_account_last4, ifsc: v.bank_ifsc, upiId: v.bank_upi }
          : null,
      }
      : null,
  };
}
