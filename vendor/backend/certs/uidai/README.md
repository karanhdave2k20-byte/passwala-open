# UIDAI certificates for the Aadhaar QR check

Put UIDAI's **public** certificate file(s) here (`.cer`, `.crt` or `.pem`).
The server checks the signature on a scanned Aadhaar Secure QR against them
(`src/lib/aadhaarQr.js`). They are public files, so they are safe to commit.

Where to get them: uidai.gov.in → Ecosystem / Developer section → Data and
Downloads → **UIDAI certificate details** → the public key certificate for
"Aadhaar Paperless Offline e-KYC and Secure QR Code". Add the current one and
older ones too (QRs printed earlier are signed with the older key).

Instead of files, the `UIDAI_QR_CERTS` setting can hold the PEM text.
With no certificate the scan answers "Aadhaar QR check is not set up yet",
and typing the Aadhaar number keeps working as before.
