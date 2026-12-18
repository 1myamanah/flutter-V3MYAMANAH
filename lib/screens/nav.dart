import 'package:material_ui/material_ui.dart';

enum AppPage {
  utama,
  pertubuhan,
  keahlian,
  yuran,
  mesyuarat,
  aktiviti,
  kewangan,
  aduan,
  notifikasi,
  organisasi,
  pengguna,
  backup,
  sistem,
  profil,
  tetapan,
}

extension AppPageInfo on AppPage {
  String get label {
    switch (this) {
      case AppPage.utama:
        return 'UTAMA';
      case AppPage.pertubuhan:
        return 'PERTUBUHAN';
      case AppPage.keahlian:
        return 'KEAHLIAN';
      case AppPage.yuran:
        return 'YURAN';
      case AppPage.mesyuarat:
        return 'MESYUARAT';
      case AppPage.aktiviti:
        return 'AKTIVITI';
      case AppPage.kewangan:
        return 'KEWANGAN';
      case AppPage.aduan:
        return 'ADUAN';
      case AppPage.notifikasi:
        return 'NOTIFIKASI';
      case AppPage.organisasi:
        return 'ORGANISASI';
      case AppPage.pengguna:
        return 'PENGGUNA';
      case AppPage.backup:
        return 'SANDARAN';
      case AppPage.sistem:
        return 'TETAPAN SISTEM';
      case AppPage.profil:
        return 'PROFIL';
      case AppPage.tetapan:
        return 'TETAPAN';
    }
  }

  String get title {
    switch (this) {
      case AppPage.utama:
        return 'Papan Pemuka';
      case AppPage.pertubuhan:
        return 'Pertubuhan';
      case AppPage.keahlian:
        return 'Keahlian';
      case AppPage.yuran:
        return 'Yuran';
      case AppPage.mesyuarat:
        return 'Mesyuarat';
      case AppPage.aktiviti:
        return 'Aktiviti';
      case AppPage.kewangan:
        return 'Kewangan';
      case AppPage.aduan:
        return 'Aduan';
      case AppPage.notifikasi:
        return 'Notifikasi';
      case AppPage.organisasi:
        return 'Organisasi';
      case AppPage.pengguna:
        return 'Pengguna';
      case AppPage.backup:
        return 'Sandaran & Pemulihan';
      case AppPage.sistem:
        return 'Tetapan Sistem';
      case AppPage.profil:
        return 'Profil Pengguna';
      case AppPage.tetapan:
        return 'Tetapan';
    }
  }

  IconData get icon {
    switch (this) {
      case AppPage.utama:
        return Icons.space_dashboard_rounded;
      case AppPage.pertubuhan:
        return Icons.apartment_rounded;
      case AppPage.keahlian:
        return Icons.groups_rounded;
      case AppPage.yuran:
        return Icons.payments_rounded;
      case AppPage.mesyuarat:
        return Icons.event_note_rounded;
      case AppPage.aktiviti:
        return Icons.local_activity_rounded;
      case AppPage.kewangan:
        return Icons.account_balance_wallet_rounded;
      case AppPage.aduan:
        return Icons.support_agent_rounded;
      case AppPage.notifikasi:
        return Icons.notifications_none_rounded;
      case AppPage.organisasi:
        return Icons.apartment_rounded;
      case AppPage.pengguna:
        return Icons.manage_accounts_rounded;
      case AppPage.backup:
        return Icons.settings_backup_restore_rounded;
      case AppPage.sistem:
        return Icons.admin_panel_settings_rounded;
      case AppPage.profil:
        return Icons.person_rounded;
      case AppPage.tetapan:
        return Icons.settings_rounded;
    }
  }
}

const sidebarPages = [
  AppPage.utama,
  AppPage.pertubuhan,
  AppPage.keahlian,
  AppPage.mesyuarat,
  AppPage.aktiviti,
  AppPage.kewangan,
  AppPage.aduan,
];
