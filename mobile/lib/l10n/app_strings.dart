class AppStrings {
  final String lang; // 'tk' or 'en'

  const AppStrings(this.lang);

  bool get isTk => lang == 'tk';

  String get appTitle =>
      isTk ? 'Akylly GPS Çaga Howpsuzlygy' : 'Smart GPS Child Safety';
  String get appSubtitle => isTk
      ? 'Çaga Howpsuzlyk we Ýerleşýän Ýerini Yzarlaýyş Ulgamy'
      : 'Smart GPS Safety & Location Tracker';

  // Role selector
  String get chooseMode => isTk ? 'Ulgam görnüşini saýlaň' : 'Choose App Mode';
  String get parentMode => isTk ? 'Ene-ata görnüşi' : 'Parent Mode';
  String get parentModeDesc => isTk
      ? 'Çaganyň ýerini kartada göni yzarlaň, howpsuz zolaklary we SOS habarlaryny dolandyryň.'
      : 'Track your child live on the map, manage Safe Zones, and receive SOS alerts.';
  String get childMode => isTk ? 'Çaga görnüşi' : 'Child Mode';
  String get childModeDesc => isTk
      ? 'GPS ýerleşişi ene-ata iberiň, SOS düwmesi we "Men gowy" habaryny ulanyň.'
      : 'Share live GPS location with parents, send SOS alerts, and tap "I\'m Safe".';
  String get serverUrl => isTk ? 'Serwer salgysy (Django)' : 'Backend Server URL';
  String get save => isTk ? 'Ýatda sakla' : 'Save';
  String get cancel => isTk ? 'Ýatyr' : 'Cancel';
  String get logout => isTk ? 'Çyk' : 'Log Out';

  // Auth
  String get login => isTk ? 'Giriş' : 'Sign In';
  String get register => isTk ? 'Hasap döret' : 'Create Account';
  String get username => isTk ? 'Ulanyjy ady' : 'Username';
  String get password => isTk ? 'Açar söz' : 'Password';
  String get fullName => isTk ? 'Doly ady' : 'Full Name';
  String get email => isTk ? 'E-poçta' : 'Email';
  String get phone => isTk ? 'Telefon belgisi' : 'Phone Number';
  String get demoHint => isTk
      ? 'Synag hasaby: demo_parent / demo1234'
      : 'Demo account: demo_parent / demo1234';

  // Parent tabs
  String get tabMap => isTk ? 'Karta' : 'Live Map';
  String get tabSafeZones => isTk ? 'Zolaklar' : 'Safe Zones';
  String get tabHistory => isTk ? 'Ýol taryhy' : 'History';
  String get tabAlerts => isTk ? 'Duýduryşlar' : 'Alerts';
  String get tabChildren => isTk ? 'Çagalar' : 'Children';

  // Map & Children
  String get addChild => isTk ? 'Çaga goş' : 'Add Child';
  String get childName => isTk ? 'Çaganyň ady' : 'Child Name';
  String get childAge => isTk ? 'Ýaşy' : 'Age';
  String get pairingCode => isTk ? 'Birikdiriş kody' : 'Pairing Code';
  String get paired => isTk ? 'Birikdirilen' : 'Paired';
  String get notPaired => isTk ? 'Birikdirilmedik' : 'Not paired';
  String get online => isTk ? 'Onlaýn' : 'Online';
  String get offline => isTk ? 'Oflaýn' : 'Offline';
  String get noChildren => isTk
      ? 'Entek çaga goşulmady. "+" düwmesine basyp goşuň.'
      : 'No children added yet. Tap "+" to add a child.';
  String get simulateStep => isTk ? 'Synag ädimi' : 'Demo Step';
  String get simulateSos => isTk ? 'Synag SOS' : 'Demo SOS';
  String get refresh => isTk ? 'Täzele' : 'Refresh';

  // Safe zones
  String get addSafeZone => isTk ? 'Howpsuz zolak goş' : 'Add Safe Zone';
  String get safeZoneName => isTk ? 'Zolagyň ady (mys. Öý, Mekdep)' : 'Zone Name (e.g. Home, School)';
  String get radiusMeters => isTk ? 'Radius (metr)' : 'Radius (meters)';
  String get tapMapForZone => isTk
      ? 'Täze howpsuz zolak goşmak üçin karta basyň'
      : 'Tap anywhere on the map to create a Safe Zone';
  String get insideZone => isTk ? 'Zolagyň içinde' : 'Inside zone';
  String get outsideZone => isTk ? 'Zolagyň daşynda' : 'Outside zone';
  String get noSafeZones => isTk
      ? 'Howpsuz zolak ýok. Kartadan ýa-da "+" arkaly goşuň.'
      : 'No safe zones yet. Tap the map or "+" to create one.';

  // Alerts & History
  String get markAllRead => isTk ? 'Hemmesini okaldy et' : 'Mark all read';
  String get noAlerts => isTk ? 'Häzirlikçe duýduryş ýok.' : 'No alerts yet.';
  String get noHistory => isTk
      ? 'Saýlanan sene üçin ýol taryhy tapylmady.'
      : 'No GPS route history found for the selected date.';
  String get pointsRecorded => isTk ? 'GPS nokady' : 'GPS points';

  // Child pairing & mode
  String get enterPairingCode => isTk
      ? 'Ene-ata telefonyndaky 6 belgili kody giriziň'
      : 'Enter the 6-digit code from the Parent app';
  String get pairDevice => isTk ? 'Enjamy birikdir' : 'Pair Device';
  String get trackingActive => isTk ? 'GPS yzarlama işjeň' : 'Live GPS Tracking Active';
  String get trackingPaused => isTk ? 'GPS yzarlama duruzylan' : 'GPS Tracking Paused';
  String get startTracking => isTk ? 'Yzarlamany başlat' : 'Start Tracking';
  String get stopTracking => isTk ? 'Duruz' : 'Pause';
  String get sendNow => isTk ? 'Häzir ýerini iber' : 'Send Location Now';
  String get holdForSos => isTk
      ? 'TIZ KÖMEK (SOS)\n2 sekunt basyp saklaň'
      : 'EMERGENCY SOS\nHold for 2 seconds';
  String get sosSent => isTk
      ? 'SOS duýduryşy ene-ata iberildi!'
      : 'Emergency SOS alert sent to parent!';
  String get imSafe => isTk ? 'Men gowy! (Habar iber)' : 'I\'m Safe! (Check-In)';
  String get checkInSent => isTk
      ? '"Men gowy" habary iberildi!'
      : 'Safe check-in sent to parent!';
  String get unpair => isTk ? 'Birikmäni kes' : 'Unpair Device';

  // QR Pairing
  String get scanQr => isTk ? 'QR kody skanirle (Aňsat)' : 'Scan Parent QR Code';
  String get showQr => isTk ? 'QR kody görkez' : 'Show QR Code';
  String get qrPairingHint => isTk
      ? 'Çaganyň telefony bilen şu QR kody skanirläň'
      : 'Scan this QR code from the Child device to pair instantly';
  String get orEnterCode => isTk ? 'ýa-da 6 belgili kody giriziň' : 'or enter 6-digit code manually';

  // Map Location Notes / Annotations
  String get selectedLocation => isTk ? 'Saýlanan ýer' : 'Selected Location';
  String get addLocationNote => isTk ? 'Ýere bellik goý' : 'Annotate Location';
  String get locationNoteHint => isTk
      ? 'Bellik ýazyň (mys. Awtobus duralgasy, Öý)'
      : 'Enter a note (e.g. Bus stop, Pickup point)';
  String get delete => isTk ? 'Poz' : 'Delete';
}
