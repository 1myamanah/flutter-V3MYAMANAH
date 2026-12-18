class Member {
  const Member({
    required this.name,
    required this.memberNo,
    required this.ic,
    required this.email,
    required this.phone,
    required this.locality,
    required this.state,
    required this.status,
    required this.feeStatus,
    required this.joined,
    this.photoUrl,
    this.id = 0,
    this.address = '',
    this.typeLabel = '',
    this.role = '',
    this.stateId = 0,
  });

  final int id;
  final String address;
  final String name;
  final String memberNo;
  final String ic;
  final String email;
  final String phone;
  final String locality;
  final String state;
  final String status;
  final String feeStatus;
  final String joined;
  final String? photoUrl;
  final String typeLabel;
  final String role;
  final int stateId;
}

class Payment {
  const Payment({
    required this.ref,
    required this.member,
    required this.type,
    required this.amount,
    required this.date,
    required this.method,
    required this.status,
  });

  final String ref;
  final String member;
  final String type;
  final double amount;
  final String date;
  final String method;
  final String status;
}

class Meeting {
  const Meeting({
    required this.ref,
    required this.title,
    required this.date,
    required this.time,
    required this.location,
    required this.chair,
    required this.attended,
    required this.total,
    required this.status,
    required this.agenda,
  });

  final String ref;
  final String title;
  final String date;
  final String time;
  final String location;
  final String chair;
  final int attended;
  final int total;
  final String status;
  final List<String> agenda;
}

class Activity {
  const Activity({
    required this.ref,
    required this.title,
    required this.type,
    required this.date,
    required this.location,
    required this.fee,
    required this.joined,
    required this.capacity,
    required this.status,
  });

  final String ref;
  final String title;
  final String type;
  final String date;
  final String location;
  final String fee;
  final int joined;
  final int capacity;
  final String status;
}

class FinanceTx {
  const FinanceTx({
    required this.ref,
    required this.description,
    required this.date,
    required this.type,
    required this.category,
    required this.amount,
  });

  final String ref;
  final String description;
  final String date;
  final String type;
  final String category;
  final double amount;
}

class Complaint {
  const Complaint({
    required this.ref,
    required this.title,
    required this.type,
    required this.complainant,
    required this.date,
    required this.priority,
    required this.status,
    required this.officer,
    this.id = 0,
    this.pic = 0,
    this.attach = '',
    this.dateRaw = '',
  });

  final int id;
  final String ref;
  final String title;
  final String type;
  final String complainant;
  final String date;
  final String priority;
  final String status;
  final String officer;
  final int pic;
  final String attach;
  final String dateRaw;

  int? get daysInSystem => daysInSystemFrom(dateRaw);
}

int? daysInSystemFrom(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return null;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final start = DateTime(parsed.year, parsed.month, parsed.day);
  final days = today.difference(start).inDays;
  return days < 0 ? 0 : days;
}

class CommitteeMember {
  const CommitteeMember({
    required this.name,
    required this.role,
    required this.locality,
    required this.email,
    required this.phone,
  });

  final String name;
  final String role;
  final String locality;
  final String email;
  final String phone;
}

class MailItem {
  const MailItem({
    required this.sender,
    required this.subject,
    required this.preview,
    required this.time,
    required this.unread,
  });

  final String sender;
  final String subject;
  final String preview;
  final String time;
  final bool unread;
}

class LocalityStat {
  const LocalityStat({
    required this.name,
    required this.state,
    required this.members,
    required this.percentage,
    required this.coordinator,
  });

  final String name;
  final String state;
  final int members;
  final double percentage;
  final String coordinator;
}

const myAmanahEmail = 'admin@myamanah.my';
const myAmanahPassword = 'amanah123';
const myAmanahOtp = '123456';

const members = <Member>[
  Member(
    name: 'Ahmad Faizal bin Ismail',
    memberNo: 'MYA-MLK-0001',
    ic: '800101-04-5123',
    email: 'ahmad.faizal@myamanah.my',
    phone: '012-345 6789',
    locality: 'Melaka Tengah',
    state: 'Melaka',
    status: 'Aktif',
    feeStatus: 'Dibayar',
    joined: '12 Jan 2024',
  ),
  Member(
    name: 'Nurul Aina binti Roslan',
    memberNo: 'MYA-MLK-0002',
    ic: '910214-04-6688',
    email: 'nurul.aina@myamanah.my',
    phone: '013-882 4410',
    locality: 'Melaka Tengah',
    state: 'Melaka',
    status: 'Aktif',
    feeStatus: 'Dibayar',
    joined: '12 Jan 2024',
  ),
  Member(
    name: 'Muhammad Haziq bin Azman',
    memberNo: 'MYA-JHR-0114',
    ic: '950630-01-5531',
    email: 'haziq.azman@myamanah.my',
    phone: '017-556 9021',
    locality: 'Johor Bahru',
    state: 'Johor',
    status: 'Aktif',
    feeStatus: 'Tertunggak',
    joined: '03 Mac 2024',
  ),
  Member(
    name: 'Siti Zubaidah binti Omar',
    memberNo: 'MYA-SGR-0231',
    ic: '870922-10-7042',
    email: 'zubaidah.omar@myamanah.my',
    phone: '019-771 2034',
    locality: 'Petaling',
    state: 'Selangor',
    status: 'Aktif',
    feeStatus: 'Dibayar',
    joined: '08 Jun 2024',
  ),
  Member(
    name: 'Lim Wei Jian',
    memberNo: 'MYA-PNG-0042',
    ic: '990410-07-8821',
    email: 'weijian.lim@myamanah.my',
    phone: '016-440 7788',
    locality: 'Timur Laut',
    state: 'Pulau Pinang',
    status: 'Baru',
    feeStatus: 'Tertunggak',
    joined: '19 Nov 2026',
  ),
  Member(
    name: 'Arvind Kumar a/l Ramesh',
    memberNo: 'MYA-PRK-0087',
    ic: '930518-08-3310',
    email: 'arvind.kumar@myamanah.my',
    phone: '011-220 4567',
    locality: 'Kinta',
    state: 'Perak',
    status: 'Aktif',
    feeStatus: 'Dibayar',
    joined: '15 Feb 2025',
  ),
  Member(
    name: 'Farah Nabila binti Zulkifli',
    memberNo: 'MYA-NSN-0155',
    ic: '900731-05-4409',
    email: 'farah.nabila@myamanah.my',
    phone: '012-903 1188',
    locality: 'Seremban',
    state: 'Negeri Sembilan',
    status: 'Tidak Aktif',
    feeStatus: 'Tertunggak',
    joined: '21 Apr 2024',
  ),
  Member(
    name: 'Syafiq Roslan bin Hamid',
    memberNo: 'MYA-MLK-0019',
    ic: '960228-04-7715',
    email: 'syafiq.roslan@myamanah.my',
    phone: '018-221 6644',
    locality: 'Alor Gajah',
    state: 'Melaka',
    status: 'Aktif',
    feeStatus: 'Dibayar',
    joined: '05 Mac 2024',
  ),
  Member(
    name: 'Hafizah binti Yusof',
    memberNo: 'MYA-JHR-0203',
    ic: '980114-01-2264',
    email: 'hafizah.yusof@myamanah.my',
    phone: '017-664 9920',
    locality: 'Batu Pahat',
    state: 'Johor',
    status: 'Baru',
    feeStatus: 'Dibayar',
    joined: '27 Nov 2026',
  ),
  Member(
    name: 'Tan Mei Ling',
    memberNo: 'MYA-KUL-0333',
    ic: '880605-14-5588',
    email: 'meiling.tan@myamanah.my',
    phone: '012-772 3355',
    locality: 'Cheras',
    state: 'WP Kuala Lumpur',
    status: 'Aktif',
    feeStatus: 'Dibayar',
    joined: '10 Sep 2025',
  ),
];

const payments = <Payment>[
  Payment(
    ref: 'YR/2026/MLK/0182',
    member: 'Ahmad Faizal bin Ismail',
    type: 'Yuran Tahunan 2026',
    amount: 60,
    date: '08 Dis 2026',
    method: 'FPX',
    status: 'Dibayar',
  ),
  Payment(
    ref: 'YR/2026/MLK/0183',
    member: 'Syafiq Roslan bin Hamid',
    type: 'Yuran Tahunan 2026',
    amount: 60,
    date: '07 Dis 2026',
    method: 'Tunai',
    status: 'Dibayar',
  ),
  Payment(
    ref: 'YR/2026/JHR/0210',
    member: 'Muhammad Haziq bin Azman',
    type: 'Yuran Tahunan 2026',
    amount: 60,
    date: '05 Dis 2026',
    method: 'FPX',
    status: 'Tertunggak',
  ),
  Payment(
    ref: 'YR/2026/SGR/0114',
    member: 'Siti Zubaidah binti Omar',
    type: 'Pendaftaran Ahli',
    amount: 30,
    date: '03 Dis 2026',
    method: 'FPX',
    status: 'Dibayar',
  ),
  Payment(
    ref: 'YR/2026/PNG/0042',
    member: 'Lim Wei Jian',
    type: 'Yuran Tahunan 2026',
    amount: 60,
    date: '01 Dis 2026',
    method: 'Pindahan',
    status: 'Sebahagian',
  ),
  Payment(
    ref: 'YR/2026/PRK/0087',
    member: 'Arvind Kumar a/l Ramesh',
    type: 'Yuran Tahunan 2026',
    amount: 60,
    date: '28 Nov 2026',
    method: 'FPX',
    status: 'Dibayar',
  ),
  Payment(
    ref: 'YR/2026/NSN/0155',
    member: 'Farah Nabila binti Zulkifli',
    type: 'Yuran Tahunan 2025',
    amount: 60,
    date: '25 Nov 2026',
    method: 'Tunai',
    status: 'Tertunggak',
  ),
  Payment(
    ref: 'YR/2026/KUL/0333',
    member: 'Tan Mei Ling',
    type: 'Sumbangan Aktiviti',
    amount: 25,
    date: '22 Nov 2026',
    method: 'FPX',
    status: 'Dibayar',
  ),
];

const meetings = <Meeting>[
  Meeting(
    ref: 'MSY/2026/09',
    title: 'Mesyuarat AJK Bil. 9/2026',
    date: '18 Dis 2026',
    time: '9:00 PG',
    location: 'Bilik Mesyuarat Utama, Wisma Amanah Melaka',
    chair: 'Dato\' Ahmad Faizal',
    attended: 0,
    total: 16,
    status: 'Akan Datang',
    agenda: [
      'Pembentangan laporan kewangan suku keempat',
      'Status permohonan ahli baharu',
      'Persediaan Mesyuarat Agung Tahunan 2027',
      'Hal-hal lain',
    ],
  ),
  Meeting(
    ref: 'MAT/2026',
    title: 'Mesyuarat Agung Tahunan 2026',
    date: '12 Dis 2026',
    time: '8:30 PG',
    location: 'Dewan Wisma Amanah, Melaka',
    chair: 'Dato\' Ahmad Faizal',
    attended: 86,
    total: 120,
    status: 'Akan Datang',
    agenda: [
      'Ucapan Pengerusi',
      'Pembentangan laporan tahunan',
      'Pengesahan penyata kewangan 2026',
      'Pemilihan AJK sesi 2027–2029',
    ],
  ),
  Meeting(
    ref: 'MSY/2026/10',
    title: 'Mesyuarat Kewangan Khas',
    date: '28 Dis 2026',
    time: '11:00 PG',
    location: 'Bilik Mesyuarat Utama, Wisma Amanah Melaka',
    chair: 'Puan Siti Zubaidah',
    attended: 0,
    total: 8,
    status: 'Akan Datang',
    agenda: ['Semakan bajet aktiviti 2027', 'Penyelarasan sumbangan kebajikan'],
  ),
  Meeting(
    ref: 'MSY/2026/08',
    title: 'Mesyuarat Setiausaha Negeri',
    date: '28 Nov 2026',
    time: '10:30 PG',
    location: 'Wisma Amanah Johor Bahru',
    chair: 'Encik Muhammad Haziq',
    attended: 13,
    total: 14,
    status: 'Selesai',
    agenda: [
      'Laporan pendaftaran ahli mengikut negeri',
      'Penyelarasan program Disember',
    ],
  ),
  Meeting(
    ref: 'MSY/2026/07',
    title: 'Mesyuarat AJK Bil. 8/2026',
    date: '21 Nov 2026',
    time: '9:00 PG',
    location: 'Bilik Mesyuarat Utama, Wisma Amanah Melaka',
    chair: 'Dato\' Ahmad Faizal',
    attended: 15,
    total: 16,
    status: 'Selesai',
    agenda: ['Pengesahan minit mesyuarat lalu', 'Pelan Program Bakti Komuniti'],
  ),
  Meeting(
    ref: 'MSY/2026/06',
    title: 'Dialog Pertubuhan Selangor',
    date: '14 Nov 2026',
    time: '2:30 PTG',
    location: 'Dewan Komuniti Petaling',
    chair: 'Puan Nurul Aina',
    attended: 38,
    total: 45,
    status: 'Selesai',
    agenda: [
      'Dialog bersama pimpinan pertubuhan',
      'Keperluan ahli di peringkat akar umbi',
    ],
  ),
];

const activities = <Activity>[
  Activity(
    ref: 'AKT/2026/KMSY/12',
    title: 'Program Bakti Komuniti',
    type: 'Kemasyarakatan',
    date: '14 Dis 2026',
    location: 'Bukit Baru, Melaka',
    fee: 'RM 10',
    joined: 86,
    capacity: 120,
    status: 'Akan Datang',
  ),
  Activity(
    ref: 'AKT/2026/PEND/08',
    title: 'Kursus Kepimpinan Pertubuhan',
    type: 'Pendidikan',
    date: '21 Dis 2026',
    location: 'Wisma Amanah Johor Bahru',
    fee: 'RM 30',
    joined: 42,
    capacity: 60,
    status: 'Akan Datang',
  ),
  Activity(
    ref: 'AKT/2026/KEAG/05',
    title: 'Majlis Tahlil & Doa Selamat',
    type: 'Keagamaan',
    date: '27 Dis 2026',
    location: 'Surau Al-Amanah, Melaka',
    fee: 'Percuma',
    joined: 64,
    capacity: 100,
    status: 'Akan Datang',
  ),
  Activity(
    ref: 'AKT/2027/SUKN/03',
    title: 'Kejohanan Futsal MYAMANAH',
    type: 'Sukan',
    date: '10 Jan 2027',
    location: 'Arena Futsal Shah Alam',
    fee: 'RM 15',
    joined: 96,
    capacity: 128,
    status: 'Pendaftaran Dibuka',
  ),
  Activity(
    ref: 'AKT/2026/KMSY/09',
    title: 'Gotong-Royong Perdana',
    type: 'Kemasyarakatan',
    date: '22 Nov 2026',
    location: 'Taman Merdeka, Johor',
    fee: 'Percuma',
    joined: 118,
    capacity: 150,
    status: 'Selesai',
  ),
  Activity(
    ref: 'AKT/2026/PEND/06',
    title: 'Bengkel Digital Ahli',
    type: 'Pendidikan',
    date: '15 Nov 2026',
    location: 'Dewan Serbaguna Seremban',
    fee: 'RM 20',
    joined: 55,
    capacity: 60,
    status: 'Selesai',
  ),
];

const financeTransactions = <FinanceTx>[
  FinanceTx(
    ref: 'FT/2026/0048',
    description: 'Kutipan yuran keahlian Disember',
    date: '08 Dis 2026',
    type: 'Masuk',
    category: 'Yuran',
    amount: 6420,
  ),
  FinanceTx(
    ref: 'FT/2026/0047',
    description: 'Bantuan kebajikan ahli (kesihatan)',
    date: '06 Dis 2026',
    type: 'Keluar',
    category: 'Kebajikan',
    amount: 1500,
  ),
  FinanceTx(
    ref: 'FT/2026/0046',
    description: 'Sewa dewan Program Bakti Komuniti',
    date: '04 Dis 2026',
    type: 'Keluar',
    category: 'Aktiviti',
    amount: 850,
  ),
  FinanceTx(
    ref: 'FT/2026/0045',
    description: 'Sumbangan penaja program komuniti',
    date: '02 Dis 2026',
    type: 'Masuk',
    category: 'Sumbangan',
    amount: 5000,
  ),
  FinanceTx(
    ref: 'FT/2026/0044',
    description: 'Peralatan mesyuarat & percetakan',
    date: '28 Nov 2026',
    type: 'Keluar',
    category: 'Pentadbiran',
    amount: 320.50,
  ),
  FinanceTx(
    ref: 'FT/2026/0043',
    description: 'Kutipan yuran keahlian November',
    date: '25 Nov 2026',
    type: 'Masuk',
    category: 'Yuran',
    amount: 7180,
  ),
  FinanceTx(
    ref: 'FT/2026/0042',
    description: 'Insentif sukarelawan pertubuhan',
    date: '20 Nov 2026',
    type: 'Keluar',
    category: 'Operasi',
    amount: 1200,
  ),
  FinanceTx(
    ref: 'FT/2026/0041',
    description: 'Bayaran balik kos pengangkutan AJK',
    date: '18 Nov 2026',
    type: 'Keluar',
    category: 'Operasi',
    amount: 460,
  ),
];

const complaints = <Complaint>[
  Complaint(
    ref: 'ADU/2026/0031',
    title: 'Kerosakan lampu di dewan komuniti',
    type: 'Kemudahan',
    complainant: 'Siti Zubaidah binti Omar',
    date: '09 Dis 2026',
    priority: 'Tinggi',
    status: 'Baharu',
    officer: 'Belum ditugaskan',
  ),
  Complaint(
    ref: 'ADU/2026/0030',
    title: 'Kelewatan bantuan kebajikan ahli',
    type: 'Kebajikan',
    complainant: 'Farah Nabila binti Zulkifli',
    date: '08 Dis 2026',
    priority: 'Tinggi',
    status: 'Dalam Tindakan',
    officer: 'Nurul Aina',
  ),
  Complaint(
    ref: 'ADU/2026/0029',
    title: 'Yuran didakwa tidak direkod',
    type: 'Yuran',
    complainant: 'Muhammad Haziq bin Azman',
    date: '06 Dis 2026',
    priority: 'Sederhana',
    status: 'Dalam Tindakan',
    officer: 'Bendahari',
  ),
  Complaint(
    ref: 'ADU/2026/0028',
    title: 'Cadangan aktiviti tambahan pertubuhan',
    type: 'Aktiviti',
    complainant: 'Lim Wei Jian',
    date: '05 Dis 2026',
    priority: 'Rendah',
    status: 'Baharu',
    officer: 'Belum ditugaskan',
  ),
  Complaint(
    ref: 'ADU/2026/0027',
    title: 'Masalah akses portal ahli',
    type: 'Sistem',
    complainant: 'Arvind Kumar a/l Ramesh',
    date: '03 Dis 2026',
    priority: 'Sederhana',
    status: 'Selesai',
    officer: 'Urus Setia',
  ),
  Complaint(
    ref: 'ADU/2026/0026',
    title: 'Aduan bunyi bising program malam',
    type: 'Aktiviti',
    complainant: 'Tan Mei Ling',
    date: '01 Dis 2026',
    priority: 'Rendah',
    status: 'Selesai',
    officer: 'Syafiq Roslan',
  ),
];

const committee = <CommitteeMember>[
  CommitteeMember(
    name: 'Dato\' Ahmad Faizal bin Ismail',
    role: 'Pengerusi',
    locality: 'Melaka Tengah',
    email: 'pengerusi@myamanah.my',
    phone: '012-345 6789',
  ),
  CommitteeMember(
    name: 'Nurul Aina binti Roslan',
    role: 'Timbalan Pengerusi',
    locality: 'Johor Bahru',
    email: 'timbalan@myamanah.my',
    phone: '013-882 4410',
  ),
  CommitteeMember(
    name: 'Muhammad Haziq bin Azman',
    role: 'Setiausaha Agung',
    locality: 'Melaka Tengah',
    email: 'setiausaha@myamanah.my',
    phone: '017-556 9021',
  ),
  CommitteeMember(
    name: 'Siti Zubaidah binti Omar',
    role: 'Bendahari',
    locality: 'Petaling',
    email: 'bendahari@myamanah.my',
    phone: '019-771 2034',
  ),
  CommitteeMember(
    name: 'Syafiq Roslan bin Hamid',
    role: 'AJK Aktiviti',
    locality: 'Alor Gajah',
    email: 'aktiviti@myamanah.my',
    phone: '018-221 6644',
  ),
  CommitteeMember(
    name: 'Hafizah binti Yusof',
    role: 'AJK Keahlian',
    locality: 'Batu Pahat',
    email: 'keahlian@myamanah.my',
    phone: '017-664 9920',
  ),
];

const mails = <MailItem>[
  MailItem(
    sender: 'Urus Setia MYAMANAH',
    subject: 'Jemputan Mesyuarat AJK Bil. 9/2026',
    preview: 'Dengan hormatnya tuan/puan dijemput hadir ke mesyuarat pada 18 Disember 2026...',
    time: '9:12 PG',
    unread: true,
  ),
  MailItem(
    sender: 'Bendahari MYAMANAH',
    subject: 'Penyata kewangan November 2026',
    preview: 'Penyata bank bagi bulan November telah disahkan. Sila semak lampiran...',
    time: '8:40 PG',
    unread: true,
  ),
  MailItem(
    sender: 'Sistem MYAMANAH',
    subject: '3 permohonan ahli menunggu kelulusan',
    preview:
        'Terdapat permohonan keahlian baharu yang memerlukan pengesahan AJK...',
    time: 'Semalam',
    unread: true,
  ),
  MailItem(
    sender: 'Aktiviti MYAMANAH',
    subject: 'Pendaftaran Program Bakti ditutup 12 Dis',
    preview:
        'Slot terhad. Sahkan kehadiran ahli pertubuhan sebelum tarikh tutup...',
    time: '2 hari lalu',
    unread: false,
  ),
];

const localities = <LocalityStat>[
  LocalityStat(
    name: 'Melaka Tengah',
    state: 'Melaka',
    members: 486,
    percentage: 0.92,
    coordinator: 'Dato\' Ahmad Faizal',
  ),
  LocalityStat(
    name: 'Johor Bahru',
    state: 'Johor',
    members: 412,
    percentage: 0.84,
    coordinator: 'Nurul Aina',
  ),
  LocalityStat(
    name: 'Petaling',
    state: 'Selangor',
    members: 389,
    percentage: 0.78,
    coordinator: 'Siti Zubaidah',
  ),
  LocalityStat(
    name: 'Kinta',
    state: 'Perak',
    members: 265,
    percentage: 0.66,
    coordinator: 'Arvind Kumar',
  ),
  LocalityStat(
    name: 'Seremban',
    state: 'Negeri Sembilan',
    members: 198,
    percentage: 0.58,
    coordinator: 'Farah Nabila',
  ),
];

const monthlyFees = <double>[18200, 21400, 19850, 24100, 22600, 26800];
const monthLabels = <String>['Jul', 'Ogos', 'Sep', 'Okt', 'Nov', 'Dis'];

const financeIn = <double>[12400, 15800, 13600, 18900, 17100, 21100];
const financeOut = <double>[9200, 10400, 11800, 10200, 9400, 8650];

const malaysiaStates = <String>[
  'Johor',
  'Kedah',
  'Kelantan',
  'Melaka',
  'Negeri Sembilan',
  'Pahang',
  'Perak',
  'Perlis',
  'Pulau Pinang',
  'Sabah',
  'Sarawak',
  'Selangor',
  'Terengganu',
  'WP Kuala Lumpur',
  'WP Labuan',
  'WP Putrajaya',
];
