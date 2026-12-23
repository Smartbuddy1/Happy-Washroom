# Happy Washroom पहिल्यांदा Google Play वर कसं आणायचं

## २३ डिसेंबर २०२६ · आधी हे वाचा

ही कंपनीच्या वापरासाठीची तयारी आहे. खालील जुने अहवाल त्या वेळच्या आवृत्तीचे आहेत. **Play Console वर अजून submission केलेले नाही.** ही फाइल आणि reviewer ची माहिती सार्वजनिक description मध्ये टाकू नका.

### PC वर काय तपासलं

- **Android 1.0.1 (2)** च्या signed AAB मधील सर्व 354 फाइल्सची सही मूळ PhonePe submission च्या नोंदवलेल्या certificate शी जुळली. ARM64 आणि x86-64 दोन्ही आवृत्त्यांमध्ये कंपनीचे HTTPS API व privacy URL आहेत. AAB पासून तयार केलेल्या, स्थानिक test key ने sign केलेल्या universal APK मध्येही x86-64 libraries, DEX आणि Flutter assets जुळले. Android 37 emulator वर ही APK उघडून sign-in आणि privacy button तपासले. Button ने Chrome उघडलं. Chrome च्या पहिल्या वापराची स्क्रीन आल्यामुळे फोनवरील प्रत्यक्ष public page अजून तपासायचं आहे.
- **स्थानिक debug app** मध्ये तात्पुरते Training Outlet वापरून login, Home, Machine detail, readings, manual ID ने assignment, नेटवर्क बंद असताना saved data, परत जोडल्यानंतर एकाच Retry ने refresh, notifications नाकारणे व सुरू करणे, test notification आणि logout नंतर पुन्हा sign-in तपासले. सात दिवसांच्या PDF मध्ये 14 visits, दोन पानांवर graphs, कंपनीचा लोगो व चाचणीचा SAMPLE RO लोगो तपासला. नमुना हा store screenshot किंवा ग्राहकाचा report म्हणून वापरू नका.
- **Backend** मध्ये जुने session बदलले किंवा online logout झाले की त्यांची push registration हटते. उशिरा आलेला जुना logout नवीन session हटवत नाही. कालबाह्य session ला नवीन push जात नाही. Training Outlet मधील नोंदींनी नऊ reporting API चे व्यावसायिक निकाल बदलले नाहीत. Training machines साठी सार्वजनिक feedback, प्रत्यक्ष hardware setup आणि MQTT ingestion बंद केले आहेत. Admin ला प्रशिक्षणाची संस्था आणि outlet स्वतंत्रपणे व्यवस्थापित करता येतात.
- **चाचणीची मर्यादा** या तपासण्या PC वर झाल्या. Live service, Play Console, GitHub आणि billing बदललेले नाहीत. तात्पुरते खाते व emulator चा चाचणीचा डेटा बंद करताना काढला. प्रत्यक्ष फोनवर live server सह अजून तपासायचे आहे.

### आता पुढील क्रम

1. Aarya Innovtech Pvt Ltd चा D‑U‑N‑S आणि Google Play चे Organization verification पूर्ण करा. नाव व नोंदणीकृत पत्ता कंपनीच्या कागदपत्रांशी जुळवा. [Google ची खाते यादी](https://support.google.com/googleplay/android-developer/answer/13628312?hl=en)
2. पहिल्या upload आधी PhonePe वरून प्रत्यक्ष मिळालेल्या APK चे signing certificate तपासा. दोन्ही स्टोअरमध्ये एकमेकांच्या आवृत्तीवर update हवे असल्यास Google Play App Signing च्या पहिल्या सेटअपमध्ये त्याच app signing key चा सुरक्षित import निवडा. फक्त AAB च्या upload certificate वरून हा निर्णय घेऊ नका. Keystore किंवा password चॅटमध्ये पाठवू नका. [Android signing](https://developer.android.com/studio/publish/app-signing)
3. **Testing → Internal testing** मध्ये `Happy-Washroom-1.0.1-v2-Play.aab` वापरा. Package `com.aaryainnovtech.happywashroom`, version `1.0.1`, code `2`. हा code आधी वापरलेला नाही हे Console मध्ये तपासा. Store listing साठी `play-listing.txt`, icon, feature graphic आणि मंजूर screenshots वापरा.
4. खालील policy व reviewer व्यवस्था सध्या स्थानिक आहेत. बदल तपासून deployment झाल्यावरच public URL व reviewer login चाचणी पूर्ण करा. Play testing मधून install झालेली आवृत्ती मोबाइल डेटावर तपासा. पहिल्या production review पूर्वी App content भरून **Publishing overview** पुन्हा तपासा.

### PhonePe वरून मिळालेली प्रत कशी पडताळायची

PhonePe वरून Happy Washroom install केलेला एकच फोन USB debugging ने जोडा. त्या फोनवर sideload केलेली test APK असेल तर या चाचणीत store ची सही सिद्ध होत नाही. चालू installation काढू नका. त्याऐवजी दुसऱ्या फोनवर store मधून install करू शकता.

```powershell
Set-Location "$HOME\Desktop\OMC\SmartBuddy_Mobile\app"
.\check-store-apk.ps1
```

Script फक्त app package वाचते. फोनमधला login, डेटा किंवा installation बदलत नाही. Installer, version आणि PASS तपासा. वेगळी सही दिसल्यास Play App Signing निवडण्याआधी थांबा. Play च्या अंतिम app signing certificate ची तुलना करा. Google कडील upload key नंतर वेगळी असू शकते.

### PC वर reviewer चाचणी पुन्हा कशी चालवायची

यासाठी चालू Android emulator किंवा USB debugging चा अधिकृत फोन, Node dependencies, Python, PostgreSQL चे command-line tools व Flutter लागतात. **Local चाचणीसाठी release AAB वापरू नका.** खालील पद्धत स्वतंत्र debug app चालवते.

1. पहिल्या PowerShell मध्ये या दोन ओळी चालवा.

```powershell
Set-Location "$HOME\Desktop\OMC\Pump_IOT_Backend"
python .\test\stack.py --review-local
```

2. फक्त या चाचणीपुरता वेगळा १६ ते ७२ इंग्रजी अक्षरे, अंक किंवा चिन्हांचा password द्या. Space टाकू नका. टाइप करताना काही दिसणार नाही. स्क्रीनवर Username आणि Scan साठी Machine ID दिसेल. हे window सुरू ठेवा. Port 5000 आधीच वापरात असेल तर ती सेवा बंद करण्याआधी कोणाची आहे हे तपासा.
3. दुसऱ्या PowerShell मध्ये पुढील ओळी चालवा.

```powershell
Set-Location "$HOME\Desktop\OMC\SmartBuddy_Mobile\app"
.\run-local.ps1
```

4. `hw_play_review` आणि आताच निवडलेला password वापरा. **Training Outlet** मध्ये सात नोंदींचं उदाहरण आहे. ऐतिहासिक readings आहेत, त्यामुळे मशीन offline दिसू शकते. Scan करताना पहिल्या window मधला ID वापरा. Wi-Fi चे दोन्ही रकाने रिकामे ठेवा. MQTT व push बंद असणे या चाचणीत अपेक्षित आहे.
5. चाचणी संपल्यावर debug app मधून Sign out करा. पहिल्या window मध्ये Enter दाबल्यावर तात्पुरता server आणि database काढले जातात. पुढच्या वेळी नवीन ID मिळेल. हे खाते Play Console किंवा live app मध्ये वापरता येत नाही.

ही पद्धत कोणत्याही customer च्या database मध्ये नोंद घालत नाही. प्रत्यक्ष server साठी सर्व backend बदल आणि training_prefix migration एकत्र लागू केल्यानंतरच reviewer खाते तयार करायचे आहे. नवीन schema सह मागील ग्राहकांचा login, reports आणि मशीन चाचणी pass झाल्यावरच कंपनीच्या मंजूर database वर operator ने `tools/prepare_play_review.js` वापरावे. आधी `--check` वापरून स्थिती तपासा. `--create` ला database नाव आणि खाजगी standard input वर नवीन password लागतो. तो shell history, file, Git किंवा चॅटमध्ये लिहू नका. आधीचे review account असल्यास script त्याचा password बदलत नाही. प्रत्येक नवीन review आधी उपलब्ध training machine ID आणि account तपासा. नमुना नोंदी तयार केलेल्या तारखेच्या असतात. नवीन चाचणीसाठी योग्य reporting period वापरा.

### Privacy Policy आणि विनंत्या

- Play Console मधील सार्वजनिक URL `https://aaryainnovtech.com/p2t/privacy-policy` आहे. प्रकाशनानंतर incognito मध्ये **Happy Washroom Privacy Policy**, तारीख, संपर्क आणि deletion link तपासा. Sign-in → Policies & contact मधूनही उघडा. जुनी SmartBuddy-only policy दिसत असेल तर नवीन मजकूर अजून live नाही.
- डेटा दुरुस्ती किंवा हटवण्यासाठी `https://aaryainnovtech.com/p2t/privacy-policy#privacy-requests` वापरा. ईमेल `it@aaryainnovtech.com` आहे. कंपनीने हा पत्ता मंजूर केला आहे. सार्वजनिक आवृत्तीची व inbox ची चाचणी झाल्यावरच Console मध्ये विनंतीची सुविधा उपलब्ध असल्याचे सांगा.
- विनंती आल्यास संबंधित व्यक्ती व outlet पडताळा. Password किंवा OTP मागू नका. विनंतीत कोणती माहिती आहे ते नोंदवा. अधिकृत प्रशासकासोबत वैयक्तिक माहिती, संबंधित account, session आणि notification registration काढा किंवा दुरुस्त करा. संपूर्ण ग्राहक outlet हटवू नका. केवळ login बंद करणे म्हणजे खाते हटवणे होत नाही. कायदेशीररीत्या ठेवावी लागणारी माहिती, कारण आणि कालावधी कळवा. विनंती पूर्ण झाल्यावर पडताळून उत्तर द्या.
- Server वर `TELEMETRY_RETENTION_DAYS` नसल्यास sensor history आपोआप हटत नाही. प्रत्यक्ष सेटिंग, logs, backups, ग्राहक करार आणि हटवण्याची कार्यपद्धती कंपनीने public करण्याआधी पडताळावी. [Google User Data](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en)

### App content → Data safety · 1.0.1 चा मसुदा

**Does your app collect or share any of the required user data types? → Yes.** ही उत्तरे Android app साठी आहेत. वेब feedback form मध्ये आलेली माहिती फोनवर पाहणे आणि फोनवरून नवीन माहिती पाठवणे यात फरक आहे. Google Play वर एकाच package च्या सर्व वितरित आवृत्त्यांची तपासणी करून उत्तरे अंतिम करा.

| Play मधील data type | Collected | Required किंवा Optional | उपयोग |
| --- | --- | --- | --- |
| Personal info → User IDs | Yes | Required | Account management, App functionality. Assigned username, account व session. |
| Personal info → Phone number | Yes | Required जर कोणत्याही manager ला त्याचाच नंबर वापरणे अनिवार्य असेल | Account management, App functionality. सर्वांना स्वतंत्र username चा पर्याय असेल तरच Optional. |
| Device or other IDs | Yes | Required असा प्राथमिक अंदाज, SDK सुरू होताना प्रत्यक्ष तपासा | App functionality, Analytics. Firebase installation ID आणि ML Kit चे installation IDs. Device notifications बंद असतानाही SDK तपासा. |
| App info and performance → Diagnostics | Yes | ML Kit फक्त ऐच्छिक scan मधूनच सुरू होत असल्यास Optional | Analytics. Scanner performance, model, OS, version आणि errors. |
| App activity → App interactions | Yes | सर्व API logs आणि SDK events तपासून ठरवा | App functionality, Analytics. फीचर विनंत्या आणि scanner events. |
| App activity → In-app search history | Yes | Optional | App functionality. Feedback search शब्द server वर जातात. |
| App activity → Other user-generated content | Yes | Optional | App functionality. Machine ID, decoded QR आणि वापरकर्त्याने दिलेले setup तपशील. |
| App activity → Other actions | Yes | Optional | App functionality. Machine assignment कोणत्या manager ने केले याची नोंद. |

- **Processed ephemerally** साठी साठवलेल्या account, machine, SDK identifier आणि वापराच्या नोंदींना No. Search query आणि QR मजकूर proxy, logs किंवा backups मध्ये राहत नाही व केवळ request पुरताच memory मध्ये वापरला जातो याची खात्री झाली तरच संबंधित प्रकाराला Yes. Wi-Fi नाव साठते. Password मशीनला सेटअपसाठी पुढे जातो. कोणतेही खरे credentials नमुन्यात टाकू नका.
- **Shared** साठी hosting, Firebase, ML Kit आणि ग्राहक संस्थेशी होणारे डेटा हस्तांतरण तपासा. Google च्या service-provider किंवा वापरकर्त्याने अपेक्षितपणे सुरू केलेल्या transfer च्या अपवादांत प्रत्येक प्रवाह बसत असल्यासच No. अन्यथा संबंधित प्रकारास Shared व खरा उपयोग निवडा. जाहिरात SDK किंवा marketing flow आढळलेला नाही.
- **Encrypted in transit** साठी release app मध्ये HTTPS व secure WebSocket वापरले आहेत. अधिकृत release वर सर्व SDK चे outbound traffic आणि Wi-Fi provisioning चा server ते मशीन मार्ग तपासा. MQTT च्या प्रत्यक्ष TLS सेटिंगची खात्री झालेली नाही. सगळा डेटा सुरक्षित जातो याची खात्री होईपर्यंत Yes प्रमाणित करू नका.
- Camera व gallery फक्त QR वाचण्यासाठी ऐच्छिक आहेत. फोनवर निवडलेला fallback logo, मूळ QR फोटो व locally generated PDF app स्वतः server ला upload करत नाही. Decoded text मात्र जातो. Location, contacts किंवा photos फक्त permission दिसली म्हणून निवडू नका. IP वरून location काढत असल्यास, signed build मध्ये नवीन SDK असल्यास किंवा नवीन upload सुरू केल्यास पुन्हा तपासा.
- **Account creation** साठी app मध्ये self-signup उपलब्ध नाही. Admin आधीच manager account देतो. Console विचारल्यास बाहेर तयार झालेल्या account ने login करता येतो हे सांगा. डेटा हटवण्याची सुविधा आणि app मध्ये account तयार करता येते का हे स्वतंत्र प्रश्न आहेत.
- पुराव्यासाठी mobile मधील `ro_session.dart`, `scan.dart`, `machine_qr.dart`, `report_logo.dart`, `outlet_tools.dart`, `outlet_push.dart`, Android manifest आणि backend मधील `machineController.js`, `server.js` व `services/outletPush.js` तपासा. [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) · [Firebase](https://firebase.google.com/docs/android/play-data-disclosure) · [ML Kit](https://developers.google.com/ml-kit/android-data-disclosure)

### App content → App access · फक्त खाजगी विभाग

**All or some functionality is restricted** निवडा. या स्थानिक चाचणीतील खाते तात्पुरते आहे. प्रत्यक्ष reviewer साठी मंजूर server वर वेगळी Training Outlet व्यवस्था आधी तयार करा. साधारण customer चा account वापरू नका. खालील मजकुरात `<ID>` ऐवजी त्या server वरील training prefix च्या शेवटी `002` जोडून पूर्ण ID टाका. Login प्रत्यक्ष तपासल्याशिवाय हे submit करू नका.

- Instructions name — Happy Washroom outlet manager
- Username — `hw_play_review` (खाते तयार व पडताळल्यानंतरच)
- Password — कंपनीच्या password manager मधून फक्त Console च्या password field मध्ये भरा.
- Additional instructions साठी इंग्रजी मजकूर

> Sign in with the supplied username and password. No OTP or hardware is needed. The training outlet contains sample data. Open Machines and select the existing machine for sensor readings. Open More > Analytics and use the PDF icon to save a report. For Scan, enter <ID> in Machine ID, tap Verify machine, leave Wi-Fi blank and tap Confirm assignment. For another test, increase the last three digits by one. Each ID can be assigned once.

एकावेळी एकच session राहतो. Google review दरम्यान टीमने हे खाते वापरू नये. OTP, IP किंवा देशाचे बंधन नसलेले login बाहेरून दोनदा तपासा. Screenshots किंवा public listing मध्ये credentials वापरू नका. [Google reviewer access](https://support.google.com/googleplay/android-developer/answer/15748846?hl=en)

### बाकीचे App content आणि चाचणी

- **Ads** सध्या जाहिराती नाहीत. **Target audience** कामासाठी नियुक्त प्रौढ manager हेच ग्राहक असल्यास 18+ निवडा. **Content rating** मध्ये business utility, feedback, नेटवर्क व परवानग्यांबद्दल प्रश्नांची प्रत्यक्ष सुविधांप्रमाणे उत्तरे द्या. Rating स्वतः ठरवू नका. [App content](https://support.google.com/googleplay/android-developer/answer/9859455?hl=en)
- अंतर्गत चाचणीत नवीन install, PhonePe आवृत्तीवरील update, login, offline → network परत आल्यावर refresh, sensor readings, visits, feedback, Reports PDF व दोन्ही logos, camera नाकारल्यावर manual ID, notifications बंद/चालू आणि sign out तपासा. चुकीच्या outlet चा डेटा दिसू नये.
- Production FCM अजून बंद असल्याची शेवटची नोंद आहे. Scheduled checks चालू शकतात पण तात्काळ lock-screen delivery ची हमी देऊ नका. कोणतीही चाचणी ग्राहकाच्या खऱ्या मशीनवर करू नका.

## मागील नोंदी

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
- [ ] Flutter tests, release build आणि signing तपासा. **signed .aab**, package ID, version name आणि version code तपासा. २२ डिसेंबरची आवृत्ती `1.0.1+2` आहे. पुढच्या नवीन upload ला version code वाढवावा. [या प्रोजेक्टच्या build सूचना](README.md)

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
