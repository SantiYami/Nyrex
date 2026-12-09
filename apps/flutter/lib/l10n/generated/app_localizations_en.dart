// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Nyrex';

  @override
  String get tagline => 'Your personal toolkit';

  @override
  String get actionUnlock => 'Unlock';

  @override
  String get labelMasterPassword => 'Master password';

  @override
  String get actionLogin => 'Log in';

  @override
  String get actionRegister => 'Create account';

  @override
  String get actionLogout => 'Log out';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionSave => 'Save';

  @override
  String get actionRetry => 'Retry';

  @override
  String get labelEmail => 'Email';

  @override
  String get labelPassword => 'Password';

  @override
  String get labelConfirmPassword => 'Confirm password';

  @override
  String get labelUsername => 'Username';

  @override
  String get hintEmail => 'you@example.com';

  @override
  String get hintPassword => '••••••••';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to continue to Nyrex';

  @override
  String get loginNoAccount => 'Don\'t have an account?';

  @override
  String get registerTitle => 'Create your account';

  @override
  String get registerSubtitle => 'Join Nyrex — your data, your rules.';

  @override
  String get registerHaveAccount => 'Already have an account?';

  @override
  String get errorRequired => 'This field is required';

  @override
  String get errorInvalidEmail => 'Enter a valid email address';

  @override
  String get errorPasswordTooShort => 'Password must be at least 8 characters';

  @override
  String get errorPasswordMismatch => 'Passwords do not match';

  @override
  String get errorUnexpected => 'Something went wrong. Please try again.';

  @override
  String get errorNetworkUnavailable =>
      'Cannot reach the server. Check your connection.';

  @override
  String get errorInvalidCredentials => 'Email or password is incorrect';

  @override
  String get themeLabel => 'Theme';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get hintSearch => 'Search...';

  @override
  String get hintCommandPalette => 'Search or execute command...';

  @override
  String get hintQuickCapture =>
      'Quick capture — type a task, add !priority #tags due:date...';

  @override
  String get emptySearchTitle => 'No results';

  @override
  String get emptySearchDescription => 'Try adjusting your search query.';

  @override
  String get commandPaletteNavigate => '↑ ↓ navigate';

  @override
  String get commandPaletteSelect => '↵ select';

  @override
  String get commandPaletteGroupOther => 'OTHER';

  @override
  String get syncStatusSynced => 'SYNCED';

  @override
  String get syncStatusOffline => 'OFFLINE';

  @override
  String get syncStatusSyncing => 'Syncing...';

  @override
  String get syncIndicatorSynced => 'Synced';

  @override
  String get syncIndicatorOffline => 'Offline';

  @override
  String get syncIndicatorLocalOnly => 'Local only';

  @override
  String get syncIndicatorConflicts => 'Conflicts';

  @override
  String get actionLaunch => 'Launch';

  @override
  String get actionDeleteEntry => 'Delete Entry';

  @override
  String get labelTags => 'TAGS';

  @override
  String get labelMetadata => 'METADATA';

  @override
  String get breadcrumbVaultAll => 'VAULT  /  All entries';

  @override
  String get navHome => 'HOME';

  @override
  String get navToday => 'TODAY';

  @override
  String get navPinned => 'PINNED';

  @override
  String get navModules => 'MODULES';

  @override
  String get navViews => 'VIEWS';

  @override
  String get navProjects => 'PROJECTS';

  @override
  String get navCategories => 'CATEGORIES';

  @override
  String get navTags => 'TAGS';

  @override
  String get moduleStudio => 'Studio';

  @override
  String get moduleFocusList => 'Focus list';

  @override
  String get moduleAgenda => 'Agenda';

  @override
  String get moduleNotes => 'Notes';

  @override
  String get moduleVault => 'Vault';

  @override
  String get moduleTasks => 'Tasks';

  @override
  String get moduleFinance => 'Finance';

  @override
  String get viewToday => 'Today';

  @override
  String get viewUpcoming => 'Upcoming';

  @override
  String get viewAll => 'All';

  @override
  String get viewCompleted => 'Completed';

  @override
  String get catLogins => 'Logins';

  @override
  String get catCards => 'Cards';

  @override
  String get catSecureNotes => 'Secure notes';

  @override
  String get catSSO => 'SSO';

  @override
  String get actionQuickCapture => '+ Quick capture';

  @override
  String get actionNewEntry => '+ New entry';

  @override
  String get actionNewNote => '+ New note';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get dashSystemLabel => 'SYSTEM';

  @override
  String get dashFinancialPulse => 'FINANCIAL PULSE';

  @override
  String get dashNetWorth => 'Net Worth';

  @override
  String get dashMonthlyBurn => 'Monthly Burn';

  @override
  String get dashSavingsRate => 'Savings Rate';

  @override
  String get dashCashFlow => 'CASH FLOW';

  @override
  String get dashUnifiedAgenda => 'UNIFIED AGENDA';

  @override
  String get dashBudgetItems => 'BUDGET ITEMS';

  @override
  String get dashSavingsGoals => 'SAVINGS GOALS';

  @override
  String get dashDebtExposure => 'DEBT EXPOSURE';

  @override
  String get dashQuickActions => 'QUICK ACTIONS';

  @override
  String get dashNewNote => 'New Note';

  @override
  String get dashNewEntry => 'New Entry';

  @override
  String get dashAddTask => 'Add Task';

  @override
  String get dashLogExpense => 'Log Expense';

  @override
  String get dashFocusTasks => 'FOCUS TASKS';

  @override
  String get dashRecentNotes => 'RECENT NOTES';

  @override
  String get dashSystem => 'SYSTEM';

  @override
  String get dashStorage => 'Storage';

  @override
  String get dashSync => 'Sync';

  @override
  String get dashEncryption => 'Encryption';

  @override
  String get dashVersion => 'Version';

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
