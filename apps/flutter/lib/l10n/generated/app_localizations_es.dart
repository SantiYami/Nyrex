// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appName => 'Nyrex';

  @override
  String get tagline => 'Tu caja de herramientas personal';

  @override
  String get actionUnlock => 'Desbloquear';

  @override
  String get labelMasterPassword => 'Contraseña maestra';

  @override
  String get actionLogin => 'Iniciar sesión';

  @override
  String get actionRegister => 'Crear cuenta';

  @override
  String get actionLogout => 'Cerrar sesión';

  @override
  String get actionContinue => 'Continuar';

  @override
  String get actionCancel => 'Cancelar';

  @override
  String get actionSave => 'Guardar';

  @override
  String get actionRetry => 'Reintentar';

  @override
  String get labelEmail => 'Correo electrónico';

  @override
  String get labelPassword => 'Contraseña';

  @override
  String get labelConfirmPassword => 'Confirmar contraseña';

  @override
  String get labelUsername => 'Nombre de usuario';

  @override
  String get hintEmail => 'tu@ejemplo.com';

  @override
  String get hintPassword => '••••••••';

  @override
  String get loginTitle => 'Bienvenido de nuevo';

  @override
  String get loginSubtitle => 'Inicia sesión para continuar en Nyrex';

  @override
  String get loginNoAccount => '¿No tienes una cuenta?';

  @override
  String get registerTitle => 'Crea tu cuenta';

  @override
  String get registerSubtitle => 'Únete a Nyrex — tus datos, tus reglas.';

  @override
  String get registerHaveAccount => '¿Ya tienes una cuenta?';

  @override
  String get errorRequired => 'Este campo es obligatorio';

  @override
  String get errorInvalidEmail => 'Introduce un correo válido';

  @override
  String get errorPasswordTooShort =>
      'La contraseña debe tener al menos 8 caracteres';

  @override
  String get errorPasswordMismatch => 'Las contraseñas no coinciden';

  @override
  String get errorUnexpected => 'Algo salió mal. Inténtalo de nuevo.';

  @override
  String get errorNetworkUnavailable =>
      'No se pudo conectar con el servidor. Revisa tu conexión.';

  @override
  String get errorInvalidCredentials =>
      'El correo o la contraseña son incorrectos';

  @override
  String get themeLabel => 'Tema';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get hintSearch => 'Buscar...';

  @override
  String get hintCommandPalette => 'Buscar o ejecutar comando...';

  @override
  String get hintQuickCapture =>
      'Captura rápida — escribe una tarea, añade !prioridad #etiquetas vence:fecha...';

  @override
  String get emptySearchTitle => 'Sin resultados';

  @override
  String get emptySearchDescription => 'Intenta ajustar tu búsqueda.';

  @override
  String get commandPaletteNavigate => '↑ ↓ navegar';

  @override
  String get commandPaletteSelect => '↵ seleccionar';

  @override
  String get commandPaletteGroupOther => 'OTROS';

  @override
  String get syncStatusSynced => 'SINCRONIZADO';

  @override
  String get syncStatusOffline => 'SIN CONEXIÓN';

  @override
  String get syncStatusSyncing => 'Sincronizando...';

  @override
  String get syncIndicatorSynced => 'Sincronizado';

  @override
  String get syncIndicatorOffline => 'Sin conexión';

  @override
  String get syncIndicatorLocalOnly => 'Solo local';

  @override
  String get syncIndicatorConflicts => 'Conflictos';

  @override
  String get actionLaunch => 'Abrir';

  @override
  String get actionDeleteEntry => 'Eliminar entrada';

  @override
  String get labelTags => 'ETIQUETAS';

  @override
  String get labelMetadata => 'METADATOS';

  @override
  String get breadcrumbVaultAll => 'BÓVEDA  /  Todas las entradas';

  @override
  String get navHome => 'INICIO';

  @override
  String get navToday => 'HOY';

  @override
  String get navPinned => 'FIJADAS';

  @override
  String get navModules => 'MÓDULOS';

  @override
  String get navViews => 'VISTAS';

  @override
  String get navProjects => 'PROYECTOS';

  @override
  String get navCategories => 'CATEGORÍAS';

  @override
  String get navTags => 'ETIQUETAS';

  @override
  String get moduleStudio => 'Estudio';

  @override
  String get moduleFocusList => 'Lista de enfoque';

  @override
  String get moduleAgenda => 'Agenda';

  @override
  String get moduleNotes => 'Notas';

  @override
  String get moduleVault => 'Bóveda';

  @override
  String get moduleTasks => 'Tareas';

  @override
  String get moduleFinance => 'Finanzas';

  @override
  String get viewToday => 'Hoy';

  @override
  String get viewUpcoming => 'Próximos';

  @override
  String get viewAll => 'Todas';

  @override
  String get viewCompleted => 'Completadas';

  @override
  String get catLogins => 'Inicios de sesión';

  @override
  String get catCards => 'Tarjetas';

  @override
  String get catSecureNotes => 'Notas seguras';

  @override
  String get catSSO => 'SSO';

  @override
  String get actionQuickCapture => '+ Captura rápida';

  @override
  String get actionNewEntry => '+ Nueva entrada';

  @override
  String get actionNewNote => '+ Nueva nota';

  @override
  String get greetingMorning => 'Buenos días';

  @override
  String get greetingAfternoon => 'Buenas tardes';

  @override
  String get greetingEvening => 'Buenas noches';

  @override
  String get dashSystemLabel => 'SISTEMA';

  @override
  String get dashFinancialPulse => 'Pulso financiero';

  @override
  String get dashNetWorth => 'Patrimonio neto';

  @override
  String get dashMonthlyBurn => 'Gasto mensual';

  @override
  String get dashSavingsRate => 'Tasa de ahorro';

  @override
  String get dashCashFlow => 'Flujo de caja';

  @override
  String get dashUnifiedAgenda => 'Agenda unificada';

  @override
  String get dashBudgetItems => 'Presupuesto';

  @override
  String get dashSavingsGoals => 'Metas de ahorro';

  @override
  String get dashDebtExposure => 'Exposición a deudas';

  @override
  String get dashQuickActions => 'Acciones rápidas';

  @override
  String get dashNewNote => 'Nota nueva';

  @override
  String get dashNewEntry => 'Entrada nueva';

  @override
  String get dashAddTask => 'Agregar tarea';

  @override
  String get dashLogExpense => 'Registrar gasto';

  @override
  String get dashFocusTasks => 'Tareas de enfoque';

  @override
  String get dashRecentNotes => 'Notas recientes';

  @override
  String get dashSystem => 'Sistema';

  @override
  String get dashStorage => 'Almacenamiento';

  @override
  String get dashSync => 'Sincronización';

  @override
  String get dashEncryption => 'Cifrado';

  @override
  String get dashVersion => 'Versión';

  @override
  String get onboardingTitle => 'Workspace Initialized';

  @override
  String get onboardingSubtitle =>
      'No operations pending. Configure your environment to begin.';

  @override
  String get onboardingRunWizard => 'Run Setup Wizard';

  @override
  String get onboardingRestore => 'Restore from Account';

  @override
  String get onboardingImportData => 'Import Data';

  @override
  String get onboardingStartBlank => 'Start Blank';

  @override
  String onboardingFooter(String version) {
    return '$version · Local Encryption Active · Offline Ready';
  }

  @override
  String get emptyNotesTitle => 'No notes yet. Start writing.';

  @override
  String get emptyNotesAction => '+ New Note';

  @override
  String get emptyVaultTitle => 'Vault is empty. Add your first credential.';

  @override
  String get emptyVaultAction => '+ Add Entry';

  @override
  String get emptyTasksTitle => 'Nothing pending. Capture a task.';

  @override
  String get emptyTasksAction => '+ New Task';

  @override
  String get emptyFinanceTitle => 'No budget configured. Set up your finances.';

  @override
  String get emptyFinanceAction => 'Start Budget Wizard';

  @override
  String get wizardStepTheme => 'Theme';

  @override
  String get wizardStepPassword => 'Master Password';

  @override
  String get wizardStepNote => 'First Note';

  @override
  String get wizardStepModules => 'Modules';

  @override
  String get wizardThemeTitle => 'Choose Theme';

  @override
  String get wizardThemeSubtitle => 'Select your preferred visual style';

  @override
  String get wizardThemeDark => 'Dark';

  @override
  String get wizardThemeLight => 'Light';

  @override
  String get wizardThemeAmoled => 'AMOLED';

  @override
  String get wizardPasswordTitle => 'Set Master Password';

  @override
  String get wizardPasswordSubtitle =>
      'This password encrypts your Workspace on this device.';

  @override
  String get wizardNoteTitle => 'Create First Note';

  @override
  String get wizardNoteSubtitle =>
      'Jot down your initial thoughts or skip for later.';

  @override
  String get wizardModulesTitle => 'Enable Modules';

  @override
  String get wizardModulesSubtitle =>
      'Choose what appears in your Workspace. You can change this later in Settings.';

  @override
  String get wizardPasswordWarning =>
      'If you forget it, your data cannot be recovered.';

  @override
  String get onboardingComingLater => 'Coming later';

  @override
  String get wizardActionNext => 'Next';

  @override
  String get wizardActionBack => 'Back';

  @override
  String get wizardActionSkip => 'Skip';

  @override
  String get wizardActionFinish => 'Finish';
}
