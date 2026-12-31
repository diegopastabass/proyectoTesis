/// Cuenta, privacidad y plan premium (pantallas de demostración).
library;

class AccountTexts {
  const AccountTexts();

  // --- Plan y cuenta ---
  List<(String, bool)> get planRows => const [
        ('Cuestionario y plan semanal', true),
        ('Registro de fuerza, cardio y comidas', true),
        ('Código de barras', true),
        ('Progreso y control de tus datos', true),
        ('Sesiones del reloj y archivos .fit', false),
        ('Registro con inteligencia artificial', false),
        ('Alertas de fatiga y metas según tu entrenamiento', false),
        ('Red social deportiva', false),
      ];
  String get confirmWord => 'ELIMINAR';
  String get dataAndPrivacy => 'Mis datos y privacidad';
  String get yourData => 'Tus datos';
  String get birthDate => 'Fecha de nacimiento';
  String get birthDateSample => '14 mar 1997';
  String get height => 'Estatura';
  String get permissions => 'Permisos';
  String get healthConnected => 'Conectamos con Apple Salud';
  String get healthDisconnected => 'Dejamos de leer tus datos de salud';
  String get healthData => 'Datos de salud';
  String get healthDataHint => 'Sesiones, pulso y pasos de Apple Salud.';
  String get location => 'Ubicación';
  String get locationHint => 'Para grabar tus rutas con el GPS.';
  String get notificationsHint => 'Alertas de fatiga y recordatorios.';
  String get yourAccount => 'Tu cuenta';
  String get terms => 'Términos de uso y aviso legal';
  String termsAccepted(String version) => 'Versión $version aceptada';
  String get deleteAccountHint => 'Borra todos tus datos de forma definitiva.';
  String get demoNothingDeleted => 'Modo demostración: no se eliminó ningún dato.';
  String get deleteForever => 'Eliminar definitivamente';
  String get cantUndo => 'Esta acción no se puede deshacer';
  String get deletionLaw => 'Se borran tus datos de nuestros servidores, como exige la Ley N° 19.628.';
  String get whatIsDeleted => 'Qué se elimina';
  String get delWorkouts => 'Tus entrenamientos y rutinas';
  String get delMeals => 'Tus comidas, recetas y metas';
  String get delRoutes => 'Tus rutas y archivos';
  String get delPosts => 'Tus publicaciones y fotos';
  String get cancelInStore => 'Si tienes una suscripción, cancélala en tu tienda de aplicaciones: eliminar la cuenta no la cancela.';
  String get typeToConfirm => 'Escribe ELIMINAR para confirmar';
  String get seeSubscription => 'Ver mi suscripción';
  String subscribeFor(String price) => 'Contratar por $price al mes';
  String get stayFree => 'Seguir con el plan gratuito';
  String get alreadyPremium => 'Ya tienes el plan premium';
  String get allActive => 'Todas las funciones quedaron activas.';
  String get premiumPitch => 'Cruza tu entrenamiento y tu nutrición';
  String get paymentFailed => 'No se pudo completar el pago';
  String get paymentRejected => 'La tienda rechazó el pago. Sigues con el plan gratuito y no se te cobró nada.';
  String perMonth(String price) => '$price al mes';
  String get finalPrice => 'Precio final en pesos, con IVA incluido.';
  String get billedMonthly => 'Se cobra cada mes en tu tienda de aplicaciones.';
  String get cancelAnytime => 'Cancela cuando quieras.';
  String get whatsIncluded => 'Qué incluye';
  String get free => 'Gratis';
  String get premium => 'Premium';
  String get storePayment => 'Pago en la tienda';
  String get storePaymentHint => 'Aquí se abre el pago de la tienda de aplicaciones. En esta demostración no se realiza ningún cobro.';
  String get premiumMonthly => 'NutriApp Premium · mensual';
  String get simulateApproved => 'Simular pago aprobado';
  String get mySubscription => 'Mi suscripción';
  String get premiumStillActive => 'Tu plan premium sigue activo';
  String get reactivate => 'Volver a activar';
  String get toStoreHint => 'Te llevaremos a las suscripciones de tu tienda de aplicaciones para confirmar la cancelación.';
  String get goToStore => 'Ir a la tienda';
  String get cancelSubscription => 'Cancelar suscripción';
  String monthlyWithVat(String price) => '$price al mes, IVA incluido';
  String get cancelled => 'Cancelada';
  String get active => 'Activa';
  String get premiumUntil => 'Premium hasta';
  String get nextCharge => 'Próximo cobro';
  String get paidThrough => 'Se paga en';
  String get renewal => 'Renovación';
  String get renewalOff => 'Desactivada';
  String get monthly => 'Mensual';
  String get subscriptionCancelled => 'Tu suscripción quedó cancelada';
  String keepUntil(String date) => 'Mantienes todas las funciones hasta el $date. Después vuelves al plan gratuito y conservas tus datos.';
  String get cancelInStoreHint => 'La cancelación se confirma en la tienda de aplicaciones. Mantienes el plan premium hasta que termine el periodo pagado.';
  String get deleteAccount => 'Eliminar mi cuenta';
  String get premiumPlan => 'Plan premium';
}

class AccountTextsEn implements AccountTexts {
  const AccountTextsEn();

  // --- Plan y cuenta ---
  @override
  List<(String, bool)> get planRows => const [
        ('Questionnaire and weekly plan', true),
        ('Strength, cardio and meal logging', true),
        ('Barcode scanner', true),
        ('Progress and control over your data', true),
        ('Watch sessions and .fit files', false),
        ('Logging with artificial intelligence', false),
        ('Fatigue alerts and targets based on your training', false),
        ('Sports social network', false),
      ];
  @override
  String get confirmWord => 'DELETE';

  @override
  String get dataAndPrivacy => 'My data and privacy';
  @override
  String get yourData => 'Your details';
  @override
  String get birthDate => 'Date of birth';
  @override
  String get birthDateSample => 'Mar 14, 1997';
  @override
  String get height => 'Height';
  @override
  String get permissions => 'Permissions';
  @override
  String get healthConnected => 'Connected to Apple Health';
  @override
  String get healthDisconnected => 'We stopped reading your health data';
  @override
  String get healthData => 'Health data';
  @override
  String get healthDataHint => 'Workouts, heart rate and steps from Apple Health.';
  @override
  String get location => 'Location';
  @override
  String get locationHint => 'To record your routes with GPS.';
  @override
  String get notificationsHint => 'Fatigue alerts and reminders.';
  @override
  String get yourAccount => 'Your account';
  @override
  String get terms => 'Terms of use and legal notice';
  @override
  String termsAccepted(String version) => 'Version $version accepted';
  @override
  String get deleteAccountHint => 'Permanently deletes all your data.';
  @override
  String get demoNothingDeleted => 'Demo mode: no data was deleted.';
  @override
  String get deleteForever => 'Delete permanently';
  @override
  String get cantUndo => "This can't be undone";
  @override
  String get deletionLaw => "Your data is deleted from our servers, as required by Chile's Law No. 19,628.";
  @override
  String get whatIsDeleted => 'What gets deleted';
  @override
  String get delWorkouts => 'Your workouts and routines';
  @override
  String get delMeals => 'Your meals, recipes and goals';
  @override
  String get delRoutes => 'Your routes and files';
  @override
  String get delPosts => 'Your posts and photos';
  @override
  String get cancelInStore => "If you have a subscription, cancel it in your app store: deleting the account doesn't cancel it.";
  @override
  String get typeToConfirm => 'Type DELETE to confirm';
  @override
  String get seeSubscription => 'See my subscription';
  @override
  String subscribeFor(String price) => 'Subscribe for $price a month';
  @override
  String get stayFree => 'Stay on the free plan';
  @override
  String get alreadyPremium => 'You already have the premium plan';
  @override
  String get allActive => 'All features are now active.';
  @override
  String get premiumPitch => 'Bring your training and your nutrition together';
  @override
  String get paymentFailed => "The payment couldn't be completed";
  @override
  String get paymentRejected => "The store declined the payment. You're still on the free plan and nothing was charged.";
  @override
  String perMonth(String price) => '$price a month';
  @override
  String get finalPrice => 'Final price in Chilean pesos, VAT included.';
  @override
  String get billedMonthly => 'Billed every month through your app store.';
  @override
  String get cancelAnytime => 'Cancel whenever you want.';
  @override
  String get whatsIncluded => "What's included";
  @override
  String get free => 'Free';
  @override
  String get premium => 'Premium';
  @override
  String get storePayment => 'Payment in the store';
  @override
  String get storePaymentHint => "This is where the app store's payment opens. Nothing is charged in this demo.";
  @override
  String get premiumMonthly => 'NutriApp Premium · monthly';
  @override
  String get simulateApproved => 'Simulate an approved payment';
  @override
  String get mySubscription => 'My subscription';
  @override
  String get premiumStillActive => 'Your premium plan is still active';
  @override
  String get reactivate => 'Turn it back on';
  @override
  String get toStoreHint => "We'll take you to your app store's subscriptions to confirm the cancellation.";
  @override
  String get goToStore => 'Go to the store';
  @override
  String get cancelSubscription => 'Cancel subscription';
  @override
  String monthlyWithVat(String price) => '$price a month, VAT included';
  @override
  String get cancelled => 'Cancelled';
  @override
  String get active => 'Active';
  @override
  String get premiumUntil => 'Premium until';
  @override
  String get nextCharge => 'Next charge';
  @override
  String get paidThrough => 'Paid through';
  @override
  String get renewal => 'Renewal';
  @override
  String get renewalOff => 'Off';
  @override
  String get monthly => 'Monthly';
  @override
  String get subscriptionCancelled => 'Your subscription was cancelled';
  @override
  String keepUntil(String date) => 'You keep every feature until $date. After that you go back to the free plan and keep your data.';
  @override
  String get cancelInStoreHint => 'The cancellation is confirmed in the app store. You keep the premium plan until the paid period ends.';

  @override
  String get deleteAccount => 'Delete my account';
  @override
  String get premiumPlan => 'Premium plan';
}
