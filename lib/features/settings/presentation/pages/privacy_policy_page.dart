import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/features/settings/domain/entities/patram_contact.dart';
import 'package:url_launcher/url_launcher.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Privacy Policy',
          hindi: 'गोपनीयता नीति',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          _PolicySection(
            title: context.patramText(
              english: 'Your documents stay yours',
              hindi: 'आपके दस्तावेज़ आपके ही रहते हैं',
            ),
            body: context.patramText(
              english:
                  'Patram processes scans and recognized text on your device. Patram does not upload document images, OCR text, search history, or biometric data. Internet access supports Google Play billing, secure Premium entitlement verification, and the limited ML Kit diagnostics described below.',
              hindi:
                  'Patram स्कैन और पहचाने गए पाठ को आपके डिवाइस पर ही संसाधित करता है। Patram दस्तावेज़ की छवियाँ, OCR पाठ, खोज इतिहास या बायोमेट्रिक डेटा अपलोड नहीं करता। इंटरनेट Google Play बिलिंग, सुरक्षित Premium पात्रता सत्यापन और नीचे बताए गए सीमित ML Kit निदान के लिए उपयोग होता है।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'ML Kit diagnostics',
              hindi: 'ML Kit निदान',
            ),
            body: context.patramText(
              english:
                  'Google ML Kit performs text recognition on-device and does not send document images, input text, or recognized output to Google. The SDK may collect device and app information, per-installation identifiers, performance metrics, API configuration, input and output size, feature version, event type, and error codes for diagnostics and usage analytics. Google states that this data is encrypted in transit and is not shared with third parties.',
              hindi:
                  'Google ML Kit पाठ पहचान डिवाइस पर करता है और दस्तावेज़ की छवियाँ, इनपुट पाठ या पहचाना गया आउटपुट Google को नहीं भेजता। SDK निदान और उपयोग विश्लेषण के लिए डिवाइस और ऐप जानकारी, प्रति-इंस्टॉलेशन पहचानकर्ता, प्रदर्शन मेट्रिक्स, API कॉन्फ़िगरेशन, इनपुट और आउटपुट का आकार, फ़ीचर संस्करण, इवेंट प्रकार और त्रुटि कोड एकत्र कर सकता है। Google के अनुसार यह डेटा ट्रांज़िट में एन्क्रिप्टेड रहता है और तीसरे पक्ष के साथ साझा नहीं किया जाता।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'Local storage',
              hindi: 'स्थानीय स्टोरेज',
            ),
            body: context.patramText(
              english:
                  'Saved documents, editable text, settings, and generated files are stored in app-private storage. Android removes this data when Patram is uninstalled. Patram does not silently copy it elsewhere.',
              hindi:
                  'सहेजे गए दस्तावेज़, संपादन योग्य पाठ, सेटिंग्स और बनाई गई फ़ाइलें ऐप-निजी स्टोरेज में रहती हैं। Patram अनइंस्टॉल होने पर Android यह डेटा हटा देता है। Patram इसकी छिपी प्रतिलिपि कहीं और नहीं बनाता।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'Encrypted backup',
              hindi: 'एन्क्रिप्टेड बैकअप',
            ),
            body: context.patramText(
              english:
                  'Backup is optional and user-initiated. Patram encrypts the archive before Android hands it to the destination you choose. The passphrase is not stored and cannot be recovered by Patram. The destination provider may retain or sync the encrypted file under its own policy.',
              hindi:
                  'बैकअप वैकल्पिक है और केवल आपके अनुरोध पर बनता है। Android द्वारा आपकी चुनी हुई जगह पर भेजने से पहले Patram संग्रह को एन्क्रिप्ट करता है। पासफ़्रेज़ संग्रहीत नहीं होता और Patram उसे वापस नहीं ला सकता। चुना गया प्रदाता अपनी नीति के अनुसार एन्क्रिप्टेड फ़ाइल रख या सिंक कर सकता है।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'Google Play purchases',
              hindi: 'Google Play खरीद',
            ),
            body: context.patramText(
              english:
                  'When you choose Premium, Google Play processes payment and supplies Patram with product, purchase-status, and purchase-token information. Patram sends the product ID and purchase token over encrypted transport to its verification service, which checks the current subscription with Google Play. The service does not receive document content and must not retain or log purchase tokens. Patram stores only an encrypted local token and short-lived signed entitlement. Google controls payment data and subscription management under Google Play policies.',
              hindi:
                  'Premium चुनने पर Google Play भुगतान संसाधित करता है और Patram को उत्पाद, खरीद स्थिति और खरीद टोकन की जानकारी देता है। Patram उत्पाद ID और खरीद टोकन को एन्क्रिप्टेड कनेक्शन से अपनी सत्यापन सेवा को भेजता है, जो Google Play से वर्तमान सदस्यता जाँचती है। सेवा को दस्तावेज़ सामग्री नहीं मिलती और उसे खरीद टोकन सहेजना या लॉग नहीं करना चाहिए। Patram केवल एन्क्रिप्टेड स्थानीय टोकन और अल्पकालिक हस्ताक्षरित पात्रता रखता है।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'Camera and files',
              hindi: 'कैमरा और फ़ाइलें',
            ),
            body: context.patramText(
              english:
                  'Camera access is used only when you choose to scan. Gallery import uses the Android system picker, so Patram does not request broad access to your media library.',
              hindi:
                  'कैमरा एक्सेस केवल तब उपयोग होता है जब आप स्कैन करना चुनते हैं। गैलरी आयात Android सिस्टम पिकर का उपयोग करता है, इसलिए Patram आपकी मीडिया लाइब्रेरी की व्यापक अनुमति नहीं माँगता।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'Device authentication',
              hindi: 'डिवाइस प्रमाणीकरण',
            ),
            body: context.patramText(
              english:
                  'If you enable App Lock, Android performs authentication. Patram receives only a success or failure result and never receives or stores fingerprints, face data, PINs, patterns, or passwords.',
              hindi:
                  'ऐप लॉक चालू होने पर Android प्रमाणीकरण करता है। Patram को केवल सफलता या विफलता का परिणाम मिलता है; वह फिंगरप्रिंट, चेहरा डेटा, PIN, पैटर्न या पासवर्ड कभी प्राप्त या संग्रहीत नहीं करता।',
            ),
          ),
          _PolicySection(
            title: context.patramText(
              english: 'Control and deletion',
              hindi: 'नियंत्रण और हटाना',
            ),
            body: context.patramText(
              english:
                  'You can rename, duplicate, favorite, or permanently delete saved documents. Clearing cache never intentionally deletes saved Library documents.',
              hindi:
                  'आप सहेजे गए दस्तावेज़ों का नाम बदल सकते हैं, प्रतिलिपि बना सकते हैं, पसंदीदा कर सकते हैं या स्थायी रूप से हटा सकते हैं। कैश साफ़ करना सहेजे गए लाइब्रेरी दस्तावेज़ों को नहीं हटाता।',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.public_rounded),
            title: Text(
              context.patramText(
                english: 'Public Privacy Policy',
                hindi: 'सार्वजनिक गोपनीयता नीति',
              ),
            ),
            subtitle: Text(PatramContact.privacyPolicyUri.toString()),
            trailing: const Icon(Icons.open_in_new_rounded),
            onTap: () => launchUrl(
              PatramContact.privacyPolicyUri,
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}
