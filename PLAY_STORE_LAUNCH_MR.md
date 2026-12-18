# Happy Washroom पहिल्यांदा Google Play वर कसं आणायचं

१० डिसेंबर २०२६ · कंपनीच्या **Organization** खात्यातून सार्वजनिक Play listing करायची आणि अ‍ॅपमध्ये फक्त नियुक्त RO Managers ना login द्यायचं, असं या मार्गदर्शकात गृहित धरलं आहे.

## १४ डिसेंबर २०२६ · Live backend

Android Studio मधून Run केल्यावर Happy Washroom कंपनीचा `https://aaryainnovtech.com/p2t-backend/api/v1/` हा API वापरतो. स्थानिक सर्व्हरसाठी स्वतंत्र `run-local.ps1` आहे. आज production health तपासणीत database ready आणि MQTT connected मिळाले. Live outlet पाहण्यासाठी production RO Manager खात्याने sign in करा. खालील १३ डिसेंबरची MQTT नोंद PC वरील local backend साठी आहे.

## १३ डिसेंबर २०२६ · Android पुनर्तपासणी

- Flutter ४८/४८, backend unit ३/३ पास. Flutter analyzer स्वच्छ. Login शिवाय machines API वर HTTP 401 मिळाला.
- Emulator वर Machines, Alerts, Scan, More, Analytics, Reports आणि Sensor trends उघडले. Backend जोडणी बंद करून अ‍ॅप पुन्हा उघडल्यावर Home आणि Machines वर सेव्ह केलेला डेटा दिसला.
- **पुन्हा ऑनलाइन येताना अडचण:** emulator ची जोडणी परत दिल्यानंतर Machines वर दोन वेळा Retry दाबूनही offline banner राहिला. Emulator वरून backend health उपलब्ध असल्याची खात्री केली. अ‍ॅप बंद करून पुन्हा उघडल्यावर Home आणि Machines वरील banner गेला. कारण अजून निश्चित झालेले नाही. Release आधी restart शिवाय recovery पडताळावी.
- Database ready आहे. MQTT disconnected आहे. Motorola आज जोडलेला नव्हता. आज PDF किंवा CSV नव्याने export केलेला नाही. आधीच्या आकड्यांची पडताळणी खाली दिली आहे. सध्याच्या code ची signed Play build, mobile-data login, प्रत्यक्ष मशीन व lock-screen alert चाचणी बाकी आहे.

## १० डिसेंबर · Play Store launch तपासणी

**नवीन Android debug APK तयार आहे. सध्याच्या कोडचा Play release build अडला आहे.** Windows Application Control ने ARM64 व x86-64 साठी Flutter gen_snapshot आणि font-subset चालवणे रोखले. कंपनीच्या IT-मंजूर build machine किंवा CI वर नवीन signed AAB तयार करा. आधीचा unsigned bundle जुन्या कोडचा आहे आणि त्यात development package ID वापरला आहे.

| तपासणी | निकाल |
|---|---|
| Login आणि offline | Session renewal, account बदल, offline read आणि sign out या चाचण्या पास. प्रत्यक्ष production mobile-data login बाकी. |
| Machine आणि Analytics | ID मधला case बदलल्यावर readings वगळल्या जात होत्या आणि ranking मध्ये एकच मशीन दोनदा दिसू शकत होतं. तुलना दुरुस्त केली व regression test जोडली. |
| Reports | Sanjivani Petroleum, १–३० नोव्हेंबर IST. Emulator च्या Downloads मध्ये सेव्ह केलेल्या CSV मधील ८,८९० ओळी database शी जुळल्या. ९ डिसेंबरच्या PDF मधून outlet, तारीख आणि Total visits = ० वाचून database शी जुळवलं. आधीच्या non-zero PDF ची नोंद [acceptance report](RO_MANAGER_ACCEPTANCE.md) मध्ये आहे. |
| Hardware आणि QR | Database ready. MQTT disconnected. प्रत्यक्ष नवीन reading, locked-screen alert, मंजूर चाचणी QR चा पहिला व duplicate scan बाकी. |
| Android | Version 1.0.0+1, minimum API 24, target API 36. ३२-बिट ARM compiler Windows Application Control ने रोखला. आधीच्या कोडचं ६४-बिट release compilation यशस्वी झालं होतं. चुकीची ३२-बिट plugin libraries वगळल्या. AAB मध्ये ARM64 व x86-64 साठी पूर्ण Flutter runtime व किमान 16 KB ELF alignment तपासले. 16 KB runtime आणि अंतिम Play splits तपासायचे आहेत. सध्याचा emulator 4 KB आहे. |
| चाचण्या | Flutter ४८/४८ आणि backend unit ३/३ पास. Analyzer स्वच्छ. नवीन debug APK emulator वर चालू केला. |
| Store assets | [Icon](../design/play-store/app-icon.png), [feature graphic](../design/play-store/feature-graphic.jpg), [Home](../design/play-store/outlet-home.png), [Machine detail](../design/play-store/machine-readings.png) आणि [listing मजकूर](play-listing.txt) तयार आहेत. Screenshots प्रत्यक्ष Flutter UI मध्ये test outlet वापरून तयार केले आहेत. |

### Android error handling आणि प्रत्यक्ष चाचणी

- नेटवर्क गेल्यास आधी उघडलेला डेटा सेव्ह केलेल्या वेळेसह दिसतो. या खात्यासाठी डेटा सेव्ह नसेल तर स्क्रीन तसं सांगते. Offline login फक्त आधी sign in केलेल्या खात्यासाठी आहे. Sign out केल्यावर त्या खात्याचा cache साफ होतो.
- Sign-in चुकणं, session संपणं, access नसणं, विनंत्या जास्त होणं आणि सेवा तात्पुरती बंद असणं यांसाठी स्वतंत्र संदेश आहेत. API चा मूळ error UI वर दाखवला जात नाही. Analytics मध्ये Retry नंतर नवीन request होते आणि chart परत उघडतो याची widget चाचणी पास झाली.
- १० डिसेंबरच्या पुनर्तपासणीत Flutter च्या ४८ आणि backend च्या ३ चाचण्या पास झाल्या. Debug APK Motorola व emulator वर install झाला. Emulator वर जुना session संपल्याचा संदेश आणि sign-in स्क्रीन प्रत्यक्ष दिसली. या build मधून वास्तविक खात्यावर offline ते online, PDF आणि lock-screen alert यांची अंतिम चाचणी बाकी आहे.
- Production crash reporting, alert कुणाला पोहोचतो आणि outage झाल्यावर कोण प्रतिसाद देतो यांची कार्यरत पडताळणी बाकी आहे. Flutter upgrade करण्यापूर्वी workmanager_android चा Kotlin compatibility इशारा तपासा.

### तुला ही माहिती माहीत नसेल तर

1. **Hosting किंवा backend developer ला पाठव** — “Happy Washroom चा mobile data वर चालणारा HTTPS API URL आणि login शिवाय उघडणारी privacy-policy लिंक पाठवा. Website मधील privacy पेज Android app चा डेटा व permissions कव्हर करतं का ते तपासा. MQTT health व एका मशीनची नवीन reading कळवा.” प्रोजेक्टमध्ये API prefix /api/v1/ आणि default web route /p2t/privacy-policy आहेत. कंपनीचा production domain पडताळावा. Docker Compose वापरून deployment करत असल्यास DB_PASSWORD चा फाइलमधला default वापरला जात नाही याचीही खात्री करावी.
2. **कंपनीचा admin** — Play Console Organization चा owner ठरवा. मंजूर release ID `com.aaryainnovtech.happywashroom` आहे. Play Console मध्ये उपलब्धता तपासा.
3. **Android developer करेल** — कंपनीची upload key आहे का ते तपासेल. पहिल्या launch साठी नसेल तर कंपनीच्या ताब्यात key आणि backup तयार करेल. अंतिम URLs व package ID वापरून [build-play.ps1](build-play.ps1) चालवेल. Password किंवा key चॅटमध्ये पाठवू नका. ३२-बिट फोनसाठी वितरण हवं असेल तर IT-मंजूर compiler वापरा.
4. **Play Internal testing** — reviewer account, mobile data, QR, MQTT, offline, notifications आणि PDF चाचण्या. Console मध्ये App access, privacy, Data safety, target audience, ads आणि rating पूर्ण करून production review ला पाठवा. [Google review checklist](https://support.google.com/googleplay/android-developer/answer/9859455)

## याच वेळी कंपनी आणि टीमकडून काय मागायचं

- [ ] **कंपनीच्या admin किंवा accounts टीमला विचार:** “आपला ९ अंकी D‑U‑N‑S नंबर, त्यावरचं कायदेशीर नाव आणि पत्ता पाठवा. Play Console चा मालक कोणता कंपनीचा Google Account असेल तेही ठरवूया.” नंबर आधीच आहे का ते पाहूनच नवीन अर्ज कर. नवीन नंबर मिळायला **३० दिवसांपर्यंत** लागू शकतात. [Google ची Organization checklist](https://support.google.com/googleplay/android-developer/answer/13628312)
- [ ] **Backend टीमला पाठव:** “RO Manager Android app साठी कायम उपलब्ध HTTPS API URL, सार्वजनिक privacy-policy URL, एक स्वतंत्र review outlet, त्यावर कार्यरत manager login आणि चाचणीसाठी मशीन QR तयार करा. फोनच्या mobile data वर login आणि नवीन sensor reading तपासून कळवा.” Credentials कंपनीच्या सुरक्षित माध्यमातून द्यावीत.
- [ ] **IT किंवा Android developer** — कंपनीच्या upload key चा मालक आणि backup ठरवा. Release compiler साठी IT-मंजूर build environment उपलब्ध करा.

ही तिन्ही कामं एकाच वेळी सुरू करता येतात. **तुझा स्वतःचा सक्रिय वेळ अंदाजे २–४ तास**, जर कागदपत्रं, संपर्क आणि assets तयार असतील. **Developer आणि backend टीमसाठी अंदाजे १–३ कामाचे दिवस** धर. API किंवा IT ची दुरुस्ती, account verification, D‑U‑N‑S आणि Google review यांचा प्रतीक्षा वेळ वेगळा आहे. आजच लोकांना Play Store वरून अ‍ॅप मिळेल अशी तारीख देऊ नकोस.

**APK** म्हणजे फोनवर थेट बसवायची फाइल. आपला आत्ताचा APK स्थानिक चाचणीसाठी आहे. **AAB** म्हणजे developer ने कंपनीच्या upload key ने sign करून Google Play ला द्यायची फाइल. **Internal testing** म्हणजे Play Store च्या लिंकवरून निवडक लोकांना आधी अ‍ॅप वापरायला देणं.

## सुरुवातीपासून प्रकाशनापर्यंत

### १. कंपनीची माहिती एकत्र कर · तू आणि कंपनीचा अधिकृत प्रतिनिधी · ३०–६० मिनिटे

- [ ] कंपनीचा Google Account, कंपनीच्या नियंत्रणात असलेला recovery पर्याय, D‑U‑N‑S क्रमांक, कायदेशीर नाव व पत्ता, website, संपर्क email आणि फोन तयार ठेव.
- [ ] Console मागेल तेव्हा देण्यासाठी कंपनीच्या नोंदणीचा पुरावा आणि अधिकृत प्रतिनिधीचा ओळख पुरावा तयार ठेव. Website ownership पडताळायला सांगितल्यास कंपनीच्या website admin ची मदत घे.
- [ ] सार्वजनिक developer नाव, support email आणि ग्राहकांना दिसणारे संपर्क तपशील कंपनीकडून मान्य करून घे. [खाते तयार करण्यासाठी आवश्यक माहिती](https://support.google.com/googleplay/android-developer/answer/13628312)

### २. Organization खाते तयार कर · तू · २०–४५ मिनिटे आणि verification ची प्रतीक्षा

- [ ] कंपनीच्या Google Account ने [Play Console](https://play.google.com/console/) उघड. **Create developer account → Organization** निवड. कंपनीच्या नोंदीप्रमाणे माहिती भर आणि agreements वाचून स्वीकार.
- [ ] अधिकृत payment method ने एकदाची **US$25** registration fee भर. पावती कंपनीकडे ठेव. Email, फोन, identity आणि website साठी Dashboard वर दिसणारे verification टप्पे पूर्ण कर. पैसे भरल्यानंतरही verification pending असू शकते. [Google registration](https://support.google.com/googleplay/android-developer/answer/6112435)
- [ ] Developer ला Console च्या **Users and permissions** मधून आवश्यक access दे. Owner login, OTP आणि upload-key password कंपनीच्या नियंत्रणात ठेव.

**१२ testers आणि १४ दिवस याबद्दल:** Google चा हा विशिष्ट closed-test नियम १३ नोव्हेंबर २०२३ नंतर उघडलेल्या **Personal** खात्यांसाठी आहे. कंपनीच्या Organization खात्यासाठी Dashboard वर दिसणाऱ्या अटी तपास. [Google चे testing नियम](https://support.google.com/googleplay/android-developer/answer/14151465)

### ३. Production सेवा चालू करून घे · Backend टीम · अंदाजे अर्धा ते दीड दिवस

- [ ] कंपनीच्या domain वर HTTPS API उपलब्ध करा. Wi‑Fi व USB बंद करून Motorola च्या mobile data वर manager login करा. योग्य outlet आणि त्यालाच नेमलेल्या मशीन दिसतात हे तपासा.
- [ ] ज्ञात मशीनवरून एक नवीन reading पाठवा. Backend मध्ये आलेली किंमत, वेळ आणि अ‍ॅपवरील किंमत जुळवा. MQTT म्हणजे मशीनचे नवीन संदेश backend पर्यंत पोहोचवणारी सेवा.
- [ ] स्वतंत्र review outlet वर प्रतिनिधिक records ठेवा. Reviewer कोणत्याही ठिकाणाहून, वैयक्तिक OTP किंवा टीमच्या मदतीची वाट न पाहता login करू शकतो हे तपासा. QR पुन्हा तपासण्यासाठी व्यवस्था ठेवा. [Reviewer access](https://support.google.com/googleplay/android-developer/answer/9859455)

### ४. कंपनीचा release build तयार कर · Android developer व IT · environment तयार झाल्यावर १–३ तास

- [x] कायमचा **package ID** मंजूर झाला आणि release manifest मध्ये पडताळला. अंतिम AAB मध्येही `com.aaryainnovtech.happywashroom` तपासा.
- [ ] IT-मंजूर मशीनवर Flutter release compilation चालवा. Developer ने upload key तयार किंवा अधिकृत key वापरून तिचा सुरक्षित backup ठेवावा. Production HTTPS URL आणि privacy-policy URL बिल्डला द्यावेत.
- [ ] Flutter tests, release build आणि signing तपासा. Developer कडून **signed .aab**, package ID, version name आणि version code घ्या. सध्याची project version `1.0.0+1` आहे. पुढच्या upload ला version code वाढवावा. [या प्रोजेक्टच्या build सूचना](README.md)

### ५. Console मध्ये अ‍ॅप आणि listing तयार कर · तू व developer · ४५–९० मिनिटे

- [ ] **All apps → Create app** उघड. नाव **Happy Washroom**, default language आणि **App** निवड. किंमत, उपलब्ध देश आणि वितरण कोणासाठी आहे हे कंपनीच्या निर्णयानुसार भर.
- [ ] **Main store listing** मध्ये तयार short/full description वापर. कंपनीचा ५१२ × ५१२ app icon, १०२४ × ५०० feature graphic आणि किमान दोन वास्तविक phone screenshots तयार ठेव. Home, Machine detail आणि Analytics हे चांगले पर्याय आहेत. Screenshots घेताना ग्राहकांची माहिती सुरक्षित ठेव. [आपला listing मसुदा](play-listing.txt) · [Google चे asset निकष](https://support.google.com/googleplay/android-developer/answer/9866151)
- [ ] **App content** मध्ये privacy policy, App access, ads, content rating, target audience आणि Data safety पूर्ण कर. इतर declarations Dashboard विचारेल त्याप्रमाणे भर. Data safety साठी backend व SDK कोणता डेटा घेतात, कुणाशी शेअर करतात आणि किती काळ ठेवतात हे टीमकडून पडताळ. Privacy URL login शिवाय उघडतो आणि अ‍ॅपमधील **Policies & contact** वरूनही चालतो हे तपास. Review credentials फक्त Console मधील private App access विभागात भर. [App review ची तयारी](https://support.google.com/googleplay/android-developer/answer/9859455)

### ६. Motorola वर Play मधून install करून चाचणी कर · तू व developer · १–२ तास

- [ ] **Testing → Internal testing → Create new release** मध्ये signed AAB upload कर. Console मधील Play App Signing प्रक्रिया आणि release notes पूर्ण करून internal rollout कर. Testers मध्ये Motorola च्या Play Store मध्ये वापरलेला Google email जोड. त्याच खात्याने opt-in link उघडून install कर. [Internal testing प्रक्रिया](https://support.google.com/googleplay/android-developer/answer/9845334)
- [ ] Mobile data वर login → योग्य outlet → Machines → Machine detail → नवीन reading. फोनवर अ‍ॅप बंद करून पुन्हा उघड आणि session टिकतो का बघ.
- [ ] Analytics मध्ये एक मशीन व तारीख निवड. Backend मधल्या त्या दिवसाच्या visits शी आकडा जुळव. PDF Downloads मध्ये save करून उघड आणि graph व आकडा तपास.
- [ ] एक unused **चाचणी QR** verify करून test outlet वर assign कर. तोच QR दुसऱ्यांदा वापरल्यावर duplicate थांबतो का बघ. Notifications चालू करून स्क्रीन लॉक कर आणि टीमकडून नियंत्रित नवीन alert पाठव.
- [ ] आधी उघडलेली मशीन पाहून internet बंद कर. शेवटची माहिती आणि तिची वेळ दिसते का बघ. पुन्हा internet जोडून refresh कर. Sign out केल्यावर जुन्या outlet चा डेटा दिसत नाही याची खात्री कर.
- [ ] गंभीर त्रुटी असल्यास स्क्रीन, वेळ आणि machine ID नोंदवून developer ला दे. दुरुस्त build चा version code वाढवून त्याच track वर पुन्हा तपास.

### ७. Production review आणि launch · तू · २०–४० मिनिटे आणि Google ची प्रतीक्षा

- [ ] Internal test पास झाल्यावर **Production** मध्ये तपासलेली release निवड किंवा promote कर. देश, version, release notes, reviewer access आणि **Publishing overview** मधल्या बाकी tasks तपास. **Send for review** कर.
- [ ] Account owner चा email आणि **Policy status** तपासत रहा. Google ने प्रश्न पाठवल्यास तो मुद्दा दुरुस्त करून पुन्हा submit कर. Review साठी काही तास ते ७ दिवस लागू शकतात, अपवादात्मक प्रकरणात अधिक. Account verification चा कालावधी स्वतंत्र आहे. [Google publishing वेळ](https://support.google.com/googleplay/android-developer/answer/9859654)
- [ ] Console मध्ये उपलब्धता **Production** दिसल्यावर दुसऱ्या फोनवर सार्वजनिक listing उघड, install आणि login तपास. त्यानंतर कंपनीला Store link दे. पहिल्या आठवड्यात Android vitals, crashes, login failures आणि support email तपास.

**तारीख ठरवण्याची खूण:** कंपनीचं account verified आहे, production login आणि नवीन reading चालतात, आणि internal track मधला signed build Motorola वर पास झाला आहे — हे तीनही पूर्ण झाल्यावर launch ची तारीख ठरव.
