import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'mock_data.dart';
import 'session_store.dart';

const kApiBase = String.fromEnvironment('API_BASE', defaultValue: '/api/v1');

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.errors = const {},
    this.status,
    this.code = '',
    this.data = const {},
  });

  final String message;
  final Map<String, String> errors;
  final int? status;
  final String code;
  final Map<String, dynamic> data;

  @override
  String toString() => message;
}

class FirebaseConfig {
  const FirebaseConfig({
    this.enabled = false,
    this.projectId = '',
    this.apiKey = '',
    this.authDomain = '',
    this.appId = '',
    this.messagingSenderId = '',
    this.measurementId = '',
    this.vapidKey = '',
    this.sqlConnectServiceId = '',
    this.sqlConnectLocation = '',
    this.sqlConnectInstanceId = '',
    this.sqlConnectDatabase = '',
  });

  final bool enabled;
  final String projectId;
  final String apiKey;
  final String authDomain;
  final String appId;
  final String messagingSenderId;
  final String measurementId;
  final String vapidKey;
  final String sqlConnectServiceId;
  final String sqlConnectLocation;
  final String sqlConnectInstanceId;
  final String sqlConnectDatabase;

  Map<String, dynamic> toBridgeConfig() => {
    'projectId': projectId,
    'apiKey': apiKey,
    'authDomain': authDomain,
    'appId': appId,
    'messagingSenderId': messagingSenderId,
    'measurementId': measurementId,
    'vapidKey': vapidKey,
  };

  factory FirebaseConfig.fromJson(Map<String, dynamic> json) {
    final sql = json['sqlConnect'];
    final sqlMap = sql is Map ? sql : const {};
    return FirebaseConfig(
      enabled: json['enabled'] == true,
      projectId: _s(json['projectId']),
      apiKey: _s(json['apiKey']),
      authDomain: _s(json['authDomain']),
      appId: _s(json['appId']),
      messagingSenderId: _s(json['messagingSenderId']),
      measurementId: _s(json['measurementId']),
      vapidKey: _s(json['vapidKey']),
      sqlConnectServiceId: _s(sqlMap['serviceId']),
      sqlConnectLocation: _s(sqlMap['location']),
      sqlConnectInstanceId: _s(sqlMap['instanceId']),
      sqlConnectDatabase: _s(sqlMap['database']),
    );
  }
}

String _s(dynamic value) => value?.toString() ?? '';
int _i(dynamic value) =>
    value is num ? value.toInt() : int.tryParse(_s(value)) ?? 0;
double _d(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse(_s(value)) ?? 0;

Map<String, int> _intMap(dynamic value) {
  final out = <String, int>{};
  if (value is Map) {
    for (final entry in value.entries) {
      out[entry.key.toString()] = _i(entry.value);
    }
  }
  return out;
}

const _months = [
  'Jan',
  'Feb',
  'Mac',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Ogos',
  'Sep',
  'Okt',
  'Nov',
  'Dis',
];

String formatCount(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String formatApiDate(String raw) {
  final date = DateTime.tryParse(raw);
  if (date == null) return raw.isEmpty ? '—' : raw;
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}

int? daysUntilDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return null;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(parsed.year, parsed.month, parsed.day);
  return target.difference(today).inDays;
}

class UserFee {
  const UserFee({
    required this.id,
    required this.status,
    required this.date,
    required this.rm,
    required this.payRef,
    required this.method,
    required this.feeName,
    required this.feeIso,
  });

  final int id;
  final String status;
  final String date;
  final double rm;
  final String payRef;
  final String method;
  final String feeName;
  final String feeIso;

  bool get awaitingPayment => status == 'WAITING';

  factory UserFee.fromJson(Map<String, dynamic> json) {
    return UserFee(
      id: _i(json['id']),
      status: _s(json['status']),
      date: _s(json['date']),
      rm: json['rm'] is num
          ? (json['rm'] as num).toDouble()
          : double.tryParse(_s(json['rm'])) ?? 0,
      payRef: _s(json['pay_ref']),
      method: _s(json['method']),
      feeName: _s(json['fee_name']),
      feeIso: _s(json['fee_iso']),
    );
  }
}

class UserFeeRow {
  const UserFeeRow({
    required this.id,
    required this.status,
    required this.date,
    required this.rm,
    required this.payRef,
    required this.method,
    required this.feeName,
    required this.userId,
    required this.userName,
    required this.refNo,
    required this.mykad,
    required this.lokalitiId,
    required this.lokalitiName,
    this.lokalitiName2 = '',
    required this.lokalitiType,
  });

  final int id;
  final String status;
  final String date;
  final double rm;
  final String payRef;
  final String method;
  final String feeName;
  final int userId;
  final String userName;
  final String refNo;
  final String mykad;
  final int lokalitiId;
  final String lokalitiName;
  final String lokalitiName2;
  final String lokalitiType;

  String get lokalitiShortName =>
      lokalitiName2.isEmpty ? lokalitiName : lokalitiName2;

  String get statusLabel {
    switch (status) {
      case 'PAID':
        return 'Dibayar';
      case 'WAITING':
        return 'Menunggu';
      case 'HOLD':
        return 'Ditahan';
      default:
        return '—';
    }
  }

  String get methodLabel {
    switch (method) {
      case 'CASH':
        return 'Tunai';
      case 'FPX':
        return 'FPX';
      case 'CARD':
        return 'Kad';
      case 'E-WALLET':
        return 'E-Wallet';
      default:
        return '—';
    }
  }

  String get dateLabel => formatApiDate(date);

  factory UserFeeRow.fromJson(Map<String, dynamic> json) {
    return UserFeeRow(
      id: _i(json['id']),
      status: _s(json['status']),
      date: _s(json['date']),
      rm: json['rm'] is num
          ? (json['rm'] as num).toDouble()
          : double.tryParse(_s(json['rm'])) ?? 0,
      payRef: _s(json['pay_ref']),
      method: _s(json['method']),
      feeName: _s(json['fee_name']),
      userId: _i(json['user']),
      userName: _s(json['user_name']),
      refNo: _s(json['ref_no']),
      mykad: _s(json['mykad']),
      lokalitiId: _i(json['lokaliti']),
      lokalitiName: _s(json['lokaliti_name']),
      lokalitiName2: _s(json['lokaliti_name2']),
      lokalitiType: _s(json['lokaliti_type']),
    );
  }
}

class UserFeeList {
  const UserFeeList({required this.rows, required this.canManage});

  final List<UserFeeRow> rows;
  final bool canManage;
}

class FeePayResult {
  const FeePayResult({
    required this.paid,
    this.billCode = '',
    this.paymentUrl = '',
  });

  final int paid;
  final String billCode;
  final String paymentUrl;
}

class ProjectInfo {
  const ProjectInfo({
    required this.iso,
    required this.name,
    required this.version,
    required this.logo,
    required this.ownerName,
    required this.ownerRefNo,
    required this.ownerTel,
    required this.ownerEmail,
    required this.ownerWeb,
    required this.ownerAddress,
    this.ownerLogo = '',
    this.live = 'YES',
  });

  final String iso;
  final String name;
  final String version;
  final String logo;
  final String ownerName;
  final String ownerRefNo;
  final String ownerTel;
  final String ownerEmail;
  final String ownerWeb;
  final String ownerAddress;
  final String ownerLogo;
  final String live;

  bool get isLive => live.toUpperCase() == 'YES';

  factory ProjectInfo.fromJson(Map<String, dynamic> json) {
    return ProjectInfo(
      iso: _s(json['iso']),
      name: _s(json['name']),
      version: _s(json['version']),
      logo: _s(json['logo']),
      ownerName: _s(json['owner_name']),
      ownerRefNo: _s(json['owner_ref_no']),
      ownerTel: _s(json['owner_tel']),
      ownerEmail: _s(json['owner_email']),
      ownerWeb: _s(json['owner_web']),
      ownerAddress: _s(json['owner_address']),
      ownerLogo: _s(json['owner_logo']),
      live: _s(json['_live']).isEmpty ? 'YES' : _s(json['_live']),
    );
  }

  static const demo = ProjectInfo(
    iso: 'MYAMANAH',
    name: 'Parti Amanah Negara',
    version: 'v1.0',
    logo: '',
    ownerName: 'Parti Amanah Negara',
    ownerRefNo: 'PPM-025-14-12052018',
    ownerTel: '06-234 7788',
    ownerEmail: myAmanahEmail,
    ownerWeb: 'myamanah.my',
    ownerAddress: 'Wisma Amanah, Jalan Merdeka, 75450 Melaka',
  );
}

class SystemSettings {
  const SystemSettings({
    required this.live,
    required this.iso,
    required this.name,
    required this.version,
    this.logo = '',
    this.smtpHost = '',
    this.smtpPort = '',
    this.smtpEmail = '',
    this.ftpHost = '',
    this.ftpPort = '',
    this.ftpEncryption = '',
    this.ftpUsername = '',
    this.dbHost = '',
    this.dbName = '',
    this.dbUser = '',
    this.ivoterApiUrl = '',
    this.sisAhliV1ApiUrl = '',
    this.firebaseProjectId = '',
    this.firebaseApiKey = '',
    this.firebaseAuthDomain = '',
    this.firebaseAppId = '',
    this.firebaseSenderId = '',
    this.firebaseMeasurementId = '',
    this.firebaseVapidKey = '',
    this.firebaseServiceAccountEmail = '',
    this.sqlConnectServiceId = '',
    this.sqlConnectLocation = '',
    this.sqlConnectInstanceId = '',
    this.sqlConnectDatabase = '',
    this.hasSmtpPassw = false,
    this.hasFtpPassw = false,
    this.hasDbPassw = false,
    this.hasIvoterApiKey = false,
    this.hasSisAhliV1ApiKey = false,
    this.hasFirebaseServiceAccount = false,
    this.firebaseEnabled = false,
  });

  final String live;
  final String iso;
  final String name;
  final String version;
  final String logo;
  final String smtpHost;
  final String smtpPort;
  final String smtpEmail;
  final String ftpHost;
  final String ftpPort;
  final String ftpEncryption;
  final String ftpUsername;
  final String dbHost;
  final String dbName;
  final String dbUser;
  final String ivoterApiUrl;
  final String sisAhliV1ApiUrl;
  final String firebaseProjectId;
  final String firebaseApiKey;
  final String firebaseAuthDomain;
  final String firebaseAppId;
  final String firebaseSenderId;
  final String firebaseMeasurementId;
  final String firebaseVapidKey;
  final String firebaseServiceAccountEmail;
  final String sqlConnectServiceId;
  final String sqlConnectLocation;
  final String sqlConnectInstanceId;
  final String sqlConnectDatabase;
  final bool hasSmtpPassw;
  final bool hasFtpPassw;
  final bool hasDbPassw;
  final bool hasIvoterApiKey;
  final bool hasSisAhliV1ApiKey;
  final bool hasFirebaseServiceAccount;
  final bool firebaseEnabled;

  bool get isLive => live.toUpperCase() == 'YES';

  factory SystemSettings.fromJson(Map<String, dynamic> json) {
    return SystemSettings(
      live: _s(json['_live']).isEmpty ? 'YES' : _s(json['_live']),
      iso: _s(json['iso']),
      name: _s(json['name']),
      version: _s(json['version']),
      logo: _s(json['logo']),
      smtpHost: _s(json['smtp_host']),
      smtpPort: _s(json['smtp_port']),
      smtpEmail: _s(json['smtp_email']),
      ftpHost: _s(json['ftp_host']),
      ftpPort: _s(json['ftp_port']),
      ftpEncryption: _s(json['ftp_encryption']),
      ftpUsername: _s(json['ftp_username']),
      dbHost: _s(json['db_host']),
      dbName: _s(json['db_name']),
      dbUser: _s(json['db_user']),
      ivoterApiUrl: _s(json['ivoter_api_url']),
      sisAhliV1ApiUrl: _s(json['sisAhliV1_api_url']),
      firebaseProjectId: _s(json['firebase_project_id']),
      firebaseApiKey: _s(json['firebase_api_key']),
      firebaseAuthDomain: _s(json['firebase_auth_domain']),
      firebaseAppId: _s(json['firebase_app_id']),
      firebaseSenderId: _s(json['firebase_sender_id']),
      firebaseMeasurementId: _s(json['firebase_measurement_id']),
      firebaseVapidKey: _s(json['firebase_vapid_key']),
      firebaseServiceAccountEmail: _s(json['firebase_service_account_email']),
      sqlConnectServiceId: _s(json['sqlconnect_service_id']),
      sqlConnectLocation: _s(json['sqlconnect_location']),
      sqlConnectInstanceId: _s(json['sqlconnect_instance_id']),
      sqlConnectDatabase: _s(json['sqlconnect_database']),
      hasSmtpPassw: json['has_smtp_passw'] == true,
      hasFtpPassw: json['has_ftp_passw'] == true,
      hasDbPassw: json['has_db_passw'] == true,
      hasIvoterApiKey: json['has_ivoter_api_key'] == true,
      hasSisAhliV1ApiKey: json['has_sisAhliV1_api_key'] == true,
      hasFirebaseServiceAccount: json['has_firebase_service_account'] == true,
      firebaseEnabled: json['firebase_enabled'] == true,
    );
  }
}

class OrgStats {
  const OrgStats({
    required this.usersTotal,
    required this.active,
    required this.waiting,
    required this.hold,
    required this.inactive,
    required this.usersByType,
    required this.lokalitiTotal,
    required this.lokalitiByType,
    required this.rolesTotal,
    required this.rolesQty,
    required this.rolesFilled,
    required this.rolesVacant,
    this.membersRegistered = 0,
    this.pertubuhanTotal = 0,
    this.aktivitiTotal = 0,
    this.year = 0,
    this.pendingTransfer = 0,
    this.pendingBerhenti = 0,
    this.reportYear = 0,
    this.reportNew = const [],
    this.reportExisting = const [],
    this.demographicsTotal = 0,
    this.genderCounts = const {},
    this.ageCounts = const {},
    this.raceCounts = const {},
  });

  final int usersTotal;
  final int active;
  final int waiting;
  final int hold;
  final int inactive;
  final Map<String, int> usersByType;
  final int lokalitiTotal;
  final Map<String, int> lokalitiByType;
  final int rolesTotal;
  final int rolesQty;
  final int rolesFilled;
  final int rolesVacant;
  final int membersRegistered;
  final int pertubuhanTotal;
  final int aktivitiTotal;
  final int year;
  final int pendingTransfer;
  final int pendingBerhenti;
  final int reportYear;
  final List<int> reportNew;
  final List<int> reportExisting;
  final int demographicsTotal;
  final Map<String, int> genderCounts;
  final Map<String, int> ageCounts;
  final Map<String, int> raceCounts;

  factory OrgStats.fromJson(Map<String, dynamic> json) {
    final users = json['users'] is Map ? json['users'] as Map : const {};
    final byStatus = _intMap(users['by_status']);
    final lokaliti = json['lokaliti'] is Map
        ? json['lokaliti'] as Map
        : const {};
    final roles = json['roles'] is Map ? json['roles'] as Map : const {};
    final members = json['members'] is Map ? json['members'] as Map : const {};
    final pertubuhan = json['pertubuhan'] is Map
        ? json['pertubuhan'] as Map
        : const {};
    final aktiviti = json['aktiviti'] is Map
        ? json['aktiviti'] as Map
        : const {};
    final applications = json['applications'] is Map
        ? json['applications'] as Map
        : const {};
    final report = json['member_report'] is Map
        ? json['member_report'] as Map
        : const {};
    final demographics = json['demographics'] is Map
        ? json['demographics'] as Map
        : const {};
    List<int> intList(dynamic value) =>
        value is List ? value.map(_i).toList() : const <int>[];
    return OrgStats(
      usersTotal: _i(users['total']),
      active: byStatus['ACTIVE'] ?? 0,
      waiting: byStatus['WAITING'] ?? 0,
      hold: byStatus['HOLD'] ?? 0,
      inactive: byStatus[''] ?? 0,
      usersByType: _intMap(users['by_type']),
      lokalitiTotal: _i(lokaliti['total']),
      lokalitiByType: _intMap(lokaliti['by_type']),
      rolesTotal: _i(roles['total']),
      rolesQty: _i(roles['qty']),
      rolesFilled: _i(roles['filled']),
      rolesVacant: _i(roles['vacant']),
      membersRegistered: _i(members['registered']),
      pertubuhanTotal: _i(pertubuhan['total']),
      aktivitiTotal: _i(aktiviti['total']),
      year: _i(aktiviti['year']),
      pendingTransfer: _i(applications['transfer']),
      pendingBerhenti: _i(applications['berhenti']),
      reportYear: _i(report['year']),
      reportNew: intList(report['new']),
      reportExisting: intList(report['existing']),
      demographicsTotal: _i(demographics['total']),
      genderCounts: _intMap(demographics['gender']),
      ageCounts: _intMap(demographics['age']),
      raceCounts: _intMap(demographics['race']),
    );
  }
}

class UserPage {
  const UserPage({
    required this.users,
    required this.total,
    required this.counts,
  });

  final List<LiveUser> users;
  final int total;
  final Map<String, int> counts;
}

class LiveUser {
  const LiveUser({
    required this.id,
    required this.refNo,
    required this.name,
    required this.email,
    required this.tel,
    required this.mykad,
    required this.address,
    required this.type,
    required this.status,
    this.avatar = '',
    this.stateId = 0,
    this.roleName,
    this.lokalitiName,
    this.lokalitiName2 = '',
    this.lokalitiType,
    this.kawasanName = '',
    this.kawasanType = '',
    this.dateStart,
    this.faceRegisteredAt,
    this.feeName = '',
    this.feeRm = 0,
    this.feeDate,
    this.transferName = '',
    this.transferType = '',
    this.transferDate,
    this.transferExcuse = '',
    this.berhentiDate,
    this.berhentiExcuse = '',
  });

  final int id;
  final String refNo;
  final String name;
  final String email;
  final String tel;
  final String mykad;
  final String address;
  final String type;
  final String status;
  final String avatar;
  final int stateId;
  final String? roleName;
  final String? lokalitiName;
  final String lokalitiName2;
  final String? lokalitiType;
  final String kawasanName;
  final String kawasanType;
  final String? dateStart;
  final String? faceRegisteredAt;
  final String feeName;
  final double feeRm;
  final String? feeDate;
  final String transferName;
  final String transferType;
  final String? transferDate;
  final String transferExcuse;
  final String? berhentiDate;
  final String berhentiExcuse;

  factory LiveUser.fromJson(Map<String, dynamic> json) {
    String? opt(dynamic value) {
      final text = _s(value);
      return text.isEmpty ? null : text;
    }

    return LiveUser(
      id: _i(json['id']),
      refNo: _s(json['ref_no']),
      name: _s(json['name']),
      email: _s(json['email']),
      tel: _s(json['tel']),
      mykad: _s(json['mykad']),
      address: _s(json['address']),
      type: _s(json['type']),
      status: _s(json['status']),
      avatar: _s(json['avatar']),
      stateId: _i(json['state_id']),
      roleName: opt(json['role_name']),
      lokalitiName: opt(json['lokaliti_name']),
      lokalitiName2: _s(json['lokaliti_name2']),
      lokalitiType: opt(json['lokaliti_type']),
      kawasanName: _s(json['kawasan_name']),
      kawasanType: _s(json['kawasan_type']),
      dateStart: opt(json['date_start']),
      faceRegisteredAt: opt(json['face_registered_at']),
      feeName: _s(json['fee_name']),
      feeRm: _d(json['fee_rm']),
      feeDate: opt(json['fee_date']),
      transferName: _s(json['transfer_name']),
      transferType: _s(json['transfer_type']),
      transferDate: opt(json['transfer_date']),
      transferExcuse: _s(json['transfer_excuse']),
      berhentiDate: opt(json['berhenti_date']),
      berhentiExcuse: _s(json['berhenti_excuse']),
    );
  }

  String get lokalitiShortName {
    final name = lokalitiName ?? '';
    return lokalitiName2.isEmpty ? name : lokalitiName2;
  }

  bool get isTeamManagement =>
      type == 'ADMIN' || type == 'MANAGER' || type == 'STAFF';

  String get typeLabel {
    switch (type) {
      case 'ADMIN':
        return 'Pentadbir';
      case 'MANAGER':
        return 'Pengurus';
      case 'STAFF':
        return 'Kakitangan';
      default:
        return 'Ahli';
    }
  }

  String get statusLabel {
    switch (status) {
      case 'ACTIVE':
        return 'Aktif';
      case 'WAITING':
        return 'Menunggu';
      case 'HOLD':
        return 'Ditahan';
      default:
        return 'Tidak Aktif';
    }
  }

  String get joinedLabel => formatApiDate(dateStart ?? '');

  bool get hasFee => feeName.isNotEmpty || feeDate != null;

  String get feeLabel =>
      '${feeName.isEmpty ? 'Yuran' : feeName} : RM ${feeRm.toStringAsFixed(2)}';

  String get feeDateLabel =>
      (feeDate ?? '').isEmpty ? '' : formatApiDate(feeDate!);

  bool get hasTransfer => transferName.isNotEmpty || transferDate != null;

  String get transferDateLabel =>
      (transferDate ?? '').isEmpty ? '' : formatApiDate(transferDate!);

  bool get hasBerhenti => berhentiDate != null;

  String get berhentiDateLabel =>
      (berhentiDate ?? '').isEmpty ? '' : formatApiDate(berhentiDate!);

  bool get hasFace => (faceRegisteredAt ?? '').isNotEmpty;

  String get faceRegisteredLabel =>
      hasFace ? formatApiDate(faceRegisteredAt!) : 'Belum direkod';

  Member toMember() {
    return Member(
      id: id,
      address: address,
      name: name,
      memberNo: refNo,
      ic: mykad,
      email: email,
      phone: tel,
      locality: lokalitiName ?? '—',
      state: lokalitiType ?? '',
      status: statusLabel,
      feeStatus: '—',
      joined: joinedLabel,
      photoUrl: avatarPhotoUrl(avatar) ?? facePhotoUrl(id, faceRegisteredAt),
      typeLabel: typeLabel,
      role: roleName ?? '',
      stateId: stateId,
    );
  }
}

Uri resolveApiUri(String url) {
  final uri = Uri.parse(url);
  if (uri.hasScheme) return uri;
  final base = Uri.base;
  if ((base.scheme == 'http' || base.scheme == 'https') &&
      base.host.isNotEmpty) {
    return base.resolve(url);
  }
  return Uri.parse('https://myamanah.amanahnegara.my').resolve(url);
}

String? avatarPhotoUrl(String avatar) {
  final file = avatar.trim();
  if (file.isEmpty || file == 'user_avatar.webp') return null;
  return '$kApiBase/upload/avatar/$file';
}

String signedApiUrl(String url) {
  final token = AppSession.instance.token;
  if (token == null || token.isEmpty) return url;
  final sep = url.contains('?') ? '&' : '?';
  return '$url${sep}token=${Uri.encodeQueryComponent(token)}';
}

String? facePhotoUrl(int userId, String? registeredAt) {
  if (userId <= 0 || registeredAt == null || registeredAt.isEmpty) return null;
  return signedApiUrl(
    '$kApiBase/face-photo?user=$userId&v=${Uri.encodeQueryComponent(registeredAt)}',
  );
}

class AduanInfo {
  const AduanInfo({
    required this.id,
    required this.refNo,
    required this.type,
    required this.status,
    required this.urgency,
    required this.date,
    required this.note,
    required this.complainant,
    required this.officer,
    this.pic = 0,
    this.attach = '',
  });

  final int id;
  final String refNo;
  final String type;
  final String status;
  final String urgency;
  final String date;
  final String note;
  final String complainant;
  final String officer;
  final int pic;
  final String attach;

  String get attachUrl => signedApiUrl('$kApiBase/upload/aduan/$attach');

  factory AduanInfo.fromJson(Map<String, dynamic> json) {
    return AduanInfo(
      id: _i(json['id']),
      refNo: _s(json['ref_no']),
      type: _s(json['type']),
      status: _s(json['status']),
      urgency: _s(json['urgency']),
      date: _s(json['date']),
      note: _s(json['note']),
      complainant: _s(json['complainant']),
      officer: _s(json['officer']),
      pic: _i(json['pic']),
      attach: _s(json['attach']),
    );
  }

  String get typeLabel {
    switch (type) {
      case 'TERBUKA':
        return 'Terbuka';
      case 'SYSTEM':
        return 'Sistem';
      case 'DISPLIN':
        return 'Disiplin';
      case 'ORGANISASI':
        return 'Organisasi';
      default:
        return type;
    }
  }

  String get statusLabel {
    switch (status) {
      case 'NEW':
        return 'Baharu';
      case 'ON PROGRESS':
        return 'Dalam Tindakan';
      case 'COMPLETED':
        return 'Selesai';
      case 'HOLD':
        return 'Ditahan';
      default:
        return status;
    }
  }

  String get urgencyLabel {
    switch (urgency) {
      case 'NORMAL':
        return 'Sederhana';
      case 'URGENT':
        return 'Tinggi';
      case 'EMERGENCY':
        return 'Mendesak';
      default:
        return '—';
    }
  }

  String get dateLabel => formatApiDate(date);

  int? get daysInSystem => daysInSystemFrom(date);

  String get title {
    final line = note.split('\n').first.trim();
    return line.isEmpty ? 'Aduan tanpa butiran' : line;
  }

  Complaint toComplaint() {
    return Complaint(
      id: id,
      ref: refNo,
      title: title,
      type: typeLabel,
      complainant: complainant.isEmpty ? '—' : complainant,
      date: dateLabel,
      priority: urgencyLabel,
      status: statusLabel,
      officer: officer.isEmpty ? 'Belum ditugaskan' : officer,
      pic: pic,
      attach: attach,
      dateRaw: date,
    );
  }
}

class NotiInfo {
  const NotiInfo({
    required this.id,
    required this.refNo,
    required this.type,
    required this.title,
    required this.note,
    required this.date,
    this.sender = '',
    this.recipients = 0,
    this.readCount = 0,
    this.sent = '',
    this.readAt = '',
  });

  final int id;
  final String refNo;
  final String type;
  final String title;
  final String note;
  final String date;
  final String sender;
  final int recipients;
  final int readCount;
  final String sent;
  final String readAt;

  bool get read => readAt.isNotEmpty;

  factory NotiInfo.fromJson(Map<String, dynamic> json) {
    return NotiInfo(
      id: _i(json['id']),
      refNo: _s(json['ref_no']),
      type: _s(json['type']),
      title: _s(json['title']),
      note: _s(json['note']),
      date: _s(json['date']),
      sender: _s(json['sender']),
      recipients: _i(json['recipients']),
      readCount: _i(json['read_count']),
      sent: _s(json['sent']),
      readAt: _s(json['read_at']),
    );
  }

  String get typeLabel {
    switch (type) {
      case 'ANN':
        return 'Pengumuman';
      case 'SYSTEM':
        return 'Sistem';
      case 'TINDAKAN':
        return 'Tindakan';
      case 'PENA PIMPINAN':
        return 'Pena Pimpinan';
      default:
        return type;
    }
  }

  String get dateLabel => formatApiDate(date);
}

class NotiSendInfo {
  const NotiSendInfo({
    required this.id,
    required this.userId,
    required this.name,
    required this.email,
    required this.sent,
    required this.readAt,
  });

  final int id;
  final int userId;
  final String name;
  final String email;
  final String sent;
  final String readAt;

  bool get read => readAt.isNotEmpty;

  factory NotiSendInfo.fromJson(Map<String, dynamic> json) {
    return NotiSendInfo(
      id: _i(json['id']),
      userId: _i(json['user']),
      name: _s(json['name']),
      email: _s(json['email']),
      sent: _s(json['sent']),
      readAt: _s(json['read_at']),
    );
  }
}

class NotiDetail {
  const NotiDetail({required this.notification, required this.sends});

  final NotiInfo notification;
  final List<NotiSendInfo> sends;
}

class AduanReply {
  const AduanReply({
    required this.id,
    required this.date,
    required this.note,
    required this.user,
  });

  final int id;
  final String date;
  final String note;
  final String user;

  factory AduanReply.fromJson(Map<String, dynamic> json) {
    return AduanReply(
      id: _i(json['id']),
      date: _s(json['date']),
      note: _s(json['note']),
      user: _s(json['user']),
    );
  }

  String get dateLabel {
    final parsed = DateTime.tryParse(date);
    if (parsed == null) return formatApiDate(date);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${formatApiDate(date)} · ${two(parsed.hour)}:${two(parsed.minute)}';
  }
}

class AduanDetail {
  const AduanDetail({required this.complaint, required this.replies});

  final AduanInfo complaint;
  final List<AduanReply> replies;
}

class LokalitiInfo {
  const LokalitiInfo({
    required this.id,
    required this.name,
    required this.typeName,
    required this.rosRef,
    this.name2 = '',
    this.iso = '',
    this.tel = '',
    this.email = '',
    this.address = '',
    this.parentId = 0,
    this.parentName,
    this.parentName2 = '',
    this.typeId = 0,
    required this.holders,
    this.ahli = 0,
    this.pimpinan = 0,
  });

  final int id;
  final String name;
  final String typeName;
  final String rosRef;
  final String name2;
  final String iso;
  final String tel;
  final String email;
  final String address;
  final int parentId;
  final String? parentName;
  final String parentName2;
  final int typeId;
  final int holders;
  final int ahli;
  final int pimpinan;

  String get shortName => name2.isEmpty ? name : name2;

  String get parentShortName =>
      parentName2.isEmpty ? (parentName ?? '') : parentName2;

  factory LokalitiInfo.fromJson(Map<String, dynamic> json) {
    final parent = _s(json['parent_name']);
    return LokalitiInfo(
      id: _i(json['id']),
      name: _s(json['name']),
      typeName: _s(json['type_name']),
      rosRef: _s(json['ros_ref']),
      name2: _s(json['name2']),
      iso: _s(json['iso']),
      tel: _s(json['tel']),
      email: _s(json['email']),
      address: _s(json['address']),
      parentId: _i(json['parent']),
      parentName: parent.isEmpty ? null : parent,
      parentName2: _s(json['parent_name2']),
      typeId: _i(json['type']),
      holders: _i(json['holders']),
      ahli: _i(json['ahli']),
      pimpinan: _i(json['pimpinan']),
    );
  }
}

class LokalitiPerson {
  const LokalitiPerson({
    required this.userId,
    required this.name,
    required this.email,
    required this.tel,
    required this.roleName,
    required this.status,
    required this.dateStart,
    this.roleId = 0,
  });

  final int userId;
  final String name;
  final String email;
  final String tel;
  final String roleName;
  final String status;
  final String dateStart;
  final int roleId;

  factory LokalitiPerson.fromJson(Map<String, dynamic> json) {
    return LokalitiPerson(
      userId: _i(json['user']),
      name: _s(json['name']),
      email: _s(json['email']),
      tel: _s(json['tel']),
      roleName: _s(json['role_name']),
      status: _s(json['status']),
      dateStart: _s(json['date_start']),
      roleId: _i(json['role']),
    );
  }

  String get statusLabel {
    switch (status) {
      case 'ACTIVE':
        return 'Aktif';
      case 'WAITING':
        return 'Menunggu';
      case 'HOLD':
        return 'Ditahan';
      default:
        return '—';
    }
  }

  String get dateLabel => formatApiDate(dateStart);
}

class LokalitiDetailInfo {
  const LokalitiDetailInfo({required this.lokaliti, required this.people});

  final LokalitiInfo lokaliti;
  final List<LokalitiPerson> people;
}

class LokalitiProfile {
  const LokalitiProfile({
    this.lokaliti,
    this.setiausaha,
    this.pending,
    this.lokalitis = const [],
  });

  final LokalitiProfileInfo? lokaliti;
  final SetiausahaInfo? setiausaha;
  final LokalitiPendingInfo? pending;
  final List<LokalitiMembership> lokalitis;

  factory LokalitiProfile.fromJson(Map<String, dynamic> json) {
    final lok = json['lokaliti'];
    final sec = json['setiausaha'];
    final pend = json['pending'];
    final list = json['lokalitis'];
    return LokalitiProfile(
      lokaliti: lok is Map<String, dynamic>
          ? LokalitiProfileInfo.fromJson(lok)
          : null,
      setiausaha: sec is Map<String, dynamic>
          ? SetiausahaInfo.fromJson(sec)
          : null,
      pending: pend is Map<String, dynamic>
          ? LokalitiPendingInfo.fromJson(pend)
          : null,
      lokalitis: [
        if (list is List)
          for (final item in list)
            if (item is Map<String, dynamic>) LokalitiMembership.fromJson(item),
      ],
    );
  }
}

class IvoterRecord {
  const IvoterRecord({
    required this.name,
    required this.kpBaru,
    required this.tarikhLahir,
    this.votingInfo = const [],
    this.lokaliti = const [],
    this.culaans = const [],
  });

  final String name;
  final String kpBaru;
  final String tarikhLahir;
  final List<IvoterVotingInfo> votingInfo;
  final List<IvoterLocality> lokaliti;
  final List<IvoterCulaan> culaans;

  factory IvoterRecord.fromJson(Map<String, dynamic> json) {
    return IvoterRecord(
      name: _s(json['name']).trim(),
      kpBaru: _s(json['kp_baru']).trim(),
      tarikhLahir: _s(json['tarikh_lahir']).trim(),
      votingInfo: [
        for (final item in _mapList(json['voting_info']))
          IvoterVotingInfo.fromJson(item),
      ],
      lokaliti: [
        for (final item in _mapList(json['lokaliti_voter']))
          IvoterLocality.fromJson(item),
      ],
      culaans: [
        for (final item in _mapList(json['culaan']))
          IvoterCulaan.fromJson(item),
      ],
    );
  }
}

Map<String, dynamic> _firstMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  if (value is List) {
    for (final item in value) {
      if (item is Map) return Map<String, dynamic>.from(item);
    }
  }
  return const {};
}

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

class IvoterVotingInfo {
  const IvoterVotingInfo({
    required this.noRumah,
    required this.noSiri,
    required this.noSaluran,
    required this.pmId,
  });

  final String noRumah;
  final String noSiri;
  final String noSaluran;
  final String pmId;

  bool get isEmpty =>
      noRumah.isEmpty && noSiri.isEmpty && noSaluran.isEmpty && pmId.isEmpty;

  factory IvoterVotingInfo.fromJson(Map<String, dynamic> json) {
    return IvoterVotingInfo(
      noRumah: _s(json['no_rumah']).trim(),
      noSiri: _s(json['no_siri']).trim(),
      noSaluran: _s(json['no_saluran']).trim(),
      pmId: _s(json['pm_id']).trim(),
    );
  }
}

class IvoterLocality {
  const IvoterLocality({
    required this.lokalitiName,
    required this.lokalitiKod,
    required this.dmName,
    required this.dmKod,
    required this.dunName,
    required this.dunKod,
    required this.parlimenName,
    required this.parlimenKod,
    required this.negeriName,
  });

  final String lokalitiName;
  final String lokalitiKod;
  final String dmName;
  final String dmKod;
  final String dunName;
  final String dunKod;
  final String parlimenName;
  final String parlimenKod;
  final String negeriName;

  factory IvoterLocality.fromJson(Map<String, dynamic> json) {
    final lok = _firstMap(json['lokaliti_id']);
    final dm = _firstMap(lok['dm_id']);
    final dun = _firstMap(dm['dun_id']);
    final parlimen = _firstMap(dun['parlimen_id']);
    final negeri = _firstMap(parlimen['negeri_id']);
    return IvoterLocality(
      lokalitiName: _s(lok['name']).trim(),
      lokalitiKod: _s(lok['kod_lokaliti']).trim(),
      dmName: _s(dm['name']).trim(),
      dmKod: _s(dm['kod_dm']).trim(),
      dunName: _s(dun['name']).trim(),
      dunKod: _s(dun['kod_dun']).trim(),
      parlimenName: _s(parlimen['name']).trim(),
      parlimenKod: _s(parlimen['kod_parlimen']).trim(),
      negeriName: _s(negeri['name']).trim(),
    );
  }
}

class IvoterCulaan {
  const IvoterCulaan({required this.statuses, required this.nota});

  final List<String> statuses;
  final String nota;

  factory IvoterCulaan.fromJson(Map<String, dynamic> json) {
    return IvoterCulaan(
      statuses: [
        for (final item in _mapList(json['status_culaan_id']))
          if (_s(item['name']).trim().isNotEmpty) _s(item['name']).trim(),
      ],
      nota: _s(json['nota']).trim(),
    );
  }
}

class LokalitiMembership {
  const LokalitiMembership({
    required this.id,
    required this.name,
    this.name2 = '',
    required this.iso,
    required this.typeName,
    required this.roleName,
    required this.status,
  });

  final int id;
  final String name;
  final String name2;
  final String iso;
  final String typeName;
  final String roleName;
  final String status;

  factory LokalitiMembership.fromJson(Map<String, dynamic> json) {
    return LokalitiMembership(
      id: _i(json['id']),
      name: _s(json['name']),
      name2: _s(json['name2']),
      iso: _s(json['iso']),
      typeName: _s(json['type_name']),
      roleName: _s(json['role_name']),
      status: _s(json['status']),
    );
  }
}

class LokalitiPendingInfo {
  const LokalitiPendingInfo({required this.name, required this.date});

  final String name;
  final String date;

  factory LokalitiPendingInfo.fromJson(Map<String, dynamic> json) {
    return LokalitiPendingInfo(name: _s(json['name']), date: _s(json['date']));
  }
}

class GoogleStatus {
  const GoogleStatus({required this.enabled, required this.clientId});

  final bool enabled;
  final String clientId;
}

class FaceEnrollment {
  const FaceEnrollment({required this.registeredAt, required this.samples});

  final String registeredAt;
  final int samples;
}

class LokalitiProfileInfo {
  const LokalitiProfileInfo({
    required this.id,
    required this.name,
    required this.iso,
    required this.typeName,
    required this.tel,
    required this.email,
    required this.address,
  });

  final int id;
  final String name;
  final String iso;
  final String typeName;
  final String tel;
  final String email;
  final String address;

  factory LokalitiProfileInfo.fromJson(Map<String, dynamic> json) {
    return LokalitiProfileInfo(
      id: _i(json['id']),
      name: _s(json['name']),
      iso: _s(json['iso']),
      typeName: _s(json['type_name']),
      tel: _s(json['tel']),
      email: _s(json['email']),
      address: _s(json['address']),
    );
  }
}

class SetiausahaInfo {
  const SetiausahaInfo({
    required this.id,
    required this.name,
    required this.tel,
    required this.email,
    required this.roleName,
    required this.faceRegisteredAt,
  });

  final int id;
  final String name;
  final String tel;
  final String email;
  final String roleName;
  final String faceRegisteredAt;

  factory SetiausahaInfo.fromJson(Map<String, dynamic> json) {
    return SetiausahaInfo(
      id: _i(json['id']),
      name: _s(json['name']),
      tel: _s(json['tel']),
      email: _s(json['email']),
      roleName: _s(json['role_name']),
      faceRegisteredAt: _s(json['face_registered_at']),
    );
  }
}

class RoleInfo {
  const RoleInfo({
    required this.id,
    required this.name,
    required this.typeName,
    required this.lokalitiType,
    required this.qty,
    required this.filled,
    required this.vacant,
  });

  final int id;
  final String name;
  final String typeName;
  final int lokalitiType;
  final int qty;
  final int filled;
  final int vacant;

  factory RoleInfo.fromJson(Map<String, dynamic> json) {
    return RoleInfo(
      id: _i(json['id']),
      name: _s(json['name']),
      typeName: _s(json['type_name']),
      lokalitiType: _i(json['lokaliti_type']),
      qty: _i(json['qty_vacant']),
      filled: _i(json['filled']),
      vacant: _i(json['vacant']),
    );
  }
}

class PimpinanPick {
  const PimpinanPick({required this.user, required this.role});

  final int user;
  final int role;
}

class StateInfo {
  const StateInfo({required this.id, required this.code, required this.name});

  final int id;
  final String code;
  final String name;

  factory StateInfo.fromJson(Map<String, dynamic> json) {
    return StateInfo(
      id: _i(json['id']),
      code: _s(json['code']),
      name: _s(json['name']),
    );
  }

  String get label {
    switch (name) {
      case 'N.SEMBILAN':
        return 'Negeri Sembilan';
      case 'P.PINANG':
        return 'Pulau Pinang';
      case 'W.P.KUALA LUMPUR':
        return 'WP Kuala Lumpur';
      case 'W.P.PUTRAJAYA':
        return 'WP Putrajaya';
      case 'W.P.LABUAN':
        return 'WP Labuan';
      default:
        return name
            .split(' ')
            .map(
              (word) => word.isEmpty
                  ? word
                  : word[0].toUpperCase() + word.substring(1).toLowerCase(),
            )
            .join(' ');
    }
  }
}

class FeeInfo {
  const FeeInfo({
    required this.id,
    required this.iso,
    required this.name,
    required this.rm,
  });

  final int id;
  final String iso;
  final String name;
  final double rm;

  factory FeeInfo.fromJson(Map<String, dynamic> json) {
    return FeeInfo(
      id: _i(json['id']),
      iso: _s(json['iso']),
      name: _s(json['name']),
      rm: double.tryParse(_s(json['rm'])) ?? 0,
    );
  }

  String get amountLabel => 'RM${rm.toStringAsFixed(2)}';
}

class FeeMemberInfo {
  const FeeMemberInfo({
    required this.id,
    required this.name,
    required this.mykad,
    required this.refNo,
    required this.lokalitiName,
  });

  final int id;
  final String name;
  final String mykad;
  final String refNo;
  final String lokalitiName;

  factory FeeMemberInfo.fromJson(Map<String, dynamic> json) {
    return FeeMemberInfo(
      id: _i(json['id']),
      name: _s(json['name']),
      mykad: _s(json['mykad']),
      refNo: _s(json['ref_no']),
      lokalitiName: _s(json['lokaliti_name']),
    );
  }
}

class ActivityAttendee {
  const ActivityAttendee({
    required this.name,
    required this.date,
    this.id = 0,
    this.fees = 0,
    this.user = 0,
    this.faceRegisteredAt = '',
    this.status = '',
    this.excuse = '',
    this.payMethod = '',
    this.payRef = '',
  });

  final String name;
  final String date;
  final int id;
  final double fees;
  final int user;
  final String faceRegisteredAt;
  final String status;
  final String excuse;
  final String payMethod;
  final String payRef;

  factory ActivityAttendee.fromJson(Map<String, dynamic> json) {
    return ActivityAttendee(
      name: _s(json['name']),
      date: _s(json['date']),
      id: _i(json['id']),
      fees: double.tryParse(_s(json['fees'])) ?? 0,
      user: _i(json['user']),
      faceRegisteredAt: _s(json['face_registered_at']),
      status: _s(json['status']),
      excuse: _s(json['excuse']),
      payMethod: _s(json['pay_method']),
      payRef: _s(json['pay_ref']),
    );
  }

  String get statusLabel {
    switch (status) {
      case 'HADIR':
        return 'Hadir';
      case 'TIDAK HADIR':
        return 'Tidak Hadir';
      case 'MAYBE':
        return 'Mungkin';
      default:
        return '—';
    }
  }

  String get payMethodLabel => activityPayMethodLabel(payMethod);
}

class ActivityTypeInfo {
  const ActivityTypeInfo({
    required this.id,
    required this.iso,
    required this.name,
    this.group = '',
    this.qtyPerwakilan = 0,
    this.dayCalmdown,
  });

  final int id;
  final String iso;
  final String name;
  final String group;
  final int qtyPerwakilan;
  final int? dayCalmdown;

  factory ActivityTypeInfo.fromJson(Map<String, dynamic> json) {
    return ActivityTypeInfo(
      id: _i(json['id']),
      iso: _s(json['iso']),
      name: _s(json['name']),
      group: _s(json['type']),
      qtyPerwakilan: _i(json['qty_perwakilan']),
      dayCalmdown: json['day_calmdown'] == null
          ? null
          : _i(json['day_calmdown']),
    );
  }
}

class ActivityPerwakilanInfo {
  const ActivityPerwakilanInfo({
    required this.id,
    required this.lokaliti,
    required this.lokalitiName,
    required this.people,
    required this.name,
    this.mykad = '',
    this.regDate = '',
    this.approveDate = '',
  });

  final int id;
  final int lokaliti;
  final String lokalitiName;
  final int people;
  final String name;
  final String mykad;
  final String regDate;
  final String approveDate;

  factory ActivityPerwakilanInfo.fromJson(Map<String, dynamic> json) {
    return ActivityPerwakilanInfo(
      id: _i(json['id']),
      lokaliti: _i(json['lokaliti']),
      lokalitiName: _s(json['lokaliti_name']),
      people: _i(json['people']),
      name: _s(json['name']),
      mykad: _s(json['mykad']),
      regDate: _s(json['reg_date']),
      approveDate: _s(json['approve_date']),
    );
  }
}

class ActivityAgendaInfo {
  const ActivityAgendaInfo({
    required this.id,
    required this.agenda,
    required this.title,
    required this.sort,
    this.wajibCadangSokong = false,
    this.wajibPerwakilan,
    this.result = '',
    this.pencadang = 0,
    this.pencadangName = '',
    this.penyokong = 0,
    this.penyokongName = '',
    this.qtyPerwakilan = 0,
    this.perwakilan = const [],
  });

  final int id;
  final int agenda;
  final String title;
  final int sort;
  final bool wajibCadangSokong;
  final int? wajibPerwakilan;
  final String result;
  final int pencadang;
  final String pencadangName;
  final int penyokong;
  final String penyokongName;
  final int qtyPerwakilan;
  final List<ActivityPerwakilanInfo> perwakilan;

  factory ActivityAgendaInfo.fromJson(Map<String, dynamic> json) {
    final reps = json['perwakilan'];
    final wajibPw = json['wajib_perwakilan'];
    final wajibPwQty = wajibPw == null ? 0 : _i(wajibPw);
    return ActivityAgendaInfo(
      id: _i(json['id']),
      agenda: _i(json['agenda']),
      title: _s(json['title']),
      sort: _i(json['sort']),
      wajibCadangSokong: json['wajib_cadang_sokong'] == true,
      wajibPerwakilan: wajibPwQty > 0 ? wajibPwQty : null,
      result: _s(json['result']),
      pencadang: _i(json['pencadang']),
      pencadangName: _s(json['pencadang_name']),
      penyokong: _i(json['penyokong']),
      penyokongName: _s(json['penyokong_name']),
      qtyPerwakilan: _i(json['qty_perwakilan']),
      perwakilan: reps is List
          ? [
              for (final row in reps)
                if (row is Map<String, dynamic>)
                  ActivityPerwakilanInfo.fromJson(row),
            ]
          : const [],
    );
  }
}

class ActivityMeetingPerwakilanInfo {
  const ActivityMeetingPerwakilanInfo({
    required this.id,
    required this.activity,
    required this.lokaliti,
    required this.people,
    required this.name,
    this.mykad = '',
    this.tel = '',
    this.email = '',
    this.avatar = '',
    this.faceRegisteredAt = '',
    this.lokalitiName = '',
    this.lokalitiNameFull = '',
    this.roleName = '',
    this.source = 'AHLI',
    this.regDate = '',
  });

  final int id;
  final int activity;
  final int lokaliti;
  final int people;
  final String name;
  final String mykad;
  final String tel;
  final String email;
  final String avatar;
  final String faceRegisteredAt;
  final String lokalitiName;
  final String lokalitiNameFull;
  final String roleName;
  final String source;
  final String regDate;

  bool get isPimpinan => source.toUpperCase() == 'PIMPINAN';

  String? get photoUrl =>
      facePhotoUrl(people, faceRegisteredAt) ?? avatarPhotoUrl(avatar);

  factory ActivityMeetingPerwakilanInfo.fromJson(Map<String, dynamic> json) {
    return ActivityMeetingPerwakilanInfo(
      id: _i(json['id']),
      activity: _i(json['activity']),
      lokaliti: _i(json['lokaliti']),
      people: _i(json['people']),
      name: _s(json['name']),
      mykad: _s(json['mykad']),
      tel: _s(json['tel']),
      email: _s(json['email']),
      avatar: _s(json['avatar']),
      faceRegisteredAt: _s(json['face_registered_at']),
      lokalitiName: _s(json['lokaliti_name']),
      lokalitiNameFull: _s(json['lokaliti_name_full']),
      roleName: _s(json['role_name']),
      source: _s(json['source']).isEmpty ? 'AHLI' : _s(json['source']),
      regDate: _s(json['reg_date']),
    );
  }
}

class ActivityMeetingCandidateInfo {
  const ActivityMeetingCandidateInfo({
    required this.id,
    required this.name,
    this.mykad = '',
    this.tel = '',
    this.email = '',
    this.avatar = '',
    this.faceRegisteredAt = '',
    this.roleName = '',
  });

  final int id;
  final String name;
  final String mykad;
  final String tel;
  final String email;
  final String avatar;
  final String faceRegisteredAt;
  final String roleName;

  String? get photoUrl =>
      facePhotoUrl(id, faceRegisteredAt) ?? avatarPhotoUrl(avatar);

  factory ActivityMeetingCandidateInfo.fromJson(Map<String, dynamic> json) {
    return ActivityMeetingCandidateInfo(
      id: _i(json['id']),
      name: _s(json['name']),
      mykad: _s(json['mykad']),
      tel: _s(json['tel']),
      email: _s(json['email']),
      avatar: _s(json['avatar']),
      faceRegisteredAt: _s(json['face_registered_at']),
      roleName: _s(json['role_name']),
    );
  }
}

class ActivityDocumentInfo {
  const ActivityDocumentInfo({
    required this.id,
    required this.activity,
    required this.user,
    required this.name,
    required this.file,
    this.mime = 'application/octet-stream',
    this.size = 0,
    this.date = '',
  });

  final int id;
  final int activity;
  final int user;
  final String name;
  final String file;
  final String mime;
  final int size;
  final String date;

  String get viewUrl => signedApiUrl('$kApiBase/upload/activity_doc/$file');

  String get downloadUrl =>
      signedApiUrl('$kApiBase/upload/activity_doc/$file?download=1');

  String get sizeLabel {
    if (size <= 0) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(0)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  factory ActivityDocumentInfo.fromJson(Map<String, dynamic> json) {
    return ActivityDocumentInfo(
      id: _i(json['id']),
      activity: _i(json['activity']),
      user: _i(json['user']),
      name: _s(json['name']),
      file: _s(json['file']),
      mime: _s(json['mime']).isEmpty
          ? 'application/octet-stream'
          : _s(json['mime']),
      size: _i(json['size']),
      date: _s(json['date']),
    );
  }
}

class LokalitiTypeInfo {
  const LokalitiTypeInfo({required this.id, required this.name});

  final int id;
  final String name;

  factory LokalitiTypeInfo.fromJson(Map<String, dynamic> json) {
    return LokalitiTypeInfo(id: _i(json['id']), name: _s(json['name']));
  }
}

class ActivityInfo {
  const ActivityInfo({
    required this.id,
    required this.refNo,
    required this.name,
    required this.type,
    this.typeIso = '',
    this.typeName = '',
    this.typeGroup = '',
    this.agendaEnabled = false,
    required this.status,
    required this.locality,
    required this.lokalitiName,
    this.lokalitiName2 = '',
    required this.lokalitiType,
    required this.dateStart,
    required this.dateEnd,
    required this.venue,
    this.gmap = '',
    required this.fees,
    required this.hadir,
    this.photo = '',
    this.attended = false,
    this.attendees = const [],
    this.agendas = const [],
    this.perwakilan = const [],
    this.perwakilanEnabled = false,
    this.documents = const [],
    this.documentsEnabled = false,
  });

  final int id;
  final String refNo;
  final String name;
  final String type;
  final String typeIso;
  final String typeName;
  final String typeGroup;
  final bool agendaEnabled;
  final String status;
  final int locality;
  final String lokalitiName;
  final String lokalitiName2;
  final String lokalitiType;
  final String dateStart;
  final String dateEnd;
  final String venue;
  final String gmap;
  final double fees;
  final int hadir;
  final String photo;
  final bool attended;
  final List<ActivityAttendee> attendees;
  final List<ActivityAgendaInfo> agendas;
  final List<ActivityMeetingPerwakilanInfo> perwakilan;
  final bool perwakilanEnabled;
  final List<ActivityDocumentInfo> documents;
  final bool documentsEnabled;

  factory ActivityInfo.fromJson(Map<String, dynamic> json) {
    final rows = json['attendees'];
    final agendaRows = json['agendas'];
    final repRows = json['perwakilan'];
    final docRows = json['documents'];
    return ActivityInfo(
      id: _i(json['id']),
      refNo: _s(json['ref_no']),
      name: _s(json['name']),
      type: _s(json['type']),
      typeIso: _s(json['type_iso']),
      typeName: _s(json['type_name']),
      typeGroup: _s(json['type_group']),
      agendaEnabled: json['agenda_enabled'] == true,
      status: _s(json['status']),
      locality: _i(json['locality']),
      lokalitiName: _s(json['lokaliti_name']),
      lokalitiName2: _s(json['lokaliti_name2']),
      lokalitiType: _s(json['lokaliti_type']),
      dateStart: _s(json['date_start']),
      dateEnd: _s(json['date_end']),
      venue: _s(json['venue']),
      gmap: _s(json['gmap']),
      fees: double.tryParse(_s(json['fees'])) ?? 0,
      hadir: _i(json['hadir']),
      photo: _s(json['photo']),
      attended: json['attended'] == true,
      attendees: rows is List
          ? [
              for (final row in rows)
                if (row is Map<String, dynamic>) ActivityAttendee.fromJson(row),
            ]
          : const [],
      agendas: agendaRows is List
          ? [
              for (final row in agendaRows)
                if (row is Map<String, dynamic>)
                  ActivityAgendaInfo.fromJson(row),
            ]
          : const [],
      perwakilan: repRows is List
          ? [
              for (final row in repRows)
                if (row is Map<String, dynamic>)
                  ActivityMeetingPerwakilanInfo.fromJson(row),
            ]
          : const [],
      perwakilanEnabled: json['perwakilan_enabled'] == true,
      documents: docRows is List
          ? [
              for (final row in docRows)
                if (row is Map<String, dynamic>)
                  ActivityDocumentInfo.fromJson(row),
            ]
          : const [],
      documentsEnabled: json['documents_enabled'] == true,
    );
  }

  String get feesLabel => 'RM${fees.toStringAsFixed(2)}';

  String get lokalitiShortName =>
      lokalitiName2.isEmpty ? lokalitiName : lokalitiName2;

  String get typeLabel {
    if (typeName.isNotEmpty) return typeName;
    if (typeIso.isNotEmpty) return typeIso;
    return type;
  }

  String get scheduleLabel {
    final start = DateTime.tryParse(dateStart);
    final end = DateTime.tryParse(dateEnd);
    if (start == null || end == null) {
      return '${formatApiDate(dateStart)} – ${formatApiDate(dateEnd)}';
    }
    String hm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final sameDay =
        start.year == end.year &&
        start.month == end.month &&
        start.day == end.day;
    if (sameDay) return '${formatApiDate(dateStart)} · ${hm(start)}–${hm(end)}';
    return '${formatApiDate(dateStart)} ${hm(start)} – ${formatApiDate(dateEnd)} ${hm(end)}';
  }

  String get startScheduleLabel => _schedulePart(dateStart);

  String get endScheduleLabel => _schedulePart(dateEnd);

  int? get daysToStart => daysUntilDate(dateStart);

  String _schedulePart(String raw) {
    final d = DateTime.tryParse(raw);
    if (d == null) return formatApiDate(raw);
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    return '${formatApiDate(raw)} $hour:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  String get fullScheduleLabel {
    final start = DateTime.tryParse(dateStart);
    final end = DateTime.tryParse(dateEnd);
    if (start == null || end == null) {
      return '${formatApiDate(dateStart)} – ${formatApiDate(dateEnd)}';
    }
    String hm(DateTime d) {
      final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final minute = d.minute.toString().padLeft(2, '0');
      return '$hour:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
    }

    return '${formatApiDate(dateStart)} ${hm(start)} – ${formatApiDate(dateEnd)} ${hm(end)}';
  }

  ActivityInfo withAttended(int hadirCount) {
    return ActivityInfo(
      id: id,
      refNo: refNo,
      name: name,
      type: type,
      typeIso: typeIso,
      typeName: typeName,
      typeGroup: typeGroup,
      agendaEnabled: agendaEnabled,
      status: status,
      locality: locality,
      lokalitiName: lokalitiName,
      lokalitiName2: lokalitiName2,
      lokalitiType: lokalitiType,
      dateStart: dateStart,
      dateEnd: dateEnd,
      venue: venue,
      gmap: gmap,
      fees: fees,
      hadir: hadirCount,
      photo: photo,
      attended: true,
      attendees: attendees,
      agendas: agendas,
      perwakilan: perwakilan,
      perwakilanEnabled: perwakilanEnabled,
      documents: documents,
      documentsEnabled: documentsEnabled,
    );
  }
}

const kActivityStatuses = ['WAITING', 'ON PROGRESS', 'DONE'];

const kActivityPayMethods = ['CASH', 'FPX', 'TRANSFER'];

String activityPayMethodLabel(String method) {
  switch (method) {
    case 'CASH':
    case 'Tunai':
      return 'Tunai';
    case 'FPX':
    case 'DuitNow/QR':
      return 'FPX';
    case 'TRANSFER':
    case 'Pindahan Bank':
    case 'Lain-lain':
      return 'Pindahan';
    default:
      return '—';
  }
}

String activityStatusLabel(String status) {
  switch (status) {
    case 'WAITING':
      return 'Menunggu';
    case 'ON PROGRESS':
      return 'Sedang Berjalan';
    case 'DONE':
      return 'Selesai';
    default:
      return status;
  }
}

class RegisterResult {
  const RegisterResult({
    required this.refNo,
    this.user,
    this.billCode = '',
    this.paymentUrl = '',
    this.feeTotal = 0,
  });

  final String refNo;
  final LiveUser? user;
  final String billCode;
  final String paymentUrl;
  final double feeTotal;
}

class ToyyibPayStatus {
  const ToyyibPayStatus({
    required this.billCode,
    required this.status,
    required this.paid,
    required this.refNo,
    required this.feeName,
    required this.rm,
  });

  final String billCode;
  final String status;
  final bool paid;
  final String refNo;
  final String feeName;
  final double rm;

  factory ToyyibPayStatus.fromJson(Map<String, dynamic> json) {
    return ToyyibPayStatus(
      billCode: _s(json['bill_code']),
      status: _s(json['status']),
      paid: json['paid'] == true,
      refNo: _s(json['ref_no']),
      feeName: _s(json['fee_name']),
      rm: _d(json['rm']),
    );
  }
}

class BulkRegisterEntry {
  const BulkRegisterEntry({
    required this.row,
    required this.refNo,
    required this.name,
  });

  final int row;
  final String refNo;
  final String name;
}

class BulkRegisterResult {
  const BulkRegisterResult({
    required this.created,
    required this.errors,
    this.message = '',
  });

  final List<BulkRegisterEntry> created;
  final Map<int, Map<String, String>> errors;
  final String message;
}

class LoginResult {
  const LoginResult({
    required this.user,
    required this.project,
    required this.stats,
    required this.waiting,
    this.session,
  });

  final LiveUser user;
  final ProjectInfo project;
  final OrgStats stats;
  final List<LiveUser> waiting;
  final String? session;
}

class ConfirmSecretary {
  const ConfirmSecretary({
    required this.level,
    required this.lokaliti,
    this.name,
    this.email,
    this.tel,
  });

  final String level;
  final String lokaliti;
  final String? name;
  final String? email;
  final String? tel;

  factory ConfirmSecretary.fromJson(Map<String, dynamic> json) {
    String? opt(dynamic value) {
      final text = _s(value).trim();
      return text.isEmpty ? null : text;
    }

    return ConfirmSecretary(
      level: _s(json['level']),
      lokaliti: _s(json['lokaliti']),
      name: opt(json['name']),
      email: opt(json['email']),
      tel: opt(json['tel']),
    );
  }
}

class ConfirmInfo {
  const ConfirmInfo({
    required this.name,
    required this.refNo,
    required this.email,
    required this.status,
    required this.secretaries,
  });

  final String name;
  final String refNo;
  final String email;
  final String status;
  final List<ConfirmSecretary> secretaries;

  factory ConfirmInfo.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map ? json['user'] as Map : const {};
    final rows = json['secretaries'];
    return ConfirmInfo(
      name: _s(user['name']),
      refNo: _s(user['ref_no']),
      email: _s(user['email']),
      status: _s(user['status']),
      secretaries: rows is List
          ? [
              for (final row in rows)
                if (row is Map<String, dynamic>) ConfirmSecretary.fromJson(row),
            ]
          : const [],
    );
  }
}

class FinanceTypeInfo {
  const FinanceTypeInfo({
    required this.id,
    required this.ope,
    required this.iso,
    required this.name,
  });

  final int id;
  final String ope;
  final String iso;
  final String name;

  bool get isIncome => ope == 'INCOME';

  factory FinanceTypeInfo.fromJson(Map<String, dynamic> json) {
    return FinanceTypeInfo(
      id: _i(json['id']),
      ope: _s(json['ope']),
      iso: _s(json['iso']),
      name: _s(json['name']),
    );
  }
}

class BankInfo {
  const BankInfo({required this.id, required this.iso, required this.name});

  final int id;
  final String iso;
  final String name;

  bool get isCash => iso.toUpperCase() == 'TUNAI';

  factory BankInfo.fromJson(Map<String, dynamic> json) {
    return BankInfo(
      id: _i(json['id']),
      iso: _s(json['iso']),
      name: _s(json['name']),
    );
  }
}

class FinanceAccInfo {
  const FinanceAccInfo({
    required this.id,
    required this.bank,
    required this.accNo,
    required this.balance,
    this.type = '',
    this.locality = 0,
  });

  final int id;
  final String bank;
  final String accNo;
  final double balance;
  final String type;
  final int locality;

  bool get isCash {
    final upper = type.toUpperCase();
    return upper == 'TUNAI' || upper == 'TUNAI DI TANGAN';
  }

  String get typeLabel => isCash ? 'Tunai di Tangan' : 'Bank';

  String get label => '$bank [$accNo]';
  String get bankAcc => '$bank · $accNo';

  factory FinanceAccInfo.fromJson(Map<String, dynamic> json) {
    return FinanceAccInfo(
      id: _i(json['id']),
      bank: _s(json['bank']),
      accNo: _s(json['acc_no']),
      balance: _d(json['balance']),
      type: _s(json['type']),
      locality: _i(json['locality']),
    );
  }
}

class FinanceAccountInput {
  const FinanceAccountInput({
    required this.type,
    this.bank = '',
    this.accNo = '',
  });

  final String type;
  final String bank;
  final String accNo;

  Map<String, dynamic> toJson() => {
    'type': type,
    'bank': bank,
    'acc_no': accNo,
  };
}

class FinanceTransInfo {
  const FinanceTransInfo({
    required this.id,
    required this.transNo,
    required this.date,
    required this.accId,
    required this.typeId,
    required this.ope,
    required this.amount,
    required this.note,
    required this.bank,
    required this.accNo,
    required this.typeName,
    this.attach = '',
  });

  final int id;
  final String transNo;
  final String date;
  final int accId;
  final int typeId;
  final String ope;
  final double amount;
  final String note;
  final String bank;
  final String accNo;
  final String typeName;
  final String attach;

  bool get isIncome => ope != 'PERBELANJAAN';
  String get dateLabel => formatApiDate(date);
  String get bankAcc => '$bank · $accNo';
  String get attachUrl => signedApiUrl('$kApiBase/upload/finance/$attach');

  factory FinanceTransInfo.fromJson(Map<String, dynamic> json) {
    return FinanceTransInfo(
      id: _i(json['id']),
      transNo: _s(json['trans_no']),
      date: _s(json['date']),
      accId: _i(json['acc']),
      typeId: _i(json['type']),
      ope: _s(json['ope']),
      amount: _d(json['amount']),
      note: _s(json['note']),
      bank: _s(json['bank']),
      accNo: _s(json['acc_no']),
      typeName: _s(json['type_name']),
      attach: _s(json['attach']),
    );
  }
}

class FinanceTransList {
  const FinanceTransList({
    this.rows = const [],
    this.count = 0,
    this.income = 0,
    this.expense = 0,
    this.openingBalance = 0,
    this.bankTotal = 0,
  });

  final List<FinanceTransInfo> rows;
  final int count;
  final double income;
  final double expense;
  final double openingBalance;
  final double bankTotal;

  factory FinanceTransList.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map
        ? (json['summary'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final rows = <FinanceTransInfo>[];
    final raw = json['trans'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          rows.add(FinanceTransInfo.fromJson(item));
        }
      }
    }
    return FinanceTransList(
      rows: rows,
      count: _i(summary['count']),
      income: _d(summary['income']),
      expense: _d(summary['expense']),
      openingBalance: _d(summary['opening_balance']),
      bankTotal: _d(summary['bank_total']),
    );
  }
}

class Api {
  static const _timeout = Duration(seconds: 10);

  static Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    final scopeId = AppSession.instance.scopeId;
    final scopedPath = scopeId > 0
        ? '$path${path.contains('?') ? '&' : '?'}scope=$scopeId'
        : path;
    final uri = Uri.parse('$kApiBase$scopedPath');
    final token = AppSession.instance.token;
    final headers = <String, String>{
      'Accept': 'application/json',
      if (method == 'POST') 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    final limit = timeout ?? _timeout;
    http.Response res;
    try {
      if (method == 'POST') {
        res = await http
            .post(uri, headers: headers, body: jsonEncode(body ?? const {}))
            .timeout(limit);
      } else {
        res = await http.get(uri, headers: headers).timeout(limit);
      }
    } catch (_) {
      throw ApiException(
        'Tidak dapat menghubungi pelayan data. Sila cuba lagi.',
      );
    }
    Map<String, dynamic> data = const {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {
        throw ApiException('Respons pelayan tidak sah.');
      }
    }
    if (res.statusCode >= 400) {
      final errors = <String, String>{};
      final raw = data['errors'];
      if (raw is Map) {
        for (final entry in raw.entries) {
          final value = entry.value?.toString().trim() ?? '';
          if (value.isNotEmpty) errors[entry.key.toString()] = value;
        }
      }
      throw ApiException(
        _s(data['error']).isEmpty
            ? 'Ralat pelayan (${res.statusCode}).'
            : _s(data['error']),
        errors: errors,
        status: res.statusCode,
        code: _s(data['code']),
        data: Map<String, dynamic>.from(data),
      );
    }
    return data;
  }

  static Future<FirebaseConfig> firebaseConfig() async {
    final data = await _request('GET', '/firebase/config');
    return FirebaseConfig.fromJson(data);
  }

  static Future<LoginResult> firebaseLogin(String idToken) async {
    final data = await _request(
      'POST',
      '/firebase-login',
      body: {'id_token': idToken},
    );
    return _loginResult(data);
  }

  static Future<void> sendPhoneOtpPush({
    required String idToken,
    required String phone,
    required String fcmToken,
  }) async {
    await _request(
      'POST',
      '/firebase/phone-otp/send',
      body: {'id_token': idToken, 'phone': phone, 'fcm_token': fcmToken},
      timeout: const Duration(seconds: 30),
    );
  }

  static Future<void> verifyPhoneOtpPush({
    required String idToken,
    required String phone,
    required String code,
  }) async {
    await _request(
      'POST',
      '/firebase/phone-otp/verify',
      body: {'id_token': idToken, 'phone': phone, 'code': code},
      timeout: const Duration(seconds: 30),
    );
  }

  static Future<void> sendLoginPhoneOtpPush({required String phone}) async {
    await _request(
      'POST',
      '/firebase/phone-otp/login/send',
      body: {'phone': phone},
      timeout: const Duration(seconds: 30),
    );
  }

  static Future<LoginResult> verifyLoginPhoneOtpPush({
    required String phone,
    required String code,
  }) async {
    final data = await _request(
      'POST',
      '/firebase/phone-otp/login/verify',
      body: {'phone': phone, 'code': code},
      timeout: const Duration(seconds: 30),
    );
    return _loginResult(data);
  }

  static Future<LoginResult> login(String email, String password) async {
    final data = await _request(
      'POST',
      '/login',
      body: {'email': email, 'password': password},
    );
    return _loginResult(data);
  }

  static Future<LoginResult> googleLogin(String credential) async {
    final data = await _request(
      'POST',
      '/google-login',
      body: {'credential': credential},
    );
    return _loginResult(data);
  }

  static Future<GoogleStatus> googleStatus() async {
    final data = await _request('GET', '/google/status');
    return GoogleStatus(
      enabled: data['enabled'] == true,
      clientId: _s(data['client_id']),
    );
  }

  static Future<LoginResult> faceLogin({
    String? email,
    Uint8List? image,
    List<double>? descriptor,
  }) async {
    final data = await _request(
      'POST',
      '/face-login',
      body: {
        if (email != null && email.isNotEmpty) 'email': email,
        if (image != null) 'image': base64Encode(image),
        'descriptor': ?descriptor,
      },
    );
    return _loginResult(data);
  }

  static Future<bool> myDigitalIdEnabled() async {
    final data = await _request('GET', '/mydigitalid/status');
    return data['enabled'] == true;
  }

  static Future<LoginResult> myDigitalIdSession(String token) async {
    final data = await _request(
      'GET',
      '/mydigitalid/session?token=${Uri.encodeQueryComponent(token)}',
    );
    return _loginResult(data);
  }

  static Future<LoginResult> resumeSession(String token) async {
    final data = await _request(
      'GET',
      '/session?token=${Uri.encodeQueryComponent(token)}',
    );
    return _loginResult(data);
  }

  static Future<void> checkSession(String token) async {
    await _request(
      'GET',
      '/session/check?token=${Uri.encodeQueryComponent(token)}',
    );
  }

  static Future<void> logoutSession(String token) async {
    try {
      await _request('POST', '/logout', body: {'session': token});
    } catch (_) {
      // The local session is already gone; a failed revoke must not block logout.
    }
  }

  static Future<FaceEnrollment> registerFace({
    required int userId,
    required Uint8List image,
    List<double>? descriptor,
  }) async {
    final data = await _request(
      'POST',
      '/face',
      body: {
        'user': userId,
        'image': base64Encode(image),
        'descriptor': ?descriptor,
      },
    );
    return FaceEnrollment(
      registeredAt: _s(data['face_registered_at']),
      samples: (data['samples'] as num?)?.toInt() ?? 1,
    );
  }

  static LoginResult _loginResult(Map<String, dynamic> data) {
    final user = data['user'];
    if (user is! Map<String, dynamic>) {
      throw ApiException('Respons log masuk tidak sah.');
    }
    final session = _s(data['session']).trim();
    return LoginResult(
      user: LiveUser.fromJson(user),
      session: session.isEmpty ? null : session,
      project: data['project'] is Map<String, dynamic>
          ? ProjectInfo.fromJson(data['project'] as Map<String, dynamic>)
          : ProjectInfo.demo,
      stats: data['stats'] is Map<String, dynamic>
          ? OrgStats.fromJson(data['stats'] as Map<String, dynamic>)
          : const OrgStats(
              usersTotal: 0,
              active: 0,
              waiting: 0,
              hold: 0,
              inactive: 0,
              usersByType: {},
              lokalitiTotal: 0,
              lokalitiByType: {},
              rolesTotal: 0,
              rolesQty: 0,
              rolesFilled: 0,
              rolesVacant: 0,
            ),
      waiting: _userList(data['waiting']),
    );
  }

  static Future<List<LiveUser>> users({bool team = false}) async {
    final data = await _request('GET', '/users${team ? '?team=1' : ''}');
    return _userList(data['users']);
  }

  static Future<UserPage> usersPage({
    String q = '',
    String status = '',
    int page = 1,
    int perPage = 100,
  }) async {
    final params = <String, String>{'per_page': '$perPage', 'page': '$page'};
    if (q.trim().isNotEmpty) params['q'] = q.trim();
    if (status.isNotEmpty) params['status'] = status;
    final data = await _request(
      'GET',
      '/users?${Uri(queryParameters: params).query}',
    );
    final counts = <String, int>{};
    final rawCounts = data['counts'];
    if (rawCounts is Map) {
      rawCounts.forEach((key, value) {
        counts['$key'] = _i(value);
      });
    }
    return UserPage(
      users: _userList(data['users']),
      total: _i(data['total']),
      counts: counts,
    );
  }

  static Future<List<LiveUser>> freeAhli() async {
    final data = await _request('GET', '/users?type=AHLI&free=1&limit=500');
    return _userList(data['users']);
  }

  static Future<LiveUser> createUser({
    required int user,
    required String name,
    required String email,
    required String tel,
    required String type,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/users/create',
      body: {
        'user': user,
        'name': name,
        'email': email,
        'tel': tel,
        'type': type,
        'password': password,
      },
    );
    final created = data['user'];
    if (created is Map<String, dynamic> && created.isNotEmpty) {
      return LiveUser.fromJson(created);
    }
    throw ApiException('Pengguna tidak dikembalikan oleh pelayan.');
  }

  static Future<({bool emailSent, String email, String password})>
  resetUserPassword({
    required int user,
    required int target,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/users/reset-password',
      body: {'user': user, 'target': target, 'password': password},
    );
    return (
      emailSent: data['email_sent'] == true,
      email: (data['email'] ?? '').toString(),
      password: (data['password'] ?? '').toString(),
    );
  }

  static String get backupDownloadUrl =>
      signedApiUrl('$kApiBase/backup/download');

  static Future<int> restoreBackup({
    required int user,
    required String password,
    required String data,
  }) async {
    final res = await _request(
      'POST',
      '/backup/restore',
      body: {'user': user, 'password': password, 'data': data},
    );
    return _i(res['statements']);
  }

  static Future<int> updateUserStatus({
    required int user,
    required List<int> ids,
    required String action,
    required String password,
  }) async {
    final res = await _request(
      'POST',
      '/users/status',
      body: {'user': user, 'ids': ids, 'action': action, 'password': password},
    );
    return _i(res['updated']);
  }

  static Future<int> updatePendingApplication({
    required int user,
    required List<int> ids,
    required String type,
    required String action,
    required String password,
  }) async {
    final res = await _request(
      'POST',
      '/users/application',
      body: {
        'user': user,
        'ids': ids,
        'type': type,
        'action': action,
        'password': password,
      },
    );
    return _i(res['updated']);
  }

  static Future<int> applyMemberApplication({
    required int user,
    required int id,
    required String type,
    required String excuse,
    int lokaliti = 0,
  }) async {
    final res = await _request(
      'POST',
      '/users/apply',
      body: {
        'user': user,
        'id': id,
        'type': type,
        'excuse': excuse,
        'lokaliti': lokaliti,
      },
    );
    return _i(res['id']);
  }

  static Future<List<AduanInfo>> complaints({int? user, int? lokaliti}) async {
    final params = <String>[
      if (user != null && user > 0) 'user=$user',
      if (lokaliti != null && lokaliti > 0) 'lokaliti=$lokaliti',
    ];
    final data = await _request(
      'GET',
      '/complaints${params.isEmpty ? '' : '?${params.join('&')}'}',
    );
    return _list(data['complaints'], AduanInfo.fromJson);
  }

  static Future<AduanDetail> complaintDetail({required int id}) async {
    final data = await _request('GET', '/complaint?id=$id');
    return AduanDetail(
      complaint: AduanInfo.fromJson(
        (data['complaint'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      replies: _list(data['replies'], AduanReply.fromJson),
    );
  }

  static Future<String> createComplaint({
    required int user,
    required String title,
    required String description,
    required String type,
    required String urgency,
    String? attachmentName,
    String? attachmentData,
  }) async {
    final body = <String, dynamic>{
      'user': user,
      'title': title,
      'description': description,
      'type': type,
      'urgency': urgency,
    };
    if (attachmentName != null && attachmentData != null) {
      body['attachment_name'] = attachmentName;
      body['attachment_data'] = attachmentData;
    }
    final data = await _request('POST', '/complaint/save', body: body);
    return _s(data['ref']);
  }

  static Future<void> updateComplaint({
    required int user,
    required int id,
    required int pic,
    required String type,
    required String urgency,
    required String status,
  }) async {
    await _request(
      'POST',
      '/complaint/update',
      body: {
        'user': user,
        'id': id,
        'pic': pic,
        'type': type,
        'urgency': urgency,
        'status': status,
      },
    );
  }

  static Future<void> addComplaintReply({
    required int user,
    required int id,
    required String note,
  }) async {
    await _request(
      'POST',
      '/complaint/reply',
      body: {'user': user, 'id': id, 'note': note},
    );
  }

  static Future<List<NotiInfo>> notifications({String type = ''}) async {
    final data = await _request(
      'GET',
      type.isEmpty
          ? '/notifications'
          : '/notifications?type=${Uri.encodeQueryComponent(type)}',
    );
    return _list(data['notifications'], NotiInfo.fromJson);
  }

  static Future<NotiDetail> notificationDetail({required int id}) async {
    final data = await _request('GET', '/notification?id=$id');
    return NotiDetail(
      notification: NotiInfo.fromJson(
        (data['notification'] as Map).cast<String, dynamic>(),
      ),
      sends: _list(data['sends'], NotiSendInfo.fromJson),
    );
  }

  static Future<List<NotiInfo>> myNotifications({required int user}) async {
    final data = await _request('GET', '/notifications/mine?user=$user');
    return _list(data['notifications'], NotiInfo.fromJson);
  }

  static Future<void> markNotificationRead({
    required int user,
    required int id,
  }) async {
    await _request(
      'POST',
      '/notification/read',
      body: {'user': user, 'id': id},
    );
  }

  static Future<OrgStats> stats() async {
    final data = await _request('GET', '/stats');
    return OrgStats.fromJson(data);
  }

  static Future<List<LokalitiInfo>> lokaliti({int? user}) async {
    final data = await _request(
      'GET',
      '/lokaliti${user != null && user > 0 ? '?user=$user' : ''}',
    );
    return _list(data['lokaliti'], LokalitiInfo.fromJson);
  }

  static Future<List<LokalitiTypeInfo>> lokalitiTypes() async {
    final data = await _request('GET', '/lokaliti_types');
    return _list(data['types'], LokalitiTypeInfo.fromJson);
  }

  static Future<LokalitiProfile> profileLokaliti({required int user}) async {
    final data = await _request('GET', '/profile/lokaliti?user=$user');
    return LokalitiProfile.fromJson(data);
  }

  static Future<IvoterRecord> profileIvoter({required int user}) async {
    final data = await _request(
      'GET',
      '/profile/ivoter?user=$user',
      timeout: const Duration(seconds: 20),
    );
    final record = data['record'];
    if (record is! Map<String, dynamic>) {
      throw ApiException('Respons iVoters tidak sah.');
    }
    return IvoterRecord.fromJson(record);
  }

  static Future<int> changeLokaliti({
    required int user,
    required List<int> lokalitis,
    required String excuse,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/profile/lokaliti',
      body: {
        'user': user,
        'lokalitis': lokalitis,
        'excuse': excuse,
        'password': password,
      },
    );
    return _i(data['inserted']);
  }

  static Future<LokalitiInfo> createLokaliti({
    required int user,
    required String name,
    String name2 = '',
    required int type,
    int parent = 0,
    String rosRef = '',
    String tel = '',
    String email = '',
    String address = '',
    String password = '',
    List<PimpinanPick> pimpinan = const [],
    List<FinanceAccountInput> accounts = const [],
  }) async {
    final data = await _request(
      'POST',
      '/lokaliti/create',
      body: {
        'user': user,
        'name': name,
        'name2': name2,
        'type': type,
        'parent': parent,
        'ros_ref': rosRef,
        'tel': tel,
        'email': email,
        'address': address,
        'password': password,
        'pimpinan': [
          for (final pick in pimpinan) {'user': pick.user, 'role': pick.role},
        ],
        'accounts': [for (final account in accounts) account.toJson()],
      },
    );
    final row = data['lokaliti'];
    if (row is! Map<String, dynamic>) {
      throw ApiException('Respons pertubuhan tidak sah.');
    }
    return LokalitiInfo.fromJson(row);
  }

  static Future<LokalitiDetailInfo> lokalitiDetail(int id) async {
    final data = await _request('GET', '/lokaliti/$id');
    final row = data['lokaliti'];
    if (row is! Map<String, dynamic>) {
      throw ApiException('Respons pertubuhan tidak sah.');
    }
    return LokalitiDetailInfo(
      lokaliti: LokalitiInfo.fromJson(row),
      people: _list(data['people'], LokalitiPerson.fromJson),
    );
  }

  static Future<LokalitiInfo> updateLokaliti({
    required int user,
    required int id,
    required String name,
    String name2 = '',
    required int type,
    required int parent,
    String tel = '',
    String email = '',
    String address = '',
    required String password,
    List<PimpinanPick> pimpinan = const [],
    List<FinanceAccountInput> accounts = const [],
  }) async {
    final data = await _request(
      'POST',
      '/lokaliti/update',
      body: {
        'user': user,
        'id': id,
        'name': name,
        'name2': name2,
        'type': type,
        'parent': parent,
        'tel': tel,
        'email': email,
        'address': address,
        'password': password,
        'pimpinan': [
          for (final pick in pimpinan) {'user': pick.user, 'role': pick.role},
        ],
        'accounts': [for (final account in accounts) account.toJson()],
      },
    );
    final row = data['lokaliti'];
    if (row is! Map<String, dynamic>) {
      throw ApiException('Respons pertubuhan tidak sah.');
    }
    return LokalitiInfo.fromJson(row);
  }

  static Future<void> updateLokalitiPimpinan({
    required int user,
    required int lokaliti,
    required int person,
    required int newUser,
    required int role,
    required String password,
  }) async {
    await _request(
      'POST',
      '/lokaliti/pimpinan/update',
      body: {
        'user': user,
        'lokaliti': lokaliti,
        'person': person,
        'new_user': newUser,
        'role': role,
        'password': password,
      },
    );
  }

  static Future<void> deleteLokaliti({
    required int user,
    required int id,
    required String password,
  }) async {
    await _request(
      'POST',
      '/lokaliti/delete',
      body: {'user': user, 'id': id, 'password': password},
    );
  }

  static Future<List<RoleInfo>> roles() async {
    final data = await _request('GET', '/roles');
    return _list(data['roles'], RoleInfo.fromJson);
  }

  static Future<ProjectInfo> project() async {
    final data = await _request('GET', '/project');
    final project = data['project'];
    if (project is Map<String, dynamic> && project.isNotEmpty) {
      return ProjectInfo.fromJson(project);
    }
    return ProjectInfo.demo;
  }

  static String? projectLogoUrl({bool owner = false, String? version}) {
    final v = version?.trim() ?? '';
    final query = <String>[
      if (owner) 'kind=owner',
      if (v.isNotEmpty) 'v=${Uri.encodeQueryComponent(v)}',
    ];
    return '$kApiBase/project/logo${query.isEmpty ? '' : '?${query.join('&')}'}';
  }

  static Future<String> uploadProjectLogo({
    required int user,
    required bool owner,
    required String data,
  }) async {
    final res = await _request(
      'POST',
      '/project/logo',
      body: {'user': user, 'kind': owner ? 'owner' : 'project', 'data': data},
    );
    return _s(res['logo']);
  }

  static Future<SystemSettings> systemSettings({required int user}) async {
    final data = await _request('GET', '/system/settings?user=$user');
    return _systemSettings(data);
  }

  static Future<SystemSettings> updateSystemLive({
    required int user,
    required String password,
    required bool live,
  }) async {
    final data = await _request(
      'POST',
      '/system/live',
      body: {'user': user, 'password': password, 'live': live ? 'YES' : 'NO'},
    );
    return _systemSettings(data);
  }

  static Future<SystemSettings> updateSystemBasic({
    required int user,
    required String password,
    required String iso,
    required String name,
    required String version,
    required String smtpHost,
    required String smtpPort,
    required String smtpEmail,
    required String ftpHost,
    required String ftpPort,
    required String ftpEncryption,
    required String ftpUsername,
    required String dbHost,
    required String dbName,
    required String dbUser,
    String smtpPassw = '',
    String ftpPassw = '',
    String dbPassw = '',
  }) async {
    final data = await _request(
      'POST',
      '/system/basic',
      body: {
        'user': user,
        'password': password,
        'iso': iso,
        'name': name,
        'version': version,
        'smtp_host': smtpHost,
        'smtp_port': smtpPort,
        'smtp_email': smtpEmail,
        'ftp_host': ftpHost,
        'ftp_port': ftpPort,
        'ftp_encryption': ftpEncryption,
        'ftp_username': ftpUsername,
        'db_host': dbHost,
        'db_name': dbName,
        'db_user': dbUser,
        'smtp_passw': smtpPassw,
        'ftp_passw': ftpPassw,
        'db_passw': dbPassw,
      },
    );
    return _systemSettings(data);
  }

  static Future<SystemSettings> updateSystemApis({
    required int user,
    required String password,
    required String ivoterApiUrl,
    required String sisAhliV1ApiUrl,
    String ivoterApiKey = '',
    String sisAhliV1ApiKey = '',
  }) async {
    final data = await _request(
      'POST',
      '/system/apis',
      body: {
        'user': user,
        'password': password,
        'ivoter_api_url': ivoterApiUrl,
        'sisAhliV1_api_url': sisAhliV1ApiUrl,
        'ivoter_api_key': ivoterApiKey,
        'sisAhliV1_api_key': sisAhliV1ApiKey,
      },
    );
    return _systemSettings(data);
  }

  static Future<SystemSettings> updateSystemFirebase({
    required int user,
    required String password,
    required String firebaseProjectId,
    required String firebaseApiKey,
    required String firebaseAuthDomain,
    required String firebaseAppId,
    required String firebaseSenderId,
    required String firebaseMeasurementId,
    String firebaseVapidKey = '',
    required String sqlConnectServiceId,
    required String sqlConnectLocation,
    required String sqlConnectInstanceId,
    required String sqlConnectDatabase,
    String firebaseServiceAccount = '',
  }) async {
    final data = await _request(
      'POST',
      '/system/firebase',
      body: {
        'user': user,
        'password': password,
        'firebase_project_id': firebaseProjectId,
        'firebase_api_key': firebaseApiKey,
        'firebase_auth_domain': firebaseAuthDomain,
        'firebase_app_id': firebaseAppId,
        'firebase_sender_id': firebaseSenderId,
        'firebase_measurement_id': firebaseMeasurementId,
        'firebase_vapid_key': firebaseVapidKey,
        'firebase_service_account': firebaseServiceAccount,
        'sqlconnect_service_id': sqlConnectServiceId,
        'sqlconnect_location': sqlConnectLocation,
        'sqlconnect_instance_id': sqlConnectInstanceId,
        'sqlconnect_database': sqlConnectDatabase,
      },
      timeout: const Duration(seconds: 20),
    );
    return _systemSettings(data);
  }

  static SystemSettings _systemSettings(Map<String, dynamic> data) {
    final settings = data['settings'];
    if (settings is Map<String, dynamic> && settings.isNotEmpty) {
      return SystemSettings.fromJson(settings);
    }
    throw ApiException('Tetapan sistem tidak dikembalikan oleh pelayan.');
  }

  static Future<ProjectInfo> updateProjectOwner({
    required int user,
    required String password,
    required String ownerName,
    required String ownerRefNo,
    required String ownerTel,
    required String ownerEmail,
    required String ownerWeb,
    required String ownerAddress,
  }) async {
    final data = await _request(
      'POST',
      '/project/owner',
      body: {
        'user': user,
        'password': password,
        'owner_name': ownerName,
        'owner_ref_no': ownerRefNo,
        'owner_tel': ownerTel,
        'owner_email': ownerEmail,
        'owner_web': ownerWeb,
        'owner_address': ownerAddress,
      },
    );
    final project = data['project'];
    if (project is Map<String, dynamic> && project.isNotEmpty) {
      return ProjectInfo.fromJson(project);
    }
    throw ApiException('Maklumat organisasi tidak dikembalikan oleh pelayan.');
  }

  static Future<ConfirmInfo> confirmInfo(String token) async {
    final data = await _request(
      'GET',
      '/confirm?token=${Uri.encodeQueryComponent(token)}',
    );
    return ConfirmInfo.fromJson(data);
  }

  static Future<void> confirmPassword({
    required String token,
    required String password,
    String idToken = '',
  }) async {
    await _request(
      'POST',
      '/confirm',
      body: {
        'token': token,
        'password': password,
        if (idToken.isNotEmpty) 'id_token': idToken,
      },
    );
  }

  static Future<List<StateInfo>> states() async {
    final data = await _request('GET', '/states');
    return _list(data['states'], StateInfo.fromJson);
  }

  static Future<List<FeeInfo>> fees() async {
    final data = await _request('GET', '/fees');
    return _list(data['fees'], FeeInfo.fromJson);
  }

  static Future<List<ActivityInfo>> activities({
    int? user,
    String? start,
    String? end,
    String? status,
    String? type,
    int? lokaliti,
  }) async {
    final params = <String>[];
    if (user != null) params.add('user=$user');
    if (start != null) params.add('start=$start');
    if (end != null) params.add('end=$end');
    if (status != null) {
      params.add('status=${Uri.encodeQueryComponent(status)}');
    }
    if (type != null) params.add('type=${Uri.encodeQueryComponent(type)}');
    if (lokaliti != null && lokaliti > 0) params.add('lokaliti=$lokaliti');
    final data = await _request(
      'GET',
      '/activities${params.isEmpty ? '' : '?${params.join('&')}'}',
    );
    return _list(data['activities'], ActivityInfo.fromJson);
  }

  static Future<List<ActivityInfo>> publicActivities() async {
    final data = await _request('GET', '/activities/public');
    return _list(data['activities'], ActivityInfo.fromJson);
  }

  static Future<List<ActivityTypeInfo>> activityTypes() async {
    final data = await _request('GET', '/activity_types');
    return _list(data['types'], ActivityTypeInfo.fromJson);
  }

  static Future<List<BankInfo>> banks() async {
    final data = await _request('GET', '/banks');
    return _list(data['banks'], BankInfo.fromJson);
  }

  static Future<List<FinanceTypeInfo>> financeTypes() async {
    final data = await _request('GET', '/finance_types');
    return _list(data['types'], FinanceTypeInfo.fromJson);
  }

  static Future<List<FinanceAccInfo>> financeAccs({int? locality}) async {
    final data = await _request(
      'GET',
      '/finance_accs${locality != null && locality > 0 ? '?locality=$locality' : ''}',
    );
    return _list(data['accs'], FinanceAccInfo.fromJson);
  }

  static Future<int> createFinanceAcc({
    required int user,
    required String bank,
    required String accNo,
  }) async {
    final data = await _request(
      'POST',
      '/finance_acc/save',
      body: {'user': user, 'bank': bank, 'acc_no': accNo},
    );
    return _i(data['id']);
  }

  static Future<FinanceTransList> financeTrans({
    String? start,
    String? end,
    int? type,
    int? acc,
  }) async {
    final params = <String>[];
    if (start != null && start.isNotEmpty) params.add('start=$start');
    if (end != null && end.isNotEmpty) params.add('end=$end');
    if (type != null && type > 0) params.add('type=$type');
    if (acc != null && acc > 0) params.add('acc=$acc');
    final data = await _request(
      'GET',
      '/finance_trans${params.isEmpty ? '' : '?${params.join('&')}'}',
    );
    return FinanceTransList.fromJson(data);
  }

  static Future<int> createFinanceTrans({
    required int user,
    required String date,
    required int acc,
    required int type,
    required String note,
    required double amount,
    String? attachmentName,
    String? attachmentData,
  }) async {
    final body = <String, dynamic>{
      'user': user,
      'date': date,
      'acc': acc,
      'type': type,
      'note': note,
      'amount': amount.toStringAsFixed(2),
    };
    if (attachmentName != null && attachmentData != null) {
      body['attachment_name'] = attachmentName;
      body['attachment_data'] = attachmentData;
    }
    final data = await _request('POST', '/finance_trans/save', body: body);
    return _i(data['id']);
  }

  static Future<ActivityInfo> activity(int id, {int? user}) async {
    final data = await _request(
      'GET',
      '/activity?id=$id${user != null ? '&user=$user' : ''}',
    );
    final row = data['activity'];
    if (row is! Map<String, dynamic>) {
      throw ApiException('Respons aktiviti tidak sah.');
    }
    return ActivityInfo.fromJson(row);
  }

  static Future<ActivityInfo> publicActivity(String ref) async {
    final data = await _request(
      'GET',
      '/activity/public?ref=${Uri.encodeQueryComponent(ref)}',
    );
    final row = data['activity'];
    if (row is! Map<String, dynamic>) {
      throw ApiException('Aktiviti tidak ditemui.');
    }
    return ActivityInfo.fromJson(row);
  }

  static Future<ActivityInfo> saveActivity({
    required int user,
    int id = 0,
    required int locality,
    required String type,
    required String status,
    required String name,
    required String dateStart,
    required String dateEnd,
    required String venue,
    String gmap = '',
    required double fees,
    String photo = '',
  }) async {
    final data = await _request(
      'POST',
      '/activity/save',
      body: {
        'user': user,
        'id': id,
        'locality': locality,
        'type': type,
        'status': status,
        'name': name,
        'date_start': dateStart,
        'date_end': dateEnd,
        'venue': venue,
        'gmap': gmap,
        'fees': fees.toStringAsFixed(2),
        'photo': photo,
      },
    );
    final row = data['activity'];
    if (row is! Map<String, dynamic>) {
      throw ApiException('Respons aktiviti tidak sah.');
    }
    return ActivityInfo.fromJson(row);
  }

  static Future<void> deleteActivity({
    required int id,
    required int user,
  }) async {
    await _request('POST', '/activity/delete', body: {'id': id, 'user': user});
  }

  static Future<int> attendActivity({
    required int activity,
    required int user,
  }) async {
    final data = await _request(
      'POST',
      '/activity/attend',
      body: {'activity': activity, 'user': user},
    );
    return _i(data['hadir']);
  }

  static Future<int> recordAttendance({
    required int user,
    required int activity,
    required int people,
    required String method,
    required double amount,
  }) async {
    final data = await _request(
      'POST',
      '/activity/attendance/record',
      body: {
        'user': user,
        'activity': activity,
        'people': people,
        'method': method,
        'amount': amount.toStringAsFixed(2),
      },
    );
    return _i(data['hadir']);
  }

  static Future<int> updateAttendanceStatus({
    required int user,
    required int activity,
    required int id,
    required String status,
    required String excuse,
  }) async {
    final data = await _request(
      'POST',
      '/activity/attendance/status',
      body: {
        'user': user,
        'activity': activity,
        'id': id,
        'status': status,
        'excuse': excuse,
      },
    );
    return _i(data['hadir']);
  }

  static Future<List<ActivityAgendaInfo>> saveActivityAgenda({
    required int user,
    required int id,
    required String result,
    required int pencadang,
    required int penyokong,
  }) async {
    final data = await _request(
      'POST',
      '/activity/agenda/save',
      body: {
        'user': user,
        'id': id,
        'result': result,
        'pencadang': pencadang,
        'penyokong': penyokong,
      },
    );
    return _list(data['agendas'], ActivityAgendaInfo.fromJson);
  }

  static Future<List<ActivityAgendaInfo>> addActivityPerwakilan({
    required int user,
    required int agenda,
    required int people,
  }) async {
    final data = await _request(
      'POST',
      '/activity/perwakilan/add',
      body: {'user': user, 'agenda': agenda, 'people': people},
    );
    return _list(data['agendas'], ActivityAgendaInfo.fromJson);
  }

  static Future<List<ActivityAgendaInfo>> removeActivityPerwakilan({
    required int user,
    required int id,
  }) async {
    final data = await _request(
      'POST',
      '/activity/perwakilan/delete',
      body: {'user': user, 'id': id},
    );
    return _list(data['agendas'], ActivityAgendaInfo.fromJson);
  }

  static Future<List<ActivityAgendaInfo>> saveActivityPerwakilan({
    required int user,
    required int agenda,
    required List<int> people,
  }) async {
    final data = await _request(
      'POST',
      '/activity/agenda/perwakilan/save',
      body: {'user': user, 'agenda': agenda, 'people': people},
    );
    return _list(data['agendas'], ActivityAgendaInfo.fromJson);
  }

  static Future<List<ActivityAgendaInfo>> activityAgendaTemplates({
    required int type,
    required int locality,
  }) async {
    final data = await _request(
      'GET',
      '/activity/agenda/templates?type=$type&locality=$locality',
    );
    return _list(data['agendas'], ActivityAgendaInfo.fromJson);
  }

  static Future<List<ActivityMeetingCandidateInfo>> activityMeetingCandidates({
    int activity = 0,
    int locality = 0,
    String q = '',
    bool forAgenda = false,
  }) async {
    final query = q.trim().isEmpty
        ? ''
        : '&q=${Uri.encodeQueryComponent(q.trim())}';
    final mode = forAgenda ? '&for=agenda' : '';
    final data = await _request(
      'GET',
      '/activity/meeting/perwakilan/candidates?activity=$activity&locality=$locality$query$mode',
    );
    return _list(data['candidates'], ActivityMeetingCandidateInfo.fromJson);
  }

  static Future<List<ActivityMeetingPerwakilanInfo>>
  removeActivityMeetingPerwakilan({required int user, required int id}) async {
    final data = await _request(
      'POST',
      '/activity/meeting/perwakilan/delete',
      body: {'user': user, 'id': id},
    );
    return _list(data['perwakilan'], ActivityMeetingPerwakilanInfo.fromJson);
  }

  static Future<List<ActivityDocumentInfo>> uploadActivityDocument({
    required int user,
    required int activity,
    required String name,
    required String data,
  }) async {
    final res = await _request(
      'POST',
      '/activity/document/upload',
      body: {'user': user, 'activity': activity, 'name': name, 'data': data},
      timeout: const Duration(seconds: 30),
    );
    return _list(res['documents'], ActivityDocumentInfo.fromJson);
  }

  static Future<List<ActivityDocumentInfo>> deleteActivityDocument({
    required int user,
    required int id,
  }) async {
    final res = await _request(
      'POST',
      '/activity/document/delete',
      body: {'user': user, 'id': id},
    );
    return _list(res['documents'], ActivityDocumentInfo.fromJson);
  }

  static Future<String> uploadActivityBanner({
    required int user,
    required String data,
  }) async {
    final res = await _request(
      'POST',
      '/activity/banner',
      body: {'user': user, 'data': data},
    );
    return _s(res['photo']);
  }

  static Future<String> uploadUserAvatar({
    required int user,
    required int id,
    required String data,
  }) async {
    final res = await _request(
      'POST',
      '/users/avatar',
      body: {'user': user, 'id': id, 'data': data},
    );
    return _s(res['avatar']);
  }

  static Future<LiveUser> updateProfile({
    required int user,
    required String name,
    required String email,
    required String tel,
    required String mykad,
    required String address,
  }) async {
    final res = await _request(
      'POST',
      '/profile/update',
      body: {
        'user': user,
        'name': name,
        'email': email,
        'tel': tel,
        'mykad': mykad,
        'address': address,
      },
    );
    return LiveUser.fromJson((res['user'] as Map).cast<String, dynamic>());
  }

  static Future<LiveUser> adminUpdateUser({
    required int user,
    required int id,
    required String name,
    required String email,
    required String tel,
    required String address,
    required String password,
    String mykad = '',
    int stateId = 0,
  }) async {
    final res = await _request(
      'POST',
      '/users/update',
      body: {
        'user': user,
        'id': id,
        'name': name,
        'email': email,
        'tel': tel,
        'address': address,
        'mykad': mykad,
        'state': stateId,
        'password': password,
      },
    );
    return LiveUser.fromJson((res['user'] as Map).cast<String, dynamic>());
  }

  static Future<String> sendMemberEmail({
    required int user,
    required int id,
    required String subject,
    required String message,
    String attachmentName = '',
    String attachmentMime = '',
    String attachmentData = '',
  }) async {
    final res = await _request(
      'POST',
      '/users/email',
      body: {
        'user': user,
        'id': id,
        'subject': subject,
        'message': message,
        'attachment_name': attachmentName,
        'attachment_mime': attachmentMime,
        'attachment_data': attachmentData,
      },
    );
    final info = _s(res['message']);
    return info.isEmpty ? 'E-mel telah dihantar.' : info;
  }

  static Future<void> deleteUser({
    required int user,
    required int id,
    required String password,
  }) async {
    await _request(
      'POST',
      '/users/delete',
      body: {'user': user, 'id': id, 'password': password},
    );
  }

  static Future<List<UserFee>> userFees({required int user}) async {
    final res = await _request('GET', '/user_fees?user=$user');
    final list = res['fees'];
    if (list is! List) return const [];
    return [
      for (final item in list)
        if (item is Map<String, dynamic>) UserFee.fromJson(item),
    ];
  }

  static Future<UserFeeList> userFeeList({required int user}) async {
    final res = await _request('GET', '/user_fees/list?user=$user');
    final list = res['fees'];
    return UserFeeList(
      rows: [
        if (list is List)
          for (final item in list)
            if (item is Map<String, dynamic>) UserFeeRow.fromJson(item),
      ],
      canManage: res['can_manage'] == true,
    );
  }

  static Future<List<FeeMemberInfo>> feeMembers({required int user}) async {
    final res = await _request('GET', '/user_fees/members?user=$user');
    final list = res['members'];
    if (list is! List) return const [];
    return [
      for (final item in list)
        if (item is Map<String, dynamic>) FeeMemberInfo.fromJson(item),
    ];
  }

  static Future<int> createUserFee({
    required int user,
    required int member,
    required int fees,
    required String method,
    String payRef = '',
    required String password,
  }) async {
    final res = await _request(
      'POST',
      '/user_fees/create',
      body: {
        'user': user,
        'member': member,
        'fees': fees,
        'method': method,
        'pay_ref': payRef,
        'password': password,
      },
    );
    final row = res['fee'];
    return row is Map<String, dynamic> ? _i(row['id']) : 0;
  }

  static Future<FeePayResult> payUserFees({
    required int user,
    required List<int> ids,
    required String method,
    String payRef = '',
    required String password,
  }) async {
    final res = await _request(
      'POST',
      '/user_fees/pay',
      timeout: const Duration(seconds: 35),
      body: {
        'user': user,
        'ids': ids,
        'method': method,
        'pay_ref': payRef,
        'password': password,
      },
    );
    return FeePayResult(
      paid: _i(res['paid']),
      billCode: _s(res['bill_code']),
      paymentUrl: _s(res['payment_url']),
    );
  }

  static Future<FeePayResult> payUserFeeOnline({required int fee}) async {
    final res = await _request(
      'POST',
      '/user_fees/pay-online',
      timeout: const Duration(seconds: 35),
      body: {'fee': fee},
    );
    return FeePayResult(
      paid: _i(res['paid']),
      billCode: _s(res['bill_code']),
      paymentUrl: _s(res['payment_url']),
    );
  }

  static Future<int> deleteUserFees({
    required int user,
    required List<int> ids,
    required String password,
  }) async {
    final res = await _request(
      'POST',
      '/user_fees/delete',
      body: {'user': user, 'ids': ids, 'password': password},
    );
    return _i(res['deleted']);
  }

  static Future<bool> checkMyKad(String mykad) async {
    final digits = mykad.replaceAll(RegExp(r'\D'), '');
    final data = await _request(
      'GET',
      '/register/check-mykad?mykad=${Uri.encodeQueryComponent(digits)}',
    );
    return data['exists'] == true;
  }

  static Future<RegisterResult> register({
    required String name,
    required String mykad,
    required String email,
    required String tel,
    required String address,
    required String state,
    required int lokaliti,
    required int fee,
  }) async {
    final data = await _request(
      'POST',
      '/register',
      body: {
        'name': name,
        'mykad': mykad,
        'email': email,
        'tel': tel,
        'address': address,
        'state': state,
        'lokaliti': lokaliti,
        'fee': fee,
      },
      timeout: const Duration(seconds: 35),
    );
    final refNo = _s(data['ref_no']);
    if (refNo.isEmpty) {
      throw ApiException('Respons pendaftaran tidak sah.');
    }
    final user = data['user'];
    return RegisterResult(
      refNo: refNo,
      user: user is Map<String, dynamic> ? LiveUser.fromJson(user) : null,
      billCode: _s(data['bill_code']),
      paymentUrl: _s(data['payment_url']),
      feeTotal: _d(data['fee_total']),
    );
  }

  static Future<ToyyibPayStatus> toyyibPayStatus(String billCode) async {
    final data = await _request(
      'GET',
      '/toyyibpay/status?billcode=${Uri.encodeQueryComponent(billCode)}',
      timeout: const Duration(seconds: 30),
    );
    return ToyyibPayStatus.fromJson(data);
  }

  static Future<BulkRegisterResult> registerBulk({
    required int user,
    required String password,
    required String state,
    required int lokaliti,
    required int fee,
    required List<Map<String, String>> members,
  }) async {
    final data = await _request(
      'POST',
      '/register/bulk',
      body: {
        'user': user,
        'password': password,
        'state': state,
        'lokaliti': lokaliti,
        'fee': fee,
        'members': members,
      },
    );
    final created = <BulkRegisterEntry>[];
    final rawCreated = data['created'];
    if (rawCreated is List) {
      for (final item in rawCreated) {
        if (item is Map) {
          created.add(
            BulkRegisterEntry(
              row: _i(item['row']),
              refNo: _s(item['ref_no']),
              name: _s(item['name']),
            ),
          );
        }
      }
    }
    final errors = <int, Map<String, String>>{};
    final rawErrors = data['errors'];
    if (rawErrors is Map) {
      for (final entry in rawErrors.entries) {
        final row = int.tryParse(entry.key.toString());
        if (row == null || entry.value is! Map) continue;
        final fields = <String, String>{};
        for (final field in (entry.value as Map).entries) {
          final value = field.value?.toString().trim() ?? '';
          if (value.isNotEmpty) fields[field.key.toString()] = value;
        }
        if (fields.isNotEmpty) errors[row] = fields;
      }
    }
    return BulkRegisterResult(
      created: created,
      errors: errors,
      message: _s(data['error']),
    );
  }

  static Future<String> support({
    required String name,
    required String email,
    required String message,
  }) async {
    final data = await _request(
      'POST',
      '/support',
      body: {'name': name, 'email': email, 'message': message},
    );
    final info = _s(data['message']);
    return info.isEmpty
        ? 'E-mel anda telah dihantar. Urus setia akan membalas dalam masa 24 jam.'
        : info;
  }

  static List<LiveUser> _userList(dynamic value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is Map<String, dynamic>) LiveUser.fromJson(item),
    ];
  }

  static List<T> _list<T>(
    dynamic value,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is Map<String, dynamic>) fromJson(item),
    ];
  }
}

class PertubuhanScope {
  const PertubuhanScope({
    required this.id,
    required this.name,
    required this.shortName,
    required this.typeName,
  });

  final int id;
  final String name;
  final String shortName;
  final String typeName;

  String get label => shortName.isEmpty ? name : shortName;
}

class AppSession extends ChangeNotifier {
  AppSession._();

  static final AppSession instance = AppSession._();

  LiveUser? user;
  ProjectInfo? project;
  OrgStats? stats;
  List<LiveUser> waiting = const [];
  String? token;
  PertubuhanScope? scope;

  int get scopeId => scope?.id ?? 0;

  void setScope(PertubuhanScope? value) {
    final next = value == null || value.id <= 0 ? null : value;
    if ((next?.id ?? 0) == scopeId) return;
    scope = next;
    notifyListeners();
  }

  final Map<int, String> _faceStamps = {};

  bool get isLive => user != null;

  String? faceStampFor(int userId) {
    if (_faceStamps.containsKey(userId)) return _faceStamps[userId];
    return user?.id == userId ? user?.faceRegisteredAt : null;
  }

  void faceRecorded(int userId, String registeredAt) {
    _faceStamps[userId] = registeredAt;
    notifyListeners();
  }

  void updateUser(LiveUser value) {
    user = value;
    notifyListeners();
  }

  void start(LoginResult result, {bool remember = true}) {
    user = result.user;
    project = result.project;
    stats = result.stats;
    waiting = result.waiting;
    token = result.session;
    scope = null;
    if (token != null) {
      if (remember) {
        sessionWrite(token!);
      } else {
        sessionWipe();
      }
    }
    notifyListeners();
  }

  void clear() {
    final revoked = token;
    token = null;
    user = null;
    project = null;
    stats = null;
    waiting = const [];
    scope = null;
    sessionWipe();
    if (revoked != null) {
      Api.logoutSession(revoked);
    }
    notifyListeners();
  }
}
