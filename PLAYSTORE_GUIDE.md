# Play Store ma app mukva ni guide

Version 1.1.5 (build 7). Darek navi upload mate `pubspec.yaml` ma build number vadharvo pade (1.1.6+8 ...).
App ma dekhatu version `app_version.dart` ma chhe; banne alag hoy to test fail thay chhe.

## App ma thai gayu

| Niyam | Passwala | Passwala Business |
|---|---|---|
| Target Android 16 (API 36) | ha | ha |
| 16 KB page size, 64-bit | ha | ha |
| Release signing key | ha | ha |
| Fakt https | ha | ha |
| Account delete, app ma | Profile → Delete Account | Account → App Settings → Delete account |
| Account delete, web par | passwala-app-api.onrender.com/delete-account | passwala-vendor-api.onrender.com/delete-account |
| Privacy policy | passwala-app-api.onrender.com/privacy | passwala-vendor-api.onrender.com/privacy |
| Location fakt app khuli hoy tyare | ha | ha |
| Adhura pages (movies, community, rides) bandh | ha | – |

## Upload pehla tare karvanu

1. **OTP test mode bandh karvo.** Release ma `OTP_TEST_MODE` kyarey chalu na hovu joiye. Sacha OTP mate SMS ke WhatsApp API jodvi.
2. **Support email: `passwalaoffcial@gmail.com`.** Privacy, terms ane banne app ma aa j dekhay chhe. Play Console ma pan aa j email muko (farajiyat chhe). Badalvu hoy to Render ma `SUPPORT_EMAIL` umero.
3. **Paisa no niyam (sauthi mahatvanu).** "Send money" ane wallet balance mate India ma RBI ni PPI manjuri joiye. Manjuri vagar Google app reject kari shake, ane kayda no prashna pan thai shake. CA ke vakil ne puchhi le. Tya sudhi "Send money" bandh rakhvu surakshit chhe.
4. **Rider plan.** App andar plan vechvo e Google "digital" gane to Google Play Billing mage. Rider atyare bandh chhe, etle vandho nathi; chalu karta pehla vichravu.
5. **AAB file.** Play Store APK nahi, AAB le chhe: `flutter build appbundle --release`.
6. **Nava personal developer account mate:** pehla closed test, 12 loko, 14 divas sudhi.

## Play Console na javab

**App access:** "Some functionality is restricted". Google na tester mate ek test number ane eno OTP aapvo pade. Test mode bandh karya pachi aa mate alag rasto banavvo padshe.

**Ads:** No. **Target age:** 18+. **Government app:** No.

**Financial features:** "Mobile payments and digital wallets".

**Content rating:** shopping / utility app. Users reviews lakhe chhe: Yes. Location share thay chhe: Yes.

**Data safety, Passwala (customer):**

| Data | Collected | Shared | Kem |
|---|---|---|---|
| Name, email, phone, address, user ID | Yes | No | App functionality, Account management |
| Approximate + precise location | Yes (optional) | No | App functionality |
| Purchase history | Yes | No | App functionality |
| Other financial info (wallet, UTR) | Yes | No | App functionality |
| Other user content (reviews, support) | Yes (optional) | No | App functionality |

**Data safety, Passwala Business:** upar nu badhu, ane sathe:

| Data | Collected | Shared | Kem |
|---|---|---|---|
| User payment info (UPI ID, bank account) | Yes | No | App functionality |
| Photos | Yes (optional) | No | App functionality |
| Other personal info (Aadhaar chhella 4 aankda, GST) | Yes | No | Fraud prevention, security |

Banne mate: Encrypted in transit: **Yes**. Users can request deletion: **Yes** (upar ni web link).
Order ma customer nu naam, number ane address dukandar ne jay chhe. E customer pote order kare tyare thay chhe, etle Google na niyam pramane "shared" ma nathi ganatu.

## iPhone (App Store) mate

- Apple Developer account (varshe $99) joiye. Ena vagar sacha iPhone par app na mukay.
- Google login iPhone ma chhupu chhe, karan ke iOS client ID nathi. Chalu karsho to Apple "Sign in with Apple" jevo bijo rasto pan mage chhe.
- App bandh hoy tyare notification kyare tapasvi te iPhone pote nakki kare chhe; 15 minute thi ghano vadhare samay pan lage. Tarat joiye to Firebase / APNs joiye.
- `https://.../e/<id>` link sidhi app ma khule te mate Apple team ID joiye. `passwala://event/<id>` chale chhe.
