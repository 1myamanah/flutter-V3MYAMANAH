<?php
require __DIR__ . '/db.php';

ini_set('display_errors', '0');
ini_set('log_errors', '1');
error_reporting(E_ALL);

$isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
    || (($_SERVER['SERVER_PORT'] ?? '') == 443);
header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: SAMEORIGIN');
header('Referrer-Policy: strict-origin-when-cross-origin');
header('Permissions-Policy: camera=(self), microphone=(), geolocation=()');
header('Cross-Origin-Resource-Policy: same-origin');
if ($isHttps) {
    header('Strict-Transport-Security: max-age=31536000; includeSubDomains');
}
header('Cache-Control: no-store, no-cache, must-revalidate');
header('Pragma: no-cache');

$origin = trim((string) ($_SERVER['HTTP_ORIGIN'] ?? ''));
$corsAllowed = false;
if ($origin !== '') {
    $requestHost = strtolower(preg_replace('/:\d+$/', '', (string) ($_SERVER['HTTP_HOST'] ?? '')));
    $originHost = strtolower((string) (parse_url($origin, PHP_URL_HOST) ?: ''));
    $requestLocal = in_array($requestHost, ['localhost', '127.0.0.1', '::1'], true);
    $originLocal = in_array($originHost, ['localhost', '127.0.0.1', '::1'], true);
    $allowedOrigins = [];
    foreach (explode(',', (string) (getenv('MYAMANAH_ALLOWED_ORIGINS') ?: '')) as $item) {
        $item = rtrim(trim($item), '/');
        if ($item !== '') {
            $allowedOrigins[] = $item;
        }
    }
    $corsAllowed = ($originHost !== '' && $originHost === $requestHost)
        || in_array(rtrim($origin, '/'), $allowedOrigins, true)
        || ($requestLocal && $originLocal);
    if ($corsAllowed) {
        header('Access-Control-Allow-Origin: ' . $origin);
        header('Vary: Origin');
        header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
        header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
        header('Access-Control-Max-Age: 600');
    }
}

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'OPTIONS') {
    http_response_code($origin !== '' && !$corsAllowed ? 403 : 204);
    exit;
}

function respond(array $data, int $status = 200): void
{
    http_response_code($status);
    $json = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    if ($json === false) {
        $json = '{"error":"Ralat pelayan."}';
    }
    $accept = strtolower((string) ($_SERVER['HTTP_ACCEPT_ENCODING'] ?? ''));
    $zlib = (bool) ini_get('zlib.output_compression');
    if (!$zlib && strlen($json) > 1024 && str_contains($accept, 'gzip')
        && !preg_match('/gzip\s*;\s*q=0(?:\.0*)?(?:\s*,|$)/', $accept)
        && function_exists('gzencode')) {
        $gz = gzencode($json, 5);
        if ($gz !== false) {
            header('Content-Encoding: gzip');
            header('Vary: Accept-Encoding');
            $json = $gz;
        }
    }
    header('Content-Length: ' . strlen($json));
    echo $json;
    exit;
}

function fail(string $message, int $status = 400): void
{
    respond(['error' => $message], $status);
}

function body(): array
{
    static $parsed = null;
    if ($parsed !== null) {
        return $parsed;
    }
    $length = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
    if ($length > 67108864) {
        fail('Saiz permintaan melebihi had.', 413);
    }
    $raw = file_get_contents('php://input');
    if ($raw !== false && strlen($raw) > 67108864) {
        fail('Saiz permintaan melebihi had.', 413);
    }
    $json = json_decode($raw ?: '[]', true);
    $parsed = is_array($json) ? $json : [];
    return $parsed;
}

function client_ip(): string
{
    return (string) ($_SERVER['REMOTE_ADDR'] ?? '0.0.0.0');
}

function throttle_file(string $key): string
{
    return myid_store_dir() . DIRECTORY_SEPARATOR . 'thr-' . hash('sha256', $key) . '.json';
}

function throttle_state(string $key, int $window): array
{
    $file = throttle_file($key);
    if (!is_file($file)) {
        return ['start' => 0, 'count' => 0];
    }
    $data = json_decode((string) @file_get_contents($file), true);
    if (!is_array($data)) {
        return ['start' => 0, 'count' => 0];
    }
    $start = (int) ($data['start'] ?? 0);
    $count = (int) ($data['count'] ?? 0);
    if ($start <= 0 || time() - $start > $window) {
        @unlink($file);
        return ['start' => 0, 'count' => 0];
    }
    return ['start' => $start, 'count' => $count];
}

function throttle_check(string $key, int $max, int $window): void
{
    $state = throttle_state($key, $window);
    if ($state['count'] >= $max) {
        $retry = max(1, $window - (time() - $state['start']));
        header('Retry-After: ' . $retry);
        fail('Terlalu banyak cubaan. Sila cuba lagi selepas ' . max(1, (int) ceil($retry / 60)) . ' minit.', 429);
    }
}

function throttle_hit(string $key, int $window): void
{
    $state = throttle_state($key, $window);
    $start = $state['start'] > 0 ? $state['start'] : time();
    @file_put_contents(
        throttle_file($key),
        json_encode(['start' => $start, 'count' => $state['count'] + 1]),
        LOCK_EX
    );
    if (random_int(1, 50) === 1) {
        foreach (glob(myid_store_dir() . DIRECTORY_SEPARATOR . 'thr-*.json') ?: [] as $old) {
            if (@filemtime($old) < time() - 3600) {
                @unlink($old);
            }
        }
    }
}

function throttle_clear(string $key): void
{
    @unlink(throttle_file($key));
}

function project_row(): array
{
    if (!isset($GLOBALS['__project_row'])) {
        $GLOBALS['__project_row'] = db()->query(
            'SELECT id, `_live`, iso, name, version, logo, owner_logo, owner_name, owner_ref_no, owner_tel,
                    owner_email, owner_web, owner_address
             FROM project ORDER BY id LIMIT 1'
        )->fetch() ?: [];
    }
    return $GLOBALS['__project_row'];
}

function project_cache_clear(): void
{
    unset($GLOBALS['__project_row']);
}

function project_live(): bool
{
    return strtoupper((string) (project_row()['_live'] ?? '')) === 'YES';
}

function project_maintenance_error(): string
{
    $tel = trim((string) (project_row()['owner_tel'] ?? ''));
    return 'Sistem sedang dalam mod naiktaraf dan down. Sila hubungi ' . $tel . ' untuk maklumat lanjut.';
}

function system_admin_user(int $userId): array
{
    $user = user_by_id($userId);
    if ($user === null) {
        fail('Pengguna tidak sah.', 400);
    }
    if ((string) $user['type'] !== 'ADMIN') {
        fail('Hanya pentadbir boleh mengakses tetapan sistem.', 403);
    }
    return $user;
}

function system_settings_payload(): array
{
    $row = db()->query('SELECT * FROM project ORDER BY id LIMIT 1')->fetch();
    if (!$row) {
        return [];
    }
    $str = static fn(string $key): string => trim((string) ($row[$key] ?? ''));
    return [
        'id' => (int) $row['id'],
        '_live' => $str('_live'),
        'iso' => $str('iso'),
        'name' => $str('name'),
        'version' => $str('version'),
        'logo' => $str('logo'),
        'smtp_host' => $str('smtp_host'),
        'smtp_port' => $str('smtp_port'),
        'smtp_email' => $str('smtp_email'),
        'ftp_host' => $str('ftp_host'),
        'ftp_port' => $str('ftp_port'),
        'ftp_encryption' => $str('ftp_encryption'),
        'ftp_username' => $str('ftp_username'),
        'db_host' => $str('db_host'),
        'db_name' => $str('db_name'),
        'db_user' => $str('db_user'),
        'ivoter_api_url' => $str('ivoter_api_url'),
        'sisAhliV1_api_url' => $str('sisAhliV1_api_url'),
        'firebase_project_id' => $str('firebase_project_id'),
        'firebase_api_key' => $str('firebase_api_key'),
        'firebase_auth_domain' => $str('firebase_auth_domain'),
        'firebase_app_id' => $str('firebase_app_id'),
        'firebase_sender_id' => $str('firebase_sender_id'),
        'firebase_measurement_id' => $str('firebase_measurement_id'),
        'firebase_vapid_key' => firebase_vapid_key_from_raw($str('firebase_service_account')),
        'firebase_service_account_email' => (static function (string $raw): string {
            $json = json_decode($raw, true);
            return is_array($json) ? trim((string) ($json['client_email'] ?? '')) : '';
        })($str('firebase_service_account')),
        'sqlconnect_service_id' => $str('sqlconnect_service_id'),
        'sqlconnect_location' => $str('sqlconnect_location'),
        'sqlconnect_instance_id' => $str('sqlconnect_instance_id'),
        'sqlconnect_database' => $str('sqlconnect_database'),
        'has_smtp_passw' => $str('smtp_passw') !== '',
        'has_ftp_passw' => $str('ftp_passw') !== '',
        'has_db_passw' => $str('db_passw') !== '',
        'has_ivoter_api_key' => $str('ivoter_api_key') !== '',
        'has_sisAhliV1_api_key' => $str('sisAhliV1_api_key') !== '',
        'has_firebase_service_account' => (static function (string $raw): bool {
            $json = json_decode($raw, true);
            return is_array($json)
                && trim((string) ($json['client_email'] ?? '')) !== ''
                && trim((string) ($json['private_key'] ?? '')) !== '';
        })($str('firebase_service_account')),
        'firebase_enabled' => firebase_enabled(),
    ];
}

function lokaliti_iso_select(): string
{
    static $select = null;
    if ($select === null) {
        $has = db()->query("SHOW COLUMNS FROM lokaliti LIKE 'iso'")->fetch();
        $select = $has ? 'l.iso' : "'' AS iso";
    }
    return $select;
}

function lokaliti_has_name2(): bool
{
    static $has = null;
    if ($has === null) {
        $has = (bool) db()->query("SHOW COLUMNS FROM lokaliti LIKE '2name'")->fetch();
    }
    return $has;
}

function lokaliti_people_has_column(string $column): bool
{
    static $cols = null;
    if ($cols === null) {
        $cols = [];
        try {
            foreach (db()->query('SHOW COLUMNS FROM lokaliti_people')->fetchAll(PDO::FETCH_COLUMN) as $name) {
                $cols[(string) $name] = true;
            }
        } catch (Throwable $e) {
            $cols = [];
        }
    }
    return isset($cols[$column]);
}

function lokaliti_name2_select(string $alias, string $column): string
{
    return lokaliti_has_name2() ? "`$alias`.`2name` AS $column" : "'' AS $column";
}

function face_supported(): bool
{
    static $supported = null;
    if ($supported === null) {
        $supported = (bool) db()->query("SHOW COLUMNS FROM user LIKE 'face_image'")->fetch();
    }
    return $supported;
}

function face_image_clean(string $raw): string
{
    $raw = trim($raw);
    if (str_starts_with($raw, 'data:')) {
        $comma = strpos($raw, ',');
        $raw = $comma === false ? '' : substr($raw, $comma + 1);
    }
    return preg_replace('/\s+/', '', $raw) ?? '';
}

function face_image_valid(string $image): bool
{
    if (strlen($image) < 500 || strlen($image) > 4000000) {
        return false;
    }
    $bytes = base64_decode($image, true);
    if ($bytes === false) {
        return false;
    }
    return str_starts_with($bytes, "\xFF\xD8\xFF") || str_starts_with($bytes, "\x89PNG");
}

function face_descriptor_vector($candidate): ?array
{
    if (!is_array($candidate)) {
        return null;
    }
    $vector = [];
    foreach ($candidate as $value) {
        if (!is_numeric($value)) {
            return null;
        }
        $vector[] = (float) $value;
    }
    return count($vector) === 128 ? $vector : null;
}

function face_descriptor_templates(string $raw): array
{
    $raw = trim($raw);
    if ($raw === '') {
        return [];
    }
    $decoded = json_decode($raw, true);
    if (is_array($decoded)) {
        $list = isset($decoded['templates']) && is_array($decoded['templates'])
            ? $decoded['templates']
            : $decoded;
        $templates = [];
        foreach ($list as $item) {
            $vector = face_descriptor_vector($item);
            if ($vector !== null) {
                $templates[] = $vector;
            }
        }
        return $templates;
    }
    $vector = face_descriptor_vector(preg_split('/[\s,]+/', $raw) ?: []);
    return $vector === null ? [] : [$vector];
}

function face_descriptor_encode(array $templates): string
{
    return (string) json_encode(['v' => 2, 'templates' => array_values($templates)]);
}

function face_distance(array $a, array $b): float
{
    $sum = 0.0;
    for ($i = 0; $i < 128; $i++) {
        $delta = $a[$i] - $b[$i];
        $sum += $delta * $delta;
    }
    return sqrt($sum);
}

function membership_current_sql(string $alias): string
{
    return "$alias.id = COALESCE(
        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = $alias.user AND x.status = 'ACTIVE'),
        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = $alias.user)
    )";
}

function current_lokaliti_id(int $userId): int
{
    $stmt = db()->prepare(
        'SELECT COALESCE(
            (SELECT lokaliti FROM lokaliti_people WHERE user = ? AND status = \'ACTIVE\' ORDER BY id DESC LIMIT 1),
            (SELECT lokaliti FROM lokaliti_people WHERE user = ? ORDER BY id DESC LIMIT 1)
        )'
    );
    $stmt->execute([$userId, $userId]);
    return (int) ($stmt->fetchColumn() ?: 0);
}

function request_scope_id(): int
{
    static $scope = null;
    if ($scope === null) {
        $scope = max(0, (int) ($_GET['scope'] ?? 0));
    }
    return $scope;
}

function lokaliti_maps(): array
{
    if (!isset($GLOBALS['__lokaliti_maps'])) {
        $parents = [];
        $children = [];
        foreach (db()->query('SELECT id, parent FROM lokaliti') as $row) {
            $id = (int) $row['id'];
            $parent = (int) $row['parent'];
            $parents[$id] = $parent;
            $children[$parent][] = $id;
        }
        $GLOBALS['__lokaliti_maps'] = [$parents, $children];
    }
    return $GLOBALS['__lokaliti_maps'];
}

function lokaliti_descendant_ids(int $root): array
{
    if ($root <= 0) {
        return [];
    }
    [, $children] = lokaliti_maps();
    $ids = [$root => true];
    $queue = [$root];
    while ($queue) {
        $node = array_shift($queue);
        foreach ($children[$node] ?? [] as $child) {
            if (!isset($ids[$child])) {
                $ids[$child] = true;
                $queue[] = $child;
            }
        }
    }
    return array_keys($ids);
}

function user_select(): string
{
    $face = face_supported() ? 'u.face_registered_at' : 'NULL AS face_registered_at';
    return 'SELECT u.id, u.ref_no, u.name, u.email, u.tel, u.mykad, u.address, u.avatar,
                   u.type, u.status, u.state AS state_id, ' . $face . ', u.date_reg AS date_start,
                   r.name AS role_name, l.name AS lokaliti_name, ' . lokaliti_name2_select('l', 'lokaliti_name2') . ', lt.name AS lokaliti_type
            FROM user u
            LEFT JOIN lokaliti_people lp
                   ON lp.id = COALESCE(
                        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = u.id AND x.status = \'ACTIVE\'),
                        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = u.id)
                   )
            LEFT JOIN role r ON r.id = lp.role
            LEFT JOIN lokaliti l ON l.id = lp.lokaliti
            LEFT JOIN lokaliti_type lt ON lt.id = l.type';
}

function user_by_id(int $id): ?array
{
    $stmt = db()->prepare(user_select() . ' WHERE u.id = ?');
    $stmt->execute([$id]);
    $row = $stmt->fetch();
    return $row ?: null;
}

function confirm_secret(): string
{
    static $secret = null;
    if ($secret === null) {
        $file = __DIR__ . '/confirm_secret.php';
        $secret = is_file($file) ? (string) require $file : 'myamanah-confirm-fallback';
    }
    return $secret;
}

function confirm_token(int $userId, int $cawanganId, int $days = 14): string
{
    $exp = time() + $days * 86400;
    $payload = $userId . '.' . $cawanganId . '.' . $exp;
    $sig = hash_hmac('sha256', $payload, confirm_secret());
    $raw = rtrim(strtr(base64_encode($payload . '.' . $sig), '+/', '-_'), '=');
    return $raw;
}

function confirm_parse(string $token): ?array
{
    $raw = strtr($token, '-_', '+/');
    $pad = strlen($raw) % 4;
    if ($pad > 0) {
        $raw .= str_repeat('=', 4 - $pad);
    }
    $decoded = base64_decode($raw, true);
    if ($decoded === false) {
        return null;
    }
    $parts = explode('.', $decoded);
    if (count($parts) !== 4) {
        return null;
    }
    [$uid, $cawangan, $exp, $sig] = $parts;
    if (!ctype_digit($uid) || !ctype_digit($cawangan) || !ctype_digit($exp)) {
        return null;
    }
    if ((int) $exp < time()) {
        return null;
    }
    $calc = hash_hmac('sha256', $uid . '.' . $cawangan . '.' . $exp, confirm_secret());
    if (!hash_equals($calc, $sig)) {
        return null;
    }
    return ['id' => (int) $uid, 'cawangan' => (int) $cawangan, 'exp' => (int) $exp];
}

function login_payload(array $user, ?string $session = null): array
{
    return [
        'user' => $user,
        'project' => project_row(),
        'stats' => stats(),
        'waiting' => waiting_users(),
        'session' => $session ?? auth_session_put(['user' => (int) $user['id']]),
    ];
}

const AUTH_SESSION_TTL = 604800; // 7 hari tanpa aktiviti

function auth_session_put(array $data): string
{
    $id = bin2hex(random_bytes(32));
    $data['exp'] = time() + AUTH_SESSION_TTL;
    @file_put_contents(
        myid_store_dir() . DIRECTORY_SEPARATOR . 'auth-' . $id . '.json',
        json_encode($data),
        LOCK_EX
    );
    foreach (glob(myid_store_dir() . DIRECTORY_SEPARATOR . 'auth-*.json') ?: [] as $old) {
        $meta = json_decode((string) @file_get_contents($old), true);
        if (!is_array($meta) || (int) ($meta['exp'] ?? 0) < time()) {
            @unlink($old);
        }
    }
    return $id;
}

function auth_session_touch(string $id): ?array
{
    if (!preg_match('/^[a-f0-9]{64}$/', $id)) {
        return null;
    }
    $file = myid_store_dir() . DIRECTORY_SEPARATOR . 'auth-' . $id . '.json';
    if (!is_file($file)) {
        return null;
    }
    $data = json_decode((string) @file_get_contents($file), true);
    if (!is_array($data) || (int) ($data['exp'] ?? 0) < time()) {
        @unlink($file);
        return null;
    }
    if (time() - (int) @filemtime($file) > 60) {
        $data['exp'] = time() + AUTH_SESSION_TTL;
        @file_put_contents($file, json_encode($data), LOCK_EX);
        @touch($file);
    }
    return $data;
}

function auth_session_forget(string $id): void
{
    if (!preg_match('/^[a-f0-9]{64}$/', $id)) {
        return;
    }
    @unlink(myid_store_dir() . DIRECTORY_SEPARATOR . 'auth-' . $id . '.json');
}

function auth_bearer_token(): string
{
    $header = trim((string) ($_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? ''));
    if ($header === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $key => $value) {
            if (strcasecmp((string) $key, 'Authorization') === 0) {
                $header = trim((string) $value);
                break;
            }
        }
    }
    if (preg_match('/^Bearer\s+([a-f0-9]{64})$/i', $header, $match)) {
        return strtolower($match[1]);
    }
    $alt = trim((string) ($_SERVER['HTTP_X_API_TOKEN'] ?? ''));
    if (preg_match('/^[a-f0-9]{64}$/i', $alt)) {
        return strtolower($alt);
    }
    return '';
}

function auth_context_token(): string
{
    $token = auth_bearer_token();
    if ($token === '') {
        $queryToken = trim((string) ($_GET['token'] ?? ''));
        if (preg_match('/^[a-f0-9]{64}$/i', $queryToken)) {
            $token = strtolower($queryToken);
        }
    }
    return $token;
}

function auth_user(): ?array
{
    $user = $GLOBALS['auth_user'] ?? null;
    return is_array($user) ? $user : null;
}

function auth_is_management(): bool
{
    $user = auth_user();
    return $user !== null && in_array((string) $user['type'], ACTIVITY_MANAGEMENT_TYPES, true);
}

function auth_is_admin(): bool
{
    $user = auth_user();
    return $user !== null && (string) $user['type'] === 'ADMIN';
}

function auth_target_user(int $requestedId, bool $allowManagement = true): array
{
    $self = auth_user();
    if ($self === null) {
        fail('Sesi log masuk diperlukan.', 401);
    }
    $selfId = (int) $self['id'];
    $targetId = $requestedId > 0 ? $requestedId : $selfId;
    if ($targetId !== $selfId && !($allowManagement && auth_is_management())) {
        fail('Anda tiada kebenaran untuk mengakses rekod pengguna ini.', 403);
    }
    $target = $targetId === $selfId ? $self : user_by_id($targetId);
    if ($target === null) {
        fail('Akaun tidak ditemui.', 404);
    }
    return $target;
}

function route_allows_public(string $method, string $path, array $segments): bool
{
    if ($method === 'GET' || $method === 'HEAD') {
        if (in_array($path, [
            '/', '/health', '/google/status', '/mydigitalid/status',
            '/mydigitalid/authorize', '/mydigitalid/callback', '/mydigitalid/session',
            '/session', '/session/check', '/activity/public', '/activities/public', '/project', '/project/logo',
            '/stats', '/states', '/fees', '/activity_types', '/lokaliti', '/lokaliti_types',
            '/confirm', '/toyyibpay/status', '/register/check-mykad', '/firebase/config',
        ], true)) {
            return true;
        }
        if (count($segments) === 3 && $segments[0] === 'upload'
            && in_array($segments[1], ['avatar', 'activity'], true)) {
            return true;
        }
        return false;
    }
    if ($method === 'POST') {
        return in_array($path, [
            '/login', '/google-login', '/face-login', '/logout',
            '/register', '/support', '/confirm', '/toyyibpay/callback',
            '/firebase-login', '/firebase/phone-otp/send', '/firebase/phone-otp/verify',
            '/firebase/phone-otp/login/send', '/firebase/phone-otp/login/verify',
        ], true);
    }
    return false;
}

const ACTIVITY_TYPES = [
    'MESYUARAT AGUNG TAHUNAN',
    'MESYUARAT PENGURUSAN',
    'MESYUARAT ARAHAN KHUSUS',
    'KARNIVAL KEBANGSAAN',
    'KEM PERDANA NEGERI',
    'KEMASYARAKATAN/KEBAJIKAN',
    'PENDIDIKAN/LATIHAN',
    'LAIN-LAIN',
];

const ACTIVITY_STATUSES = ['WAITING', 'ON PROGRESS', 'DONE'];

const ACTIVITY_MANAGEMENT_TYPES = ['ADMIN', 'MANAGER', 'STAFF'];

const ACTIVITY_PAY_METHODS = ['CASH', 'FPX', 'TRANSFER'];

const ACTIVITY_ATTEND_STATUSES = ['MAYBE', 'HADIR', 'TIDAK HADIR'];

const FEE_PAY_METHODS = ['CASH', 'FPX', 'CARD', 'E-WALLET'];

function activity_type_supported(): bool
{
    static $supported = null;
    if ($supported === null) {
        $supported = (bool) db()->query("SHOW TABLES LIKE 'activity_type'")->fetchColumn();
    }
    return $supported;
}

function activity_type_column(string $column): bool
{
    static $columns = null;
    if ($columns === null) {
        $columns = [];
        if (activity_type_supported()) {
            foreach (db()->query('SHOW COLUMNS FROM activity_type')->fetchAll(PDO::FETCH_COLUMN) as $name) {
                $columns[strtolower((string) $name)] = true;
            }
        }
    }
    return isset($columns[strtolower($column)]);
}

function activity_table_supported(string $table): bool
{
    static $cache = [];
    $key = strtolower($table);
    if (!array_key_exists($key, $cache)) {
        $safe = preg_replace('/[^a-z0-9_]/i', '', $table);
        $cache[$key] = (bool) db()->query("SHOW TABLES LIKE '$safe'")->fetchColumn();
    }
    return $cache[$key];
}

function activity_table_column(string $table, string $column): bool
{
    static $cache = [];
    $key = strtolower($table) . '.' . strtolower($column);
    if (!array_key_exists($key, $cache)) {
        $cache[$key] = false;
        if (activity_table_supported($table)) {
            $safe = str_replace('`', '', $table);
            foreach (db()->query("SHOW COLUMNS FROM `$safe`")->fetchAll(PDO::FETCH_COLUMN) as $name) {
                if (strtolower((string) $name) === strtolower($column)) {
                    $cache[$key] = true;
                    break;
                }
            }
        }
    }
    return $cache[$key];
}

function activity_table_columns(string $table): array
{
    static $cache = [];
    $key = strtolower($table);
    if (!array_key_exists($key, $cache)) {
        $columns = [];
        if (activity_table_supported($table)) {
            $safe = str_replace('`', '', $table);
            foreach (db()->query("SHOW COLUMNS FROM `$safe`")->fetchAll(PDO::FETCH_COLUMN) as $name) {
                $columns[strtolower((string) $name)] = true;
            }
        }
        $cache[$key] = $columns;
    }
    return $cache[$key];
}

function activity_hadir_status_supported(): bool
{
    return activity_table_column('activity_hadir', 'status');
}

function activity_agenda_supported(): bool
{
    return activity_table_supported('activity_agenda') && activity_table_supported('agenda');
}

function activity_perwakilan_supported(): bool
{
    return activity_agenda_supported() && activity_table_supported('activity_perwakilan');
}

function activity_agenda_wajib_perwakilan($raw): ?int
{
    if ($raw === null || $raw === '') {
        return null;
    }
    if (is_string($raw) && !is_numeric(trim($raw))) {
        return null;
    }
    $qty = (int) $raw;
    return $qty > 0 ? $qty : null;
}

function activity_perwakilan_people_column(): string
{
    $cols = activity_table_columns('activity_perwakilan');
    if (isset($cols['people'])) {
        return 'people';
    }
    if (isset($cols['perwakilan'])) {
        return 'perwakilan';
    }
    return 'people';
}

function activity_perwakilan_insert(int $agendaId, int $lokaliti, int $peopleId, int $actorId): int
{
    $cols = activity_table_columns('activity_perwakilan');
    $peopleCol = activity_perwakilan_people_column();
    $fields = ['activity_agenda', 'lokaliti', "`$peopleCol`", 'reg_user'];
    $values = ['?', '?', '?', '?'];
    $params = [$agendaId, $lokaliti, $peopleId, $actorId];
    if (isset($cols['approve_date'])) {
        $fields[] = 'approve_date';
        $values[] = 'NOW()';
    }
    if (isset($cols['approve_user'])) {
        $fields[] = 'approve_user';
        $values[] = '?';
        $params[] = $actorId;
    }
    db()->prepare(
        'INSERT INTO activity_perwakilan (' . implode(', ', $fields) . ')
         VALUES (' . implode(', ', $values) . ')'
    )->execute($params);
    return (int) db()->lastInsertId();
}

function activity_agenda_perwakilan_missing(int $activityId, int $typeId): ?string
{
    if ($activityId <= 0 || !activity_perwakilan_supported()) {
        return null;
    }
    if (activity_type_group($typeId) !== 'MESYUARAT') {
        return null;
    }
    if (!activity_table_column('agenda', 'wajib_perwakilan')) {
        return null;
    }
    $stmt = db()->prepare(
        "SELECT aa.id, ag.title, ag.wajib_perwakilan,
                (SELECT COUNT(*) FROM activity_perwakilan ap WHERE ap.activity_agenda = aa.id) AS selected
         FROM activity_agenda aa
         JOIN agenda ag ON ag.id = aa.agenda
         WHERE aa.activity = ? AND ag.wajib_perwakilan IS NOT NULL AND ag.wajib_perwakilan > 0
         ORDER BY ag.sort ASC, ag.id ASC, aa.id ASC"
    );
    $stmt->execute([$activityId]);
    foreach ($stmt->fetchAll() as $row) {
        $qty = (int) $row['wajib_perwakilan'];
        if ((int) $row['selected'] !== $qty) {
            return 'Pilih ' . $qty . ' perwakilan untuk agenda "' . (string) $row['title'] . '".';
        }
    }
    return null;
}

function activity_meeting_reps_supported(): bool
{
    return activity_perwakilan_supported();
}

function attachment_supported(): bool
{
    return activity_table_supported('attachment');
}

function activity_gmap_supported(): bool
{
    return activity_table_column('activity', 'gmap');
}

function activity_locality_info(int $localityId): array
{
    static $cache = [];
    if (!array_key_exists($localityId, $cache)) {
        $typeId = 0;
        $typeName = '';
        if ($localityId > 0) {
            $stmt = db()->prepare(
                'SELECT l.type, lt.name
                 FROM lokaliti l
                 LEFT JOIN lokaliti_type lt ON lt.id = l.type
                 WHERE l.id = ? LIMIT 1'
            );
            $stmt->execute([$localityId]);
            $row = $stmt->fetch();
            if ($row) {
                $typeId = (int) ($row['type'] ?? 0);
                $typeName = (string) ($row['name'] ?? '');
            }
        }
        $cache[$localityId] = ['type_id' => $typeId, 'type_name' => $typeName];
    }
    return $cache[$localityId];
}

function activity_agenda_template_ids(int $activityId, int $typeId, int $localityId): array
{
    if (!activity_agenda_supported()) {
        return [];
    }
    $ids = [];
    $locality = activity_locality_info($localityId);
    $typeIdString = (string) $locality['type_id'];
    $typeNameUpper = strtoupper($locality['type_name']);
    $agCols = activity_table_columns('agenda');
    $agTypeCol = isset($agCols['activity_type']) ? 'activity_type'
        : (isset($agCols['meeting_type']) ? 'meeting_type' : '');
    $agLtCol = isset($agCols['lokaliti_type']) ? 'lokaliti_type'
        : (isset($agCols['localiti_type']) ? 'localiti_type' : '');
    $where = [];
    $params = [];
    if ($agTypeCol !== '') {
        $where[] = "`$agTypeCol` IN (0, ?)";
        $params[] = $typeId;
    }
    if ($agLtCol !== '') {
        $clauses = ["`$agLtCol` IS NULL", "TRIM(CAST(`$agLtCol` AS CHAR)) IN ('', '0')"];
        if ($typeIdString !== '0') {
            $clauses[] = "TRIM(CAST(`$agLtCol` AS CHAR)) = ?";
            $params[] = $typeIdString;
        }
        if ($typeNameUpper !== '') {
            $clauses[] = "UPPER(TRIM(CAST(`$agLtCol` AS CHAR))) = ?";
            $params[] = $typeNameUpper;
        }
        $where[] = '(' . implode(' OR ', $clauses) . ')';
    }
    $order = (isset($agCols['sort']) ? '`sort` ASC, ' : '') . '`id` ASC';
    $sql = 'SELECT id FROM agenda'
        . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
        . ' ORDER BY ' . $order;
    $stmt = db()->prepare($sql);
    $stmt->execute($params);
    foreach ($stmt->fetchAll(PDO::FETCH_COLUMN) as $id) {
        $id = (int) $id;
        if ($id > 0) {
            $ids[$id] = true;
        }
    }
    if (activity_table_supported('lokaliti_agenda')) {
        $laCols = activity_table_columns('lokaliti_agenda');
        if (isset($laCols['agenda'])) {
            $laWhere = [];
            $laParams = [];
            $laLtCol = isset($laCols['lokaliti_type']) ? 'lokaliti_type'
                : (isset($laCols['localiti_type']) ? 'localiti_type' : '');
            if ($laLtCol !== '') {
                $clauses = ["`$laLtCol` IS NULL", "TRIM(CAST(`$laLtCol` AS CHAR)) IN ('', '0')"];
                if ($typeIdString !== '0') {
                    $clauses[] = "TRIM(CAST(`$laLtCol` AS CHAR)) = ?";
                    $laParams[] = $typeIdString;
                }
                if ($typeNameUpper !== '') {
                    $clauses[] = "UPPER(TRIM(CAST(`$laLtCol` AS CHAR))) = ?";
                    $laParams[] = $typeNameUpper;
                }
                $laWhere[] = '(' . implode(' OR ', $clauses) . ')';
            }
            if (isset($laCols['lokaliti'])) {
                $laWhere[] = '(`lokaliti` IS NULL OR `lokaliti` IN (0, ?))';
                $laParams[] = $localityId;
            }
            if (isset($laCols['activity'])) {
                $laWhere[] = '(`activity` IS NULL OR `activity` IN (0, ?))';
                $laParams[] = $activityId;
            }
            if (isset($laCols['activity_type'])) {
                $laWhere[] = '(`activity_type` IS NULL OR `activity_type` IN (0, ?))';
                $laParams[] = $typeId;
            }
            $sql = 'SELECT DISTINCT agenda FROM lokaliti_agenda'
                . ($laWhere ? ' WHERE ' . implode(' AND ', $laWhere) : '')
                . ' ORDER BY agenda ASC';
            $stmt = db()->prepare($sql);
            $stmt->execute($laParams);
            foreach ($stmt->fetchAll(PDO::FETCH_COLUMN) as $id) {
                $id = (int) $id;
                if ($id > 0) {
                    $ids[$id] = true;
                }
            }
        }
    }
    return array_keys($ids);
}

function activity_agenda_templates_payload(int $typeId, int $localityId): array
{
    if (!activity_agenda_supported() || $typeId <= 0 || $localityId <= 0) {
        return [];
    }
    if (activity_type_group($typeId) !== 'MESYUARAT') {
        return [];
    }
    $ids = activity_agenda_template_ids(0, $typeId, $localityId);
    if (!$ids) {
        return [];
    }
    $agCols = activity_table_columns('agenda');
    $titleExpr = isset($agCols['title']) ? 'title'
        : (isset($agCols['agenda']) ? 'agenda' : "''");
    $sortExpr = isset($agCols['sort']) ? 'sort' : '0';
    $wajibCsExpr = isset($agCols['wajib_cadang_sokong']) ? 'wajib_cadang_sokong' : "'NO'";
    $wajibPwExpr = isset($agCols['wajib_perwakilan']) ? 'wajib_perwakilan' : 'NULL';
    $placeholders = implode(',', array_fill(0, count($ids), '?'));
    $stmt = db()->prepare(
        "SELECT id, $titleExpr AS title, $sortExpr AS sort,
                $wajibCsExpr AS wajib_cadang_sokong, $wajibPwExpr AS wajib_perwakilan
         FROM agenda
         WHERE id IN ($placeholders)
         ORDER BY $sortExpr ASC, id ASC"
    );
    $stmt->execute(array_map('intval', $ids));
    $qty = activity_type_qty_perwakilan($typeId);
    $result = [];
    foreach ($stmt->fetchAll() as $row) {
        $result[] = [
            'id' => 0,
            'agenda' => (int) $row['id'],
            'title' => (string) $row['title'],
            'sort' => (int) $row['sort'],
            'wajib_cadang_sokong' => strtoupper((string) $row['wajib_cadang_sokong']) === 'YES',
            'wajib_perwakilan' => activity_agenda_wajib_perwakilan($row['wajib_perwakilan'] ?? null),
            'result' => '',
            'pencadang' => 0,
            'pencadang_name' => '',
            'penyokong' => 0,
            'penyokong_name' => '',
            'qty_perwakilan' => $qty,
            'perwakilan' => [],
        ];
    }
    return $result;
}

function activity_type_group(int $typeId): string
{
    if ($typeId <= 0 || !activity_type_supported() || !activity_type_column('type')) {
        return '';
    }
    $stmt = db()->prepare('SELECT type FROM activity_type WHERE id = ? LIMIT 1');
    $stmt->execute([$typeId]);
    return strtoupper((string) ($stmt->fetchColumn() ?: ''));
}

function activity_type_qty_perwakilan(int $typeId): int
{
    if ($typeId <= 0 || !activity_type_supported() || !activity_type_column('qty_perwakilan')) {
        return 0;
    }
    $stmt = db()->prepare('SELECT qty_perwakilan FROM activity_type WHERE id = ? LIMIT 1');
    $stmt->execute([$typeId]);
    $value = $stmt->fetchColumn();
    return $value === null ? 0 : max(0, (int) $value);
}

function activity_type_day_calmdown(int $typeId): ?int
{
    if ($typeId <= 0 || !activity_type_supported() || !activity_type_column('day_calmdown')) {
        return null;
    }
    $stmt = db()->prepare('SELECT day_calmdown FROM activity_type WHERE id = ? LIMIT 1');
    $stmt->execute([$typeId]);
    $value = $stmt->fetchColumn();
    if ($value === null || $value === '') {
        return null;
    }
    return max(0, (int) $value);
}

function activity_pay_method_code(string $method): string
{
    $method = trim($method);
    $map = [
        'CASH' => 'CASH',
        'FPX' => 'FPX',
        'TRANSFER' => 'TRANSFER',
        'Tunai' => 'CASH',
        'Pindahan Bank' => 'TRANSFER',
        'DuitNow/QR' => 'FPX',
        'Lain-lain' => 'TRANSFER',
    ];
    return $map[$method] ?? '';
}

function activity_select(): string
{
    $typeIso = activity_type_supported()
        ? 'at.iso AS type_iso, at.name AS type_name'
        : "'' AS type_iso, '' AS type_name";
    $typeGroup = activity_type_supported() && activity_type_column('type')
        ? 'at.type AS type_group'
        : "'' AS type_group";
    $typeJoin = activity_type_supported() ? ' LEFT JOIN activity_type at ON at.id = a.type' : '';
    $hadirWhere = activity_hadir_status_supported() ? " AND h.status = 'HADIR'" : '';
    $gmapExpr = activity_gmap_supported() ? 'a.gmap' : "'' AS gmap";
    return "SELECT a.id, a.locality, a.type, a.status, a.ref_no, a.name,
                   DATE_FORMAT(a.date_start, '%Y-%m-%d %H:%i') AS date_start,
                   DATE_FORMAT(a.date_end, '%Y-%m-%d %H:%i') AS date_end,
                   a.venue, $gmapExpr, a.fees, a.photo, a.reg_user, $typeIso, $typeGroup,
                   l.name AS lokaliti_name, " . lokaliti_name2_select('l', 'lokaliti_name2') . ", lt.name AS lokaliti_type,
                   (SELECT COUNT(*) FROM activity_hadir h WHERE h.activity = a.id$hadirWhere) AS hadir
            FROM activity a" . $typeJoin . "
            LEFT JOIN lokaliti l ON l.id = a.locality
            LEFT JOIN lokaliti_type lt ON lt.id = l.type";
}

function activity_hadir_count(int $activityId): int
{
    $statusWhere = activity_hadir_status_supported() ? " AND status = 'HADIR'" : '';
    $stmt = db()->prepare("SELECT COUNT(*) FROM activity_hadir WHERE activity = ?$statusWhere");
    $stmt->execute([$activityId]);
    return (int) $stmt->fetchColumn();
}

function activity_sync_agenda(int $activityId, int $typeId, bool $typeChanged = false): void
{
    if ($activityId <= 0 || !activity_agenda_supported()) {
        return;
    }
    if ($typeChanged) {
        $dirty = 0;
        $stmt = db()->prepare(
            "SELECT COUNT(*) FROM activity_agenda
             WHERE activity = ? AND (TRIM(COALESCE(result, '')) <> '' OR pencadang > 0 OR penyokong > 0)"
        );
        $stmt->execute([$activityId]);
        $dirty += (int) $stmt->fetchColumn();
        if (activity_perwakilan_supported()) {
            $stmt = db()->prepare(
                'SELECT COUNT(*) FROM activity_perwakilan ap
                 JOIN activity_agenda aa ON aa.id = ap.activity_agenda
                 WHERE aa.activity = ?'
            );
            $stmt->execute([$activityId]);
            $dirty += (int) $stmt->fetchColumn();
        }
        if ($dirty > 0) {
            return;
        }
        db()->prepare('DELETE FROM activity_agenda WHERE activity = ?')->execute([$activityId]);
    }
    if ($typeId <= 0 || activity_type_group($typeId) !== 'MESYUARAT') {
        return;
    }
    $localityId = 0;
    $locStmt = db()->prepare('SELECT locality FROM activity WHERE id = ? LIMIT 1');
    $locStmt->execute([$activityId]);
    $localityId = (int) ($locStmt->fetchColumn() ?: 0);
    $templateIds = activity_agenda_template_ids($activityId, $typeId, $localityId);
    if (!$templateIds) {
        return;
    }
    $stmt = db()->prepare('SELECT agenda FROM activity_agenda WHERE activity = ?');
    $stmt->execute([$activityId]);
    $have = array_fill_keys(array_map('intval', $stmt->fetchAll(PDO::FETCH_COLUMN)), true);
    $insert = db()->prepare(
        "INSERT INTO activity_agenda (activity, agenda, result, pencadang, penyokong) VALUES (?, ?, '', 0, 0)"
    );
    foreach ($templateIds as $templateId) {
        if (!isset($have[$templateId])) {
            $insert->execute([$activityId, $templateId]);
        }
    }
}

function activity_agendas_payload(int $activityId, int $typeId): array
{
    if (!activity_agenda_supported()) {
        return [];
    }
    $qty = activity_type_qty_perwakilan($typeId);
    $perwakilanSupported = activity_perwakilan_supported();
    $agCols = activity_table_columns('agenda');
    $titleExpr = isset($agCols['title']) ? 'ag.title'
        : (isset($agCols['agenda']) ? 'ag.agenda' : "''");
    $sortExpr = isset($agCols['sort']) ? 'ag.sort' : '0';
    $wajibCsExpr = isset($agCols['wajib_cadang_sokong']) ? 'ag.wajib_cadang_sokong' : "'NO'";
    $wajibPwExpr = isset($agCols['wajib_perwakilan']) ? 'ag.wajib_perwakilan' : 'NULL';
    $stmt = db()->prepare(
        "SELECT aa.id, aa.agenda, aa.result, aa.pencadang, aa.penyokong,
                $titleExpr AS title, $sortExpr AS sort,
                $wajibCsExpr AS wajib_cadang_sokong, $wajibPwExpr AS wajib_perwakilan,
                pu.name AS pencadang_name, su.name AS penyokong_name
         FROM activity_agenda aa
         JOIN agenda ag ON ag.id = aa.agenda
         LEFT JOIN user pu ON pu.id = aa.pencadang
         LEFT JOIN user su ON su.id = aa.penyokong
         WHERE aa.activity = ?
         ORDER BY $sortExpr ASC, ag.id ASC, aa.id ASC"
    );
    $stmt->execute([$activityId]);
    $rows = $stmt->fetchAll();
    $repsByAgenda = [];
    if ($perwakilanSupported && $rows) {
        $peopleCol = activity_perwakilan_people_column();
        $repStmt = db()->prepare(
            "SELECT ap.id, ap.activity_agenda, ap.lokaliti, ap.`$peopleCol` AS people,
                    ap.reg_date, ap.reg_user,
                    u.name AS people_name, u.mykad, l.name AS lokaliti_name, "
            . lokaliti_name2_select('l', 'lokaliti_name2') . "
             FROM activity_perwakilan ap
             JOIN activity_agenda aa ON aa.id = ap.activity_agenda
             LEFT JOIN user u ON u.id = ap.`$peopleCol`
             LEFT JOIN lokaliti l ON l.id = ap.lokaliti
             WHERE aa.activity = ?
             ORDER BY ap.id ASC"
        );
        $repStmt->execute([$activityId]);
        foreach ($repStmt->fetchAll() as $rep) {
            $repsByAgenda[(int) $rep['activity_agenda']][] = [
                'id' => (int) $rep['id'],
                'lokaliti' => (int) $rep['lokaliti'],
                'lokaliti_name' => (string) (($rep['lokaliti_name2'] ?? '') ?: ($rep['lokaliti_name'] ?? '')),
                'people' => (int) $rep['people'],
                'name' => (string) ($rep['people_name'] ?? 'Ahli'),
                'mykad' => (string) ($rep['mykad'] ?? ''),
                'reg_date' => (string) $rep['reg_date'],
                'reg_user' => (int) $rep['reg_user'],
                'approve_date' => '',
                'approve_user' => 0,
            ];
        }
    }
    $result = [];
    foreach ($rows as $row) {
        $aaId = (int) $row['id'];
        $result[] = [
            'id' => $aaId,
            'agenda' => (int) $row['agenda'],
            'title' => (string) $row['title'],
            'sort' => (int) $row['sort'],
            'wajib_cadang_sokong' => strtoupper((string) $row['wajib_cadang_sokong']) === 'YES',
            'wajib_perwakilan' => activity_agenda_wajib_perwakilan($row['wajib_perwakilan'] ?? null),
            'result' => (string) ($row['result'] ?? ''),
            'pencadang' => (int) ($row['pencadang'] ?? 0),
            'pencadang_name' => (string) ($row['pencadang_name'] ?? ''),
            'penyokong' => (int) ($row['penyokong'] ?? 0),
            'penyokong_name' => (string) ($row['penyokong_name'] ?? ''),
            'qty_perwakilan' => $qty,
            'perwakilan' => $repsByAgenda[$aaId] ?? [],
        ];
    }
    return $result;
}

function activity_hadir_add_maybe(int $activityId, int $peopleId, int $actorId): void
{
    $exists = db()->prepare('SELECT id FROM activity_hadir WHERE activity = ? AND people = ? LIMIT 1');
    $exists->execute([$activityId, $peopleId]);
    if ($exists->fetch()) {
        return;
    }
    if (activity_hadir_status_supported()) {
        db()->prepare(
            "INSERT INTO activity_hadir (activity, people, status, fees_rm, pay_ref, pay_method, reg_user)
             VALUES (?, ?, 'MAYBE', 0.00, '', '', ?)"
        )->execute([$activityId, $peopleId, $actorId]);
    } else {
        db()->prepare(
            "INSERT INTO activity_hadir (activity, people, fees_rm, pay_ref, pay_method, reg_user)
             VALUES (?, ?, 0.00, '', '', ?)"
        )->execute([$activityId, $peopleId, $actorId]);
    }
    log_action('activity_hadir', (int) db()->lastInsertId(), 'ADD', $actorId);
}

function activity_meeting_reps_payload(int $activityId): array
{
    if ($activityId <= 0 || !activity_meeting_reps_supported()) {
        return [];
    }
    $peopleCol = activity_perwakilan_people_column();
    $face = face_supported() ? 'u.face_registered_at' : 'NULL';
    $stmt = db()->prepare(
        "SELECT rep.id, rep.people,
                DATE_FORMAT(rep.reg_date_raw, '%Y-%m-%d %H:%i') AS reg_date,
                a.id AS activity, a.locality AS lokaliti,
                u.name, u.mykad, u.tel, u.email, u.avatar, $face AS face_registered_at,
                l.name AS lokaliti_name, " . lokaliti_name2_select('l', 'lokaliti_name2') . ",
                (SELECT CONCAT(r.name, '|', COALESCE(r.iso, ''))
                 FROM lokaliti_people lp
                 JOIN role r ON r.id = lp.role
                 WHERE lp.user = rep.people AND lp.lokaliti = a.locality
                   AND " . membership_current_sql('lp') . "
                 LIMIT 1) AS role_info
         FROM (
             SELECT ap.`$peopleCol` AS people, MIN(ap.id) AS id,
                    MIN(ap.reg_date) AS reg_date_raw
             FROM activity_perwakilan ap
             JOIN activity_agenda aa ON aa.id = ap.activity_agenda
             WHERE aa.activity = ?
             GROUP BY ap.`$peopleCol`
         ) rep
         JOIN activity a ON a.id = ?
         LEFT JOIN user u ON u.id = rep.people
         LEFT JOIN lokaliti l ON l.id = a.locality
         WHERE a.status <> 'DELETED'
         ORDER BY rep.id ASC"
    );
    $stmt->execute([$activityId, $activityId]);
    $rows = [];
    foreach ($stmt->fetchAll() as $r) {
        $roleParts = explode('|', (string) ($r['role_info'] ?? ''), 2);
        $roleName = trim((string) ($roleParts[0] ?? ''));
        $roleIso = strtoupper(trim((string) ($roleParts[1] ?? '')));
        $isPimpinan = $roleName !== ''
            && strpos(strtolower($roleName), 'ahli') !== 0
            && $roleIso !== 'AHLI';
        $rows[] = [
            'id' => (int) $r['id'],
            'activity' => (int) $r['activity'],
            'lokaliti' => (int) $r['lokaliti'],
            'people' => (int) $r['people'],
            'name' => (string) ($r['name'] ?? 'Ahli'),
            'mykad' => (string) ($r['mykad'] ?? ''),
            'tel' => (string) ($r['tel'] ?? ''),
            'email' => (string) ($r['email'] ?? ''),
            'avatar' => (string) ($r['avatar'] ?? ''),
            'face_registered_at' => (string) ($r['face_registered_at'] ?? ''),
            'lokaliti_name' => (string) (($r['lokaliti_name2'] ?? '') ?: ($r['lokaliti_name'] ?? '')),
            'lokaliti_name_full' => (string) ($r['lokaliti_name'] ?? ''),
            'role_name' => $roleName,
            'source' => $isPimpinan ? 'PIMPINAN' : 'AHLI',
            'reg_date' => (string) ($r['reg_date'] ?? ''),
        ];
    }
    usort($rows, static function (array $a, array $b): int {
        $pa = $a['source'] === 'PIMPINAN' ? 0 : 1;
        $pb = $b['source'] === 'PIMPINAN' ? 0 : 1;
        return $pa === $pb ? $a['id'] <=> $b['id'] : $pa <=> $pb;
    });
    return $rows;
}

function activity_meeting_candidates_payload(int $activityId, int $localityId, string $query = '', bool $excludeMeeting = true): array
{
    if ($localityId <= 0) {
        return [];
    }
    $face = face_supported() ? 'u.face_registered_at' : 'NULL';
    $sql = "SELECT u.id, u.name, u.mykad, u.tel, u.email, u.avatar,
                   $face AS face_registered_at, r.name AS role_name
            FROM lokaliti_people lp
            JOIN user u ON u.id = lp.user
            LEFT JOIN role r ON r.id = lp.role
            WHERE lp.lokaliti = ? AND " . membership_current_sql('lp') . "
              AND u.status = 'ACTIVE'";
    $params = [$localityId];
    $query = trim($query);
    if ($query !== '') {
        $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $query) . '%';
        $sql .= " AND (u.name LIKE ? OR u.mykad LIKE ? OR u.email LIKE ? OR u.tel LIKE ?)";
        array_push($params, $like, $like, $like, $like);
    }
    if ($excludeMeeting && $activityId > 0 && activity_meeting_reps_supported()) {
        $peopleCol = activity_perwakilan_people_column();
        $sql .= " AND NOT EXISTS (
            SELECT 1 FROM activity_perwakilan ap
            JOIN activity_agenda aa ON aa.id = ap.activity_agenda
            WHERE aa.activity = ? AND ap.`$peopleCol` = u.id
        )";
        $params[] = $activityId;
    }
    $sql .= ' ORDER BY u.name ASC LIMIT 60';
    $stmt = db()->prepare($sql);
    $stmt->execute($params);
    return array_map(static fn(array $r): array => [
        'id' => (int) $r['id'],
        'name' => (string) ($r['name'] ?? 'Ahli'),
        'mykad' => (string) ($r['mykad'] ?? ''),
        'tel' => (string) ($r['tel'] ?? ''),
        'email' => (string) ($r['email'] ?? ''),
        'avatar' => (string) ($r['avatar'] ?? ''),
        'face_registered_at' => (string) ($r['face_registered_at'] ?? ''),
        'role_name' => (string) ($r['role_name'] ?? ''),
    ], $stmt->fetchAll());
}

function activity_document_mimes(): array
{
    return [
        'pdf' => 'application/pdf',
        'jpg' => 'image/jpeg',
        'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'doc' => 'application/msword',
        'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls' => 'application/vnd.ms-excel',
        'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'ppt' => 'application/vnd.ms-powerpoint',
        'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'csv' => 'text/csv',
        'txt' => 'text/plain',
    ];
}

function activity_actor_can_manage(array $actor, int $regUserId): bool
{
    if (in_array((string) ($actor['type'] ?? ''), ACTIVITY_MANAGEMENT_TYPES, true)) {
        return true;
    }
    return $regUserId > 0 && (int) ($actor['id'] ?? 0) === $regUserId;
}

function activity_documents_payload(int $activityId): array
{
    if ($activityId <= 0 || !attachment_supported()) {
        return [];
    }
    $stmt = db()->prepare(
        "SELECT id, table_id AS activity, user, file, mime, size,
                DATE_FORMAT(date, '%Y-%m-%d %H:%i') AS date
         FROM attachment
         WHERE table_name = 'activity' AND table_id = ?
         ORDER BY id DESC"
    );
    $stmt->execute([$activityId]);
    return array_map(static fn(array $r): array => [
        'id' => (int) $r['id'],
        'activity' => (int) $r['activity'],
        'user' => (int) $r['user'],
        'name' => basename((string) $r['file']),
        'file' => (string) $r['file'],
        'mime' => (string) $r['mime'],
        'size' => (int) $r['size'],
        'date' => (string) $r['date'],
    ], $stmt->fetchAll());
}

function activity_ref(): string
{
    return 'BBMHQ/' . strtoupper(bin2hex(random_bytes(6)));
}

function activity_scope_ids(?array $user): ?array
{
    $override = request_scope_id();
    if ($override > 0) {
        return lokaliti_descendant_ids($override);
    }
    if ($user === null) {
        return null;
    }
    if (in_array((string) $user['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
        return null; // management sees every lokaliti
    }
    $lokaliti = current_lokaliti_id((int) $user['id']);
    if ($lokaliti <= 0) {
        return [];
    }
    [$parents, $children] = lokaliti_maps();
    $ids = [$lokaliti => true];
    $current = $lokaliti;
    while (($parent = $parents[$current] ?? 0) > 0 && !isset($ids[$parent])) {
        $ids[$parent] = true;
        $current = $parent;
    }
    $queue = [$lokaliti];
    while ($queue) {
        $node = array_shift($queue);
        foreach ($children[$node] ?? [] as $id) {
            if (!isset($ids[$id])) {
                $ids[$id] = true;
                $queue[] = $id;
            }
        }
    }
    return array_keys($ids);
}

function activity_attended(int $activityId, int $userId): bool
{
    $statusWhere = activity_hadir_status_supported() ? " AND status = 'HADIR'" : '';
    $stmt = db()->prepare("SELECT 1 FROM activity_hadir WHERE activity = ? AND people = ?$statusWhere LIMIT 1");
    $stmt->execute([$activityId, $userId]);
    return (bool) $stmt->fetchColumn();
}

function activity_payload(array $row, ?int $userId, ?array $attendedIds = null): array
{
    $attended = false;
    if ($userId !== null) {
        $attended = $attendedIds !== null
            ? isset($attendedIds[(int) $row['id']])
            : activity_attended((int) $row['id'], $userId);
    }
    return [
        'id' => (int) $row['id'],
        'ref_no' => (string) $row['ref_no'],
        'name' => (string) $row['name'],
        'type' => (string) ($row['type'] ?? ''),
        'type_iso' => (string) ($row['type_iso'] ?? ''),
        'type_name' => (string) ($row['type_name'] ?? ''),
        'type_group' => (string) ($row['type_group'] ?? ''),
        'agenda_enabled' => activity_agenda_supported(),
        'status' => (string) $row['status'],
        'locality' => (int) $row['locality'],
        'lokaliti_name' => (string) ($row['lokaliti_name'] ?? ''),
        'lokaliti_name2' => (string) ($row['lokaliti_name2'] ?? ''),
        'lokaliti_type' => (string) ($row['lokaliti_type'] ?? ''),
        'date_start' => (string) $row['date_start'],
        'date_end' => (string) $row['date_end'],
        'venue' => (string) $row['venue'],
        'gmap' => (string) ($row['gmap'] ?? ''),
        'fees' => (float) $row['fees'],
        'photo' => (string) ($row['photo'] ?? ''),
        'hadir' => (int) $row['hadir'],
        'attended' => $attended,
    ];
}

function activity_normalize_dt(string $value): ?string
{
    $value = trim(str_replace('T', ' ', $value));
    if (preg_match('/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$/', $value)) {
        $value .= ':00';
    }
    if (!preg_match('/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/', $value)) {
        return null;
    }
    $parsed = DateTime::createFromFormat('Y-m-d H:i:s', $value);
    return $parsed ? $parsed->format('Y-m-d H:i:s') : null;
}

function activity_management_user(int $userId): array
{
    $user = user_by_id($userId);
    if ($user === null) {
        fail('Akaun tidak ditemui.', 404);
    }
    if (!in_array((string) $user['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
        fail('Hanya pengurusan boleh mengurus aktiviti.', 403);
    }
    return $user;
}

function myid_config(): array
{
    static $config = null;
    if ($config === null) {
        $file = __DIR__ . '/mydigitalid_config.php';
        $stored = is_file($file) ? (require $file) : [];
        $config = array_merge([
            'base_url' => 'https://sso.digital-id.my',
            'realm' => '',
            'client_id' => '',
            'client_secret' => '',
            'redirect_uri' => '',
            'app_url' => '',
            'scopes' => 'openid profile email',
        ], is_array($stored) ? $stored : []);
    }
    return $config;
}

function google_config(): array
{
    static $config = null;
    if ($config === null) {
        $file = __DIR__ . '/google_config.php';
        $stored = is_file($file) ? (require $file) : [];
        $config = array_merge(['client_id' => ''], is_array($stored) ? $stored : []);
    }
    return $config;
}

function firebase_project_columns_ready(): bool
{
    static $ready = null;
    if ($ready === null) {
        $ready = (bool) db()->query("SHOW COLUMNS FROM project LIKE 'firebase_project_id'")->fetch();
    }
    return $ready;
}

function firebase_user_columns_ready(): bool
{
    static $ready = null;
    if ($ready === null) {
        $ready = (bool) db()->query("SHOW COLUMNS FROM user LIKE 'firebase_uid'")->fetch();
    }
    return $ready;
}

function firebase_config_row(): array
{
    static $row = null;
    if ($row === null) {
        $row = [];
        if (firebase_project_columns_ready()) {
            $row = db()->query('SELECT * FROM project ORDER BY id LIMIT 1')->fetch() ?: [];
        }
    }
    return $row;
}

function firebase_enabled(): bool
{
    $row = firebase_config_row();
    return trim((string) ($row['firebase_project_id'] ?? '')) !== ''
        && trim((string) ($row['firebase_api_key'] ?? '')) !== '';
}

function firebase_public_config(): array
{
    $row = firebase_config_row();
    $str = static fn(string $key): string => trim((string) ($row[$key] ?? ''));
    return [
        'enabled' => firebase_enabled(),
        'projectId' => $str('firebase_project_id'),
        'apiKey' => $str('firebase_api_key'),
        'authDomain' => $str('firebase_auth_domain') !== ''
            ? $str('firebase_auth_domain')
            : ($str('firebase_project_id') !== '' ? $str('firebase_project_id') . '.firebaseapp.com' : ''),
        'appId' => $str('firebase_app_id'),
        'messagingSenderId' => $str('firebase_sender_id'),
        'measurementId' => $str('firebase_measurement_id'),
        'vapidKey' => firebase_vapid_key(),
        'sqlConnect' => [
            'serviceId' => $str('sqlconnect_service_id'),
            'location' => $str('sqlconnect_location'),
            'instanceId' => $str('sqlconnect_instance_id'),
            'database' => $str('sqlconnect_database'),
        ],
    ];
}

function phone_digits_my(string $value): string
{
    $digits = preg_replace('/\D/', '', $value);
    if (str_starts_with($digits, '60')) {
        $digits = substr($digits, 2);
    }
    if (str_starts_with($digits, '0')) {
        $digits = substr($digits, 1);
    }
    return (string) $digits;
}

function phone_e164_my(string $value): string
{
    $digits = phone_digits_my($value);
    return $digits === '' ? '' : '+60' . $digits;
}

function firebase_http_post(string $endpoint, array $payload): array
{
    $key = trim((string) (firebase_config_row()['firebase_api_key'] ?? ''));
    if ($key === '') {
        return ['status' => 0, 'json' => ['error' => ['message' => 'FIREBASE_NOT_CONFIGURED']]];
    }
    $url = 'https://identitytoolkit.googleapis.com/v1/' . $endpoint . '?key=' . rawurlencode($key);
    $body = json_encode($payload);
    $headers = ['Content-Type: application/json', 'Accept: application/json'];
    try {
        if (function_exists('curl_init')) {
            $ch = curl_init($url);
            curl_setopt_array($ch, [
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_POST => true,
                CURLOPT_HTTPHEADER => $headers,
                CURLOPT_POSTFIELDS => $body,
                CURLOPT_TIMEOUT => 20,
            ]);
            $raw = curl_exec($ch);
            $status = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
            $error = curl_error($ch);
            curl_close($ch);
            if ($raw === false) {
                throw new RuntimeException($error !== '' ? $error : 'sambungan gagal');
            }
        } else {
            $context = stream_context_create(['http' => [
                'method' => 'POST',
                'header' => implode("\r\n", $headers),
                'content' => $body,
                'timeout' => 20,
                'ignore_errors' => true,
            ]]);
            $raw = @file_get_contents($url, false, $context);
            $status = 0;
            foreach ($http_response_header ?? [] as $line) {
                if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $m)) {
                    $status = (int) $m[1];
                }
            }
            if ($raw === false) {
                throw new RuntimeException('tidak dapat menghubungi pelayan identiti');
            }
        }
    } catch (Throwable $e) {
        error_log('[myamanah-firebase-http] ' . $e->getMessage());
        return ['status' => 0, 'json' => ['error' => ['message' => 'FIREBASE_UNAVAILABLE']]];
    }
    $decoded = json_decode((string) $raw, true);
    return ['status' => $status, 'json' => is_array($decoded) ? $decoded : []];
}

function firebase_vapid_key_from_raw(string $raw): string
{
    $json = json_decode(trim($raw), true);
    if (!is_array($json)) {
        return '';
    }
    return trim((string) ($json['vapid_key'] ?? ($json['vapidKey'] ?? '')));
}

function firebase_service_account(): array
{
    $raw = trim((string) (firebase_config_row()['firebase_service_account'] ?? ''));
    if ($raw === '') {
        return [];
    }
    $json = json_decode($raw, true);
    return is_array($json) ? $json : [];
}

function firebase_vapid_key(): string
{
    return firebase_vapid_key_from_raw(
        (string) (firebase_config_row()['firebase_service_account'] ?? '')
    );
}

function firebase_b64url(string $value): string
{
    return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
}

function firebase_http_request(
    string $method,
    string $url,
    array $headers,
    ?string $body = null,
    int $timeout = 20
): array {
    $raw = false;
    $status = 0;
    try {
        if (function_exists('curl_init')) {
            $ch = curl_init($url);
            $opts = [
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_CUSTOMREQUEST => $method,
                CURLOPT_HTTPHEADER => $headers,
                CURLOPT_TIMEOUT => $timeout,
            ];
            if ($body !== null) {
                $opts[CURLOPT_POSTFIELDS] = $body;
            }
            curl_setopt_array($ch, $opts);
            $raw = curl_exec($ch);
            $status = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
            $error = curl_error($ch);
            curl_close($ch);
            if ($raw === false) {
                throw new RuntimeException($error !== '' ? $error : 'sambungan gagal');
            }
        } else {
            $context = stream_context_create(['http' => [
                'method' => $method,
                'header' => implode("\r\n", $headers),
                'content' => $body ?? '',
                'timeout' => $timeout,
                'ignore_errors' => true,
            ]]);
            $raw = @file_get_contents($url, false, $context);
            $status = 0;
            foreach ($http_response_header ?? [] as $line) {
                if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $m)) {
                    $status = (int) $m[1];
                }
            }
            if ($raw === false) {
                throw new RuntimeException('tidak dapat menghubungi pelayan');
            }
        }
    } catch (Throwable $e) {
        error_log('[myamanah-firebase-http] ' . $e->getMessage());
        return ['status' => 0, 'json' => []];
    }
    $decoded = json_decode((string) $raw, true);
    return ['status' => $status, 'json' => is_array($decoded) ? $decoded : []];
}

function firebase_fcm_access_token(): ?string
{
    $sa = firebase_service_account();
    $email = trim((string) ($sa['client_email'] ?? ''));
    $privateKey = (string) ($sa['private_key'] ?? '');
    $projectId = trim((string) (firebase_config_row()['firebase_project_id'] ?? ''));
    if ($projectId === '') {
        $projectId = trim((string) ($sa['project_id'] ?? ''));
    }
    if ($email === '' || $privateKey === '' || $projectId === '' || !function_exists('openssl_sign')) {
        return null;
    }
    $cacheFile = myid_store_dir() . DIRECTORY_SEPARATOR
        . 'fcm-token-' . hash('sha256', $projectId . '|' . $email) . '.json';
    if (is_file($cacheFile)) {
        $cached = json_decode((string) @file_get_contents($cacheFile), true);
        if (is_array($cached)
            && trim((string) ($cached['access_token'] ?? '')) !== ''
            && (int) ($cached['exp'] ?? 0) > time() + 60) {
            return (string) $cached['access_token'];
        }
    }
    $now = time();
    $header = firebase_b64url((string) json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
    $claims = firebase_b64url((string) json_encode([
        'iss' => $email,
        'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
        'aud' => 'https://oauth2.googleapis.com/token',
        'iat' => $now,
        'exp' => $now + 3600,
    ]));
    $signing = $header . '.' . $claims;
    $signature = '';
    if (!@openssl_sign($signing, $signature, $privateKey, OPENSSL_ALGO_SHA256)) {
        error_log('[myamanah-fcm-oauth] openssl_sign failed');
        return null;
    }
    $assertion = $signing . '.' . firebase_b64url($signature);
    $res = firebase_http_request(
        'POST',
        'https://oauth2.googleapis.com/token',
        ['Content-Type: application/x-www-form-urlencoded', 'Accept: application/json'],
        http_build_query([
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $assertion,
        ])
    );
    if ($res['status'] !== 200) {
        error_log('[myamanah-fcm-oauth] status=' . $res['status']);
        return null;
    }
    $token = trim((string) ($res['json']['access_token'] ?? ''));
    if ($token === '') {
        return null;
    }
    @file_put_contents($cacheFile, json_encode([
        'access_token' => $token,
        'exp' => $now + max(60, (int) ($res['json']['expires_in'] ?? 3600)),
    ]), LOCK_EX);
    return $token;
}

function firebase_fcm_send(string $token, string $title, string $body, array $data = []): array
{
    $sa = firebase_service_account();
    $projectId = trim((string) (firebase_config_row()['firebase_project_id'] ?? ''));
    if ($projectId === '') {
        $projectId = trim((string) ($sa['project_id'] ?? ''));
    }
    $email = trim((string) ($sa['client_email'] ?? ''));
    $privateKey = (string) ($sa['private_key'] ?? '');
    if ($projectId === '' || $email === '' || $privateKey === '') {
        return ['ok' => false, 'error' => 'unconfigured'];
    }
    $accessToken = firebase_fcm_access_token();
    if ($accessToken === null) {
        return ['ok' => false, 'error' => 'oauth_failed'];
    }
    $payloadData = ['type' => 'phone_otp', 'title' => $title, 'body' => $body];
    foreach ($data as $key => $value) {
        $payloadData[(string) $key] = (string) $value;
    }
    $payload = [
        'message' => [
            'token' => $token,
            'data' => $payloadData,
            'webpush' => [
                'headers' => ['Urgency' => 'high', 'TTL' => '300'],
                'fcm_options' => ['link' => '/'],
            ],
        ],
    ];
    $res = firebase_http_request(
        'POST',
        'https://fcm.googleapis.com/v1/projects/' . rawurlencode($projectId) . '/messages:send',
        [
            'Authorization: Bearer ' . $accessToken,
            'Content-Type: application/json',
            'Accept: application/json',
        ],
        (string) json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES)
    );
    if ($res['status'] >= 200 && $res['status'] < 300) {
        return ['ok' => true];
    }
    $errorMessage = (string) ($res['json']['error']['message'] ?? '');
    $details = (string) json_encode($res['json']['error']['details'] ?? []);
    error_log('[myamanah-fcm] status=' . $res['status'] . ' ' . substr($errorMessage, 0, 300));
    if ($res['status'] === 404 || str_contains($details, 'UNREGISTERED')) {
        return ['ok' => false, 'error' => 'invalid_token', 'status' => $res['status']];
    }
    return ['ok' => false, 'error' => 'send_failed', 'status' => $res['status']];
}

function phone_otp_file(int $userId, string $phone): string
{
    return myid_store_dir() . DIRECTORY_SEPARATOR
        . 'otp-' . hash('sha256', $userId . ':' . $phone) . '.json';
}

function phone_otp_write(int $userId, string $phone, array $state): void
{
    @file_put_contents(
        phone_otp_file($userId, $phone),
        json_encode($state, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES),
        LOCK_EX
    );
    foreach (glob(myid_store_dir() . DIRECTORY_SEPARATOR . 'otp-*.json') ?: [] as $old) {
        if (@filemtime($old) < time() - 3600) {
            @unlink($old);
        }
    }
}

function phone_otp_read(int $userId, string $phone): ?array
{
    $file = phone_otp_file($userId, $phone);
    if (!is_file($file)) {
        return null;
    }
    $state = json_decode((string) @file_get_contents($file), true);
    if (!is_array($state)
        || (int) ($state['uid'] ?? 0) !== $userId
        || (string) ($state['phone'] ?? '') !== $phone
        || (int) ($state['exp'] ?? 0) < time()) {
        @unlink($file);
        return null;
    }
    return $state;
}

function phone_otp_device_file(int $userId, string $phone): string
{
    return myid_store_dir() . DIRECTORY_SEPARATOR
        . 'otp-device-' . hash('sha256', $userId . ':' . $phone) . '.json';
}

function phone_otp_device_bind(int $userId, string $phone, string $fcmToken): void
{
    $token = trim($fcmToken);
    if ($token === '') {
        return;
    }
    @file_put_contents(
        phone_otp_device_file($userId, $phone),
        json_encode([
            'uid' => $userId,
            'phone' => $phone,
            'fcm_token' => $token,
            'bound_at' => time(),
        ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES),
        LOCK_EX
    );
}

function phone_otp_device_read(int $userId, string $phone): ?array
{
    $file = phone_otp_device_file($userId, $phone);
    if (!is_file($file)) {
        return null;
    }
    $state = json_decode((string) @file_get_contents($file), true);
    if (!is_array($state)
        || (int) ($state['uid'] ?? 0) !== $userId
        || (string) ($state['phone'] ?? '') !== $phone
        || trim((string) ($state['fcm_token'] ?? '')) === '') {
        return null;
    }
    return $state;
}

function phone_otp_device_clear(int $userId, string $phone): void
{
    @unlink(phone_otp_device_file($userId, $phone));
}

function firebase_phone_otp_context(array $data): array
{
    $idToken = trim((string) ($data['id_token'] ?? ''));
    if ($idToken === '') {
        fail('Token Firebase diperlukan.', 422);
    }
    $phone = phone_digits_my((string) ($data['phone'] ?? ''));
    if ($phone === '') {
        fail('Nombor telefon diperlukan.', 422);
    }
    $fbUser = firebase_lookup_id_token($idToken);
    if ($fbUser === null) {
        fail('Pengesahan Firebase tidak sah atau telah tamat tempoh.', 401);
    }
    $localUser = firebase_find_local_user($fbUser);
    if ($localUser === null) {
        fail('Tiada akaun MYAMANAH didaftarkan untuk akaun Firebase ini.', 404);
    }
    if ($localUser['status'] !== 'ACTIVE') {
        fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
    }
    $localPhone = phone_digits_my((string) ($localUser['tel'] ?? ''));
    if ($localPhone === '') {
        fail('Tiada nombor telefon berdaftar pada akaun anda.', 422);
    }
    if ($phone !== $localPhone) {
        fail('Nombor telefon mesti sama dengan nombor berdaftar (+60 ' . $localPhone . ').', 422);
    }
    return [$fbUser, $localUser, $phone];
}

function firebase_phone_otp_send(array $data): void
{
    [$fbUser, $localUser, $phone] = firebase_phone_otp_context($data);
    $fcmToken = trim((string) ($data['fcm_token'] ?? ''));
    if ($fcmToken === '' || strlen($fcmToken) > 4096) {
        fail('Token notifikasi FCM diperlukan. Benarkan notifikasi push pada peranti ini.', 422);
    }
    $userId = (int) $localUser['id'];
    throttle_check('potp-send:' . $userId, 6, 600);
    $existing = phone_otp_read($userId, $phone);
    if ($existing !== null && time() - (int) ($existing['sent_at'] ?? 0) < 30) {
        $wait = 30 - (time() - (int) ($existing['sent_at'] ?? 0));
        header('Retry-After: ' . max(1, $wait));
        fail('Sila tunggu ' . max(1, $wait) . ' saat sebelum menghantar semula kod OTP.', 429);
    }
    if (firebase_service_account() === []) {
        fail('FCM belum dikonfigurasi. Sila tetapkan service account Firebase di Tetapan Sistem.', 503);
    }
    $code = (string) random_int(100000, 999999);
    $title = 'Kod Pengesahan MYAMANAH';
    $body = 'Kod OTP anda ialah ' . $code . '. Sah selama 5 minit. Jangan kongsikan kod ini.';
    $push = firebase_fcm_send($fcmToken, $title, $body, [
        'code' => $code,
        'phone' => '+60' . $phone,
    ]);
    if (!$push['ok']) {
        if (($push['error'] ?? '') === 'unconfigured') {
            fail('FCM belum dikonfigurasi. Sila tetapkan service account Firebase di Tetapan Sistem.', 503);
        }
        if (($push['error'] ?? '') === 'invalid_token') {
            fail('Token notifikasi peranti tidak sah. Sila cuba lagi.', 422);
        }
        fail('Notifikasi push gagal dihantar. Sila cuba lagi.', 502);
    }
    phone_otp_write($userId, $phone, [
        'uid' => $userId,
        'phone' => $phone,
        'purpose' => 'verify',
        'code_hash' => password_hash($code, PASSWORD_DEFAULT),
        'exp' => time() + 300,
        'sent_at' => time(),
        'attempts' => 0,
    ]);
    phone_otp_device_bind($userId, $phone, $fcmToken);
    throttle_hit('potp-send:' . $userId, 600);
    respond([
        'ok' => true,
        'sent' => true,
        'expires_in' => 300,
        'message' => 'Kod OTP 6 digit telah dihantar melalui notifikasi push.',
    ]);
}

function firebase_phone_otp_verify(array $data): void
{
    [, $localUser, $phone] = firebase_phone_otp_context($data);
    $code = preg_replace('/\D/', '', (string) ($data['code'] ?? ''));
    if (strlen((string) $code) !== 6) {
        fail('Masukkan 6 digit kod OTP.', 422);
    }
    $userId = (int) $localUser['id'];
    throttle_check('potp-verify:' . $userId, 10, 600);
    $state = phone_otp_read($userId, $phone);
    if ($state === null) {
        fail('Kod OTP telah tamat tempoh. Sila hantar semula kod.', 422);
    }
    if ((int) ($state['attempts'] ?? 0) >= 5) {
        @unlink(phone_otp_file($userId, $phone));
        fail('Terlalu banyak cubaan kod OTP. Sila hantar semula kod baharu.', 429);
    }
    $codeHash = (string) ($state['code_hash'] ?? '');
    if ($codeHash === '' || !password_verify((string) $code, $codeHash)) {
        $state['attempts'] = (int) ($state['attempts'] ?? 0) + 1;
        phone_otp_write($userId, $phone, $state);
        throttle_hit('potp-verify:' . $userId, 600);
        fail('Kod OTP tidak sah. Sila semak notifikasi push anda.', 422);
    }
    @unlink(phone_otp_file($userId, $phone));
    if (firebase_user_columns_ready()) {
        db()->prepare(
            'UPDATE user SET phone_verified_at = COALESCE(phone_verified_at, NOW()) WHERE id = ?'
        )->execute([$userId]);
    }
    throttle_clear('potp-verify:' . $userId);
    log_action('user', $userId, 'EDIT', $userId);
    respond(['ok' => true, 'phone_verified' => true]);
}

function firebase_phone_otp_login_users(string $phone): array
{
    $stmt = db()->prepare('SELECT id FROM user WHERE tel IN (?, ?, ?) LIMIT 20');
    $stmt->execute(['+60' . $phone, '0' . $phone, $phone]);
    $users = [];
    foreach ($stmt->fetchAll(PDO::FETCH_COLUMN) as $id) {
        $user = user_by_id((int) $id);
        if ($user !== null) {
            $users[] = $user;
        }
    }
    return $users;
}

function firebase_phone_otp_login_send(array $data): void
{
    $phone = phone_digits_my((string) ($data['phone'] ?? ''));
    if ($phone === '') {
        fail('Nombor telefon diperlukan.', 422);
    }
    throttle_check('lotp-send-ip:' . client_ip(), 30, 600);
    throttle_check('lotp-send:' . $phone, 6, 600);
    $users = firebase_phone_otp_login_users($phone);
    if (!$users) {
        throttle_hit('lotp-send-ip:' . client_ip(), 600);
        fail('Tiada akaun MYAMANAH didaftarkan dengan nombor telefon ini.', 404);
    }
    $bound = [];
    foreach ($users as $user) {
        if ((string) ($user['status'] ?? '') !== 'ACTIVE') {
            continue;
        }
        $device = phone_otp_device_read((int) $user['id'], $phone);
        if ($device !== null) {
            $bound[] = [$user, $device];
        }
    }
    if (!$bound) {
        throttle_hit('lotp-send:' . $phone, 600);
        fail('Peranti berdaftar untuk OTP notifikasi belum wujud. Sila log masuk dengan kata laluan sekali dahulu.', 403);
    }
    if (count($bound) > 1) {
        fail('Nombor telefon ini dikaitkan dengan lebih daripada satu akaun. Sila log masuk dengan kata laluan.', 422);
    }
    [$user, $device] = $bound[0];
    if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
        fail(project_maintenance_error(), 403);
    }
    $userId = (int) $user['id'];
    $existing = phone_otp_read($userId, $phone);
    if ($existing !== null && time() - (int) ($existing['sent_at'] ?? 0) < 30) {
        $wait = 30 - (time() - (int) ($existing['sent_at'] ?? 0));
        header('Retry-After: ' . max(1, $wait));
        fail('Sila tunggu ' . max(1, $wait) . ' saat sebelum menghantar semula kod OTP.', 429);
    }
    if (firebase_service_account() === []) {
        fail('FCM belum dikonfigurasi. Sila tetapkan service account Firebase di Tetapan Sistem.', 503);
    }
    $code = (string) random_int(100000, 999999);
    $title = 'Kod Log Masuk MYAMANAH';
    $body = 'Kod OTP log masuk anda ialah ' . $code . '. Sah selama 5 minit. Jangan kongsikan kod ini.';
    $push = firebase_fcm_send((string) $device['fcm_token'], $title, $body, [
        'code' => $code,
        'phone' => '+60' . $phone,
    ]);
    if (!$push['ok']) {
        if (($push['error'] ?? '') === 'unconfigured') {
            fail('FCM belum dikonfigurasi. Sila tetapkan service account Firebase di Tetapan Sistem.', 503);
        }
        if (($push['error'] ?? '') === 'invalid_token') {
            phone_otp_device_clear($userId, $phone);
            fail('Peranti berdaftar tidak lagi menerima notifikasi. Sila log masuk dengan kata laluan sekali dahulu.', 422);
        }
        fail('Notifikasi push gagal dihantar. Sila cuba lagi.', 502);
    }
    phone_otp_write($userId, $phone, [
        'uid' => $userId,
        'phone' => $phone,
        'purpose' => 'login',
        'code_hash' => password_hash($code, PASSWORD_DEFAULT),
        'exp' => time() + 300,
        'sent_at' => time(),
        'attempts' => 0,
    ]);
    throttle_hit('lotp-send-ip:' . client_ip(), 600);
    throttle_hit('lotp-send:' . $phone, 600);
    respond([
        'ok' => true,
        'sent' => true,
        'expires_in' => 300,
        'message' => 'Kod OTP 6 digit telah dihantar melalui notifikasi push ke peranti berdaftar.',
    ]);
}

function firebase_phone_otp_login_verify(array $data): void
{
    $phone = phone_digits_my((string) ($data['phone'] ?? ''));
    if ($phone === '') {
        fail('Nombor telefon diperlukan.', 422);
    }
    $code = preg_replace('/\D/', '', (string) ($data['code'] ?? ''));
    if (strlen((string) $code) !== 6) {
        fail('Masukkan 6 digit kod OTP.', 422);
    }
    throttle_check('lotp-verify-ip:' . client_ip(), 40, 600);
    throttle_check('lotp-verify:' . $phone, 10, 600);
    $users = firebase_phone_otp_login_users($phone);
    $matchedUser = null;
    $matchedState = null;
    foreach ($users as $user) {
        $state = phone_otp_read((int) $user['id'], $phone);
        if ($state !== null && (string) ($state['purpose'] ?? 'login') === 'login') {
            $matchedUser = $user;
            $matchedState = $state;
            break;
        }
    }
    if ($matchedUser === null || $matchedState === null) {
        throttle_hit('lotp-verify-ip:' . client_ip(), 600);
        fail('Kod OTP telah tamat tempoh. Sila hantar semula kod.', 422);
    }
    $userId = (int) $matchedUser['id'];
    if ((string) $matchedUser['status'] !== 'ACTIVE') {
        fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
    }
    if ((string) $matchedUser['type'] !== 'ADMIN' && !project_live()) {
        fail(project_maintenance_error(), 403);
    }
    if ((int) ($matchedState['attempts'] ?? 0) >= 5) {
        @unlink(phone_otp_file($userId, $phone));
        throttle_hit('lotp-verify-ip:' . client_ip(), 600);
        fail('Terlalu banyak cubaan kod OTP. Sila hantar semula kod baharu.', 429);
    }
    $codeHash = (string) ($matchedState['code_hash'] ?? '');
    if ($codeHash === '' || !password_verify((string) $code, $codeHash)) {
        $matchedState['attempts'] = (int) ($matchedState['attempts'] ?? 0) + 1;
        phone_otp_write($userId, $phone, $matchedState);
        throttle_hit('lotp-verify:' . $phone, 600);
        throttle_hit('lotp-verify-ip:' . client_ip(), 600);
        fail('Kod OTP tidak sah. Sila semak notifikasi push pada peranti berdaftar.', 422);
    }
    @unlink(phone_otp_file($userId, $phone));
    if (firebase_user_columns_ready()) {
        db()->prepare(
            'UPDATE user SET phone_verified_at = COALESCE(phone_verified_at, NOW()) WHERE id = ?'
        )->execute([$userId]);
    }
    throttle_clear('lotp-verify:' . $phone);
    $fresh = user_by_id($userId);
    if ($fresh === null) {
        fail('Akaun tidak ditemui.', 404);
    }
    log_action('user', $userId, 'LOGIN', $userId);
    respond(login_payload($fresh));
}

function firebase_error_code(array $response): string
{
    $raw = (string) ($response['json']['error']['message'] ?? '');
    if ($raw === '') {
        return '';
    }
    return trim(explode(':', $raw)[0]);
}

function firebase_lookup_id_token(string $idToken): ?array
{
    if ($idToken === '' || strlen($idToken) > 8192) {
        return null;
    }
    $res = firebase_http_post('accounts:lookup', ['idToken' => $idToken]);
    if ($res['status'] !== 200) {
        return null;
    }
    $user = $res['json']['users'][0] ?? null;
    if (!is_array($user) || trim((string) ($user['localId'] ?? '')) === '') {
        return null;
    }
    return $user;
}

function firebase_find_local_user(array $fbUser): ?array
{
    $uid = trim((string) ($fbUser['localId'] ?? ''));
    if (firebase_user_columns_ready() && $uid !== '') {
        $stmt = db()->prepare('SELECT id FROM user WHERE firebase_uid = ? LIMIT 1');
        $stmt->execute([$uid]);
        $id = (int) ($stmt->fetchColumn() ?: 0);
        if ($id > 0) {
            return user_by_id($id);
        }
    }
    $email = strtolower(trim((string) ($fbUser['email'] ?? '')));
    if ($email !== '') {
        $stmt = db()->prepare('SELECT id FROM user WHERE LOWER(email) = LOWER(?) LIMIT 1');
        $stmt->execute([$email]);
        $id = (int) ($stmt->fetchColumn() ?: 0);
        if ($id > 0) {
            return user_by_id($id);
        }
    }
    $phone = phone_digits_my((string) ($fbUser['phoneNumber'] ?? ''));
    if ($phone !== '') {
        $stmt = db()->prepare('SELECT id FROM user WHERE tel IN (?, ?, ?) LIMIT 1');
        $stmt->execute(['+60' . $phone, '0' . $phone, $phone]);
        $id = (int) ($stmt->fetchColumn() ?: 0);
        if ($id > 0) {
            return user_by_id($id);
        }
    }
    return null;
}

function firebase_verification_missing(array $fbUser, array $localUser): array
{
    $localEmail = strtolower(trim((string) ($localUser['email'] ?? '')));
    $fbEmail = strtolower(trim((string) ($fbUser['email'] ?? '')));
    $needsEmail = $localEmail !== ''
        && ($fbEmail !== $localEmail || empty($fbUser['emailVerified']));
    $localPhone = phone_digits_my((string) ($localUser['tel'] ?? ''));
    $fbPhone = phone_digits_my((string) ($fbUser['phoneNumber'] ?? ''));
    $localPhoneVerified = !empty($localUser['phone_verified_at']);
    $needsPhone = $localPhone !== ''
        && !$localPhoneVerified
        && ($fbPhone === '' || $fbPhone !== $localPhone);
    return [$needsEmail, $needsPhone];
}

function firebase_unverified_response(array $fbUser, array $localUser): void
{
    [$needsEmail, $needsPhone] = firebase_verification_missing($fbUser, $localUser);
    $localEmail = strtolower(trim((string) ($localUser['email'] ?? '')));
    respond([
        'error' => 'Sila sahkan e-mel dan nombor telefon anda sebelum log masuk.',
        'code' => 'unverified',
        'needs_email' => $needsEmail,
        'needs_phone' => $needsPhone,
        'email' => $localEmail,
        'phone' => phone_e164_my((string) ($localUser['tel'] ?? '')),
        'firebase_email' => strtolower(trim((string) ($fbUser['email'] ?? ''))),
        'firebase_phone' => (string) ($fbUser['phoneNumber'] ?? ''),
        'email_verified' => !empty($fbUser['emailVerified']),
    ], 403);
}

function firebase_mark_verified(int $userId, array $fbUser, array $localUser): void
{
    if (!firebase_user_columns_ready()) {
        return;
    }
    [$needsEmail, $needsPhone] = firebase_verification_missing($fbUser, $localUser);
    $uid = trim((string) ($fbUser['localId'] ?? ''));
    db()->prepare('UPDATE user SET firebase_uid = ? WHERE firebase_uid = ? AND id <> ?')
        ->execute(['', $uid, $userId]);
    db()->prepare(
        'UPDATE user
            SET firebase_uid = ?,
                email_verified_at = IF(?, COALESCE(email_verified_at, NOW()), email_verified_at),
                phone_verified_at = IF(?, COALESCE(phone_verified_at, NOW()), phone_verified_at)
          WHERE id = ?'
    )->execute([$uid, $needsEmail ? 0 : 1, $needsPhone ? 0 : 1, $userId]);
}

function firebase_complete_login(string $idToken): void
{
    throttle_check('flogin-ip:' . client_ip(), 60, 600);
    $fbUser = firebase_lookup_id_token($idToken);
    if ($fbUser === null) {
        throttle_hit('flogin-ip:' . client_ip(), 600);
        fail('Pengesahan Firebase tidak sah atau telah tamat tempoh.', 401);
    }
    $localUser = firebase_find_local_user($fbUser);
    if ($localUser === null) {
        fail('Tiada akaun MYAMANAH didaftarkan untuk akaun Firebase ini.', 404);
    }
    if ($localUser['status'] !== 'ACTIVE') {
        fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
    }
    if ((string) $localUser['type'] !== 'ADMIN' && !project_live()) {
        fail(project_maintenance_error(), 403);
    }
    [$needsEmail, $needsPhone] = firebase_verification_missing($fbUser, $localUser);
    if ($needsEmail || $needsPhone) {
        firebase_unverified_response($fbUser, $localUser);
    }
    firebase_mark_verified((int) $localUser['id'], $fbUser, $localUser);
    log_action('user', (int) $localUser['id'], 'LOGIN', (int) $localUser['id']);
    respond(login_payload($localUser));
}

function firebase_send_verify_email(string $idToken): void
{
    if ($idToken === '') {
        return;
    }
    firebase_http_post('accounts:sendOobCode', [
        'requestType' => 'VERIFY_EMAIL',
        'idToken' => $idToken,
    ]);
}

function firebase_password_login(array $user, string $email, string $password): void
{
    $res = firebase_http_post('accounts:signInWithPassword', [
        'email' => $email,
        'password' => $password,
        'returnSecureToken' => true,
    ]);
    if ($res['status'] === 200 && !empty($res['json']['idToken'])) {
        firebase_complete_login((string) $res['json']['idToken']);
    }
    $code = firebase_error_code($res);
    if ($res['status'] === 0) {
        fail('Perkhidmatan Firebase tidak dapat dihubungi. Sila cuba lagi.', 502);
    }
    // New Firebase projects hide account existence, so try creating the
    // Firebase login for existing MYAMANAH members on first sign-in.
    $signUp = firebase_http_post('accounts:signUp', [
        'email' => $email,
        'password' => $password,
        'returnSecureToken' => true,
    ]);
    if ($signUp['status'] === 200 && !empty($signUp['json']['idToken'])) {
        $idToken = (string) $signUp['json']['idToken'];
        firebase_send_verify_email($idToken);
        firebase_complete_login($idToken);
    }
    $signUpCode = firebase_error_code($signUp);
    if ($signUp['status'] === 0) {
        fail('Perkhidmatan Firebase tidak dapat dihubungi. Sila cuba lagi.', 502);
    }
    if ($signUpCode === 'WEAK_PASSWORD') {
        log_action('user', (int) $user['id'], 'LOGIN', (int) $user['id']);
        respond(login_payload($user));
    }
    if ($signUpCode === 'EMAIL_EXISTS') {
        firebase_http_post('accounts:sendOobCode', [
            'requestType' => 'PASSWORD_RESET',
            'email' => $email,
        ]);
        respond([
            'error' => 'Kata laluan akaun Firebase anda berbeza. Pautan tetapan semula kata laluan telah dihantar ke e-mel anda.',
            'code' => 'firebase_password',
        ], 409);
    }
    error_log('[myamanah-firebase-login] ' . $code . ' / ' . $signUpCode);
    fail('Pengesahan Firebase gagal. Sila cuba lagi.', 502);
}

function myid_enabled(array $config): bool
{
    return trim((string) $config['realm']) !== ''
        && trim((string) $config['client_id']) !== ''
        && trim((string) $config['redirect_uri']) !== '';
}

function myid_endpoint(array $config, string $which): string
{
    $paths = [
        'auth' => '/protocol/openid-connect/auth',
        'token' => '/protocol/openid-connect/token',
        'userinfo' => '/protocol/openid-connect/userinfo',
    ];
    return rtrim((string) $config['base_url'], '/')
        . '/realms/' . rawurlencode(trim((string) $config['realm']))
        . ($paths[$which] ?? '');
}

function myid_store_dir(): string
{
    $dir = rtrim(sys_get_temp_dir(), DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . 'myamanah-mydid';
    if (!is_dir($dir)) {
        @mkdir($dir, 0775, true);
    }
    return $dir;
}

function myid_store_put(string $kind, array $data, int $ttl): string
{
    $id = bin2hex(random_bytes(32));
    $data['exp'] = time() + $ttl;
    @file_put_contents(
        myid_store_dir() . DIRECTORY_SEPARATOR . $kind . '-' . $id . '.json',
        json_encode($data),
        LOCK_EX
    );
    foreach (glob(myid_store_dir() . DIRECTORY_SEPARATOR . $kind . '-*.json') ?: [] as $old) {
        if (@filemtime($old) < time() - 3600) {
            @unlink($old);
        }
    }
    return $id;
}

function myid_store_take(string $kind, string $id): ?array
{
    if (!preg_match('/^[a-f0-9]{64}$/', $id)) {
        return null;
    }
    $file = myid_store_dir() . DIRECTORY_SEPARATOR . $kind . '-' . $id . '.json';
    if (!is_file($file)) {
        return null;
    }
    $raw = @file_get_contents($file);
    @unlink($file);
    $data = json_decode($raw ?: '', true);
    if (!is_array($data) || (int) ($data['exp'] ?? 0) < time()) {
        return null;
    }
    return $data;
}

function myid_app_url(array $config): string
{
    $app = trim((string) ($config['app_url'] ?? ''));
    if ($app !== '') {
        return $app;
    }
    $https = !empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off';
    $host = (string) ($_SERVER['HTTP_HOST'] ?? 'localhost');
    return ($https ? 'https' : 'http') . '://' . $host . '/';
}

function myid_back_to_app(array $config, array $params): void
{
    $base = myid_app_url($config);
    $sep = str_contains($base, '?') ? '&' : '?';
    header('Location: ' . $base . $sep . http_build_query($params, '', '&', PHP_QUERY_RFC3986), true, 302);
    exit;
}

function myid_http(string $method, string $url, array $headers = [], ?string $body = null): array
{
    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_CUSTOMREQUEST => $method,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_TIMEOUT => 15,
        ]);
        if ($body !== null) {
            curl_setopt($ch, CURLOPT_POSTFIELDS, $body);
        }
        $raw = curl_exec($ch);
        $status = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        $error = curl_error($ch);
        curl_close($ch);
        if ($raw === false) {
            throw new RuntimeException('MYDigitalID: ' . ($error !== '' ? $error : 'sambungan gagal.'));
        }
        return ['status' => $status, 'body' => (string) $raw];
    }
    $context = stream_context_create(['http' => [
        'method' => $method,
        'header' => implode("\r\n", $headers),
        'content' => $body ?? '',
        'timeout' => 15,
        'ignore_errors' => true,
    ]]);
    $raw = @file_get_contents($url, false, $context);
    $status = 0;
    foreach ($http_response_header ?? [] as $line) {
        if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $m)) {
            $status = (int) $m[1];
        }
    }
    if ($raw === false) {
        throw new RuntimeException('MYDigitalID: tidak dapat menghubungi pelayan identiti.');
    }
    return ['status' => $status, 'body' => (string) $raw];
}

function google_b64url_decode(string $value): string
{
    $raw = strtr(trim($value), '-_', '+/');
    $pad = strlen($raw) % 4;
    if ($pad > 0) {
        $raw .= str_repeat('=', 4 - $pad);
    }
    $decoded = base64_decode($raw, true);
    return $decoded === false ? '' : $decoded;
}

function google_der_len(int $length): string
{
    if ($length < 0x80) {
        return chr($length);
    }
    $bytes = '';
    while ($length > 0) {
        $bytes = chr($length & 0xFF) . $bytes;
        $length >>= 8;
    }
    return chr(0x80 | strlen($bytes)) . $bytes;
}

function google_jwk_pem(array $jwk): ?string
{
    if (($jwk['kty'] ?? '') !== 'RSA' || empty($jwk['n']) || empty($jwk['e'])) {
        return null;
    }
    $n = google_b64url_decode((string) $jwk['n']);
    $e = google_b64url_decode((string) $jwk['e']);
    if ($n === '' || $e === '') {
        return null;
    }
    $derInt = static function (string $bytes): string {
        $bytes = ltrim($bytes, "\x00");
        if ($bytes === '' || ord($bytes[0]) > 0x7F) {
            $bytes = "\x00" . $bytes;
        }
        return "\x02" . google_der_len(strlen($bytes)) . $bytes;
    };
    $rsaKey = $derInt($n) . $derInt($e);
    $rsaSeq = "\x30" . google_der_len(strlen($rsaKey)) . $rsaKey;
    $bitString = "\x03" . google_der_len(strlen($rsaSeq) + 1) . "\x00" . $rsaSeq;
    $algorithm = "\x30\x0D\x06\x09\x2A\x86\x48\x86\xF7\x0D\x01\x01\x01\x05\x00";
    $spki = "\x30" . google_der_len(strlen($algorithm . $bitString)) . $algorithm . $bitString;
    return "-----BEGIN PUBLIC KEY-----\n" . chunk_split(base64_encode($spki), 64, "\n") . "-----END PUBLIC KEY-----\n";
}

function google_certs(bool $forceRefresh = false): array
{
    $file = myid_store_dir() . DIRECTORY_SEPARATOR . 'google-certs.json';
    $readCache = static function () use ($file): array {
        if (!is_file($file)) {
            return [];
        }
        $cached = json_decode((string) @file_get_contents($file), true);
        if (!is_array($cached) || !is_array($cached['certs'] ?? null)) {
            return [];
        }
        return $cached['certs'];
    };
    if (!$forceRefresh && is_file($file) && time() - (int) @filemtime($file) < 6 * 3600) {
        $cached = $readCache();
        if ($cached !== []) {
            return $cached;
        }
    }
    try {
        $res = myid_http('GET', 'https://www.googleapis.com/oauth2/v3/certs', ['Accept: application/json']);
        if ($res['status'] >= 200 && $res['status'] < 300) {
            $json = json_decode($res['body'], true);
            $certs = is_array($json['keys'] ?? null) ? $json['keys'] : (is_array($json) ? $json : []);
            if ($certs !== []) {
                @file_put_contents($file, json_encode(['certs' => $certs]), LOCK_EX);
                return $certs;
            }
        }
    } catch (Throwable $e) {
        error_log('[myamanah-google] certs: ' . $e->getMessage());
    }
    return $readCache();
}

function google_verify_id_token(string $credential): ?array
{
    $clientId = trim((string) (google_config()['client_id'] ?? ''));
    if ($clientId === '' || !function_exists('openssl_verify') || !function_exists('openssl_pkey_get_public')) {
        return null;
    }
    $parts = explode('.', trim($credential));
    if (count($parts) !== 3) {
        return null;
    }
    [$header64, $payload64, $signature64] = $parts;
    $header = json_decode(google_b64url_decode($header64), true);
    $claims = json_decode(google_b64url_decode($payload64), true);
    if (!is_array($header) || !is_array($claims)) {
        return null;
    }
    if (strtoupper((string) ($header['alg'] ?? '')) !== 'RS256') {
        return null;
    }
    $issuer = (string) ($claims['iss'] ?? '');
    if (!in_array($issuer, ['accounts.google.com', 'https://accounts.google.com'], true)) {
        return null;
    }
    $audience = $claims['aud'] ?? '';
    if (is_array($audience)) {
        if (!in_array($clientId, $audience, true)) {
            return null;
        }
    } elseif ((string) $audience !== $clientId) {
        return null;
    }
    $exp = (int) ($claims['exp'] ?? 0);
    $iat = (int) ($claims['iat'] ?? 0);
    if ($exp <= time() - 60 || $iat > time() + 300) {
        return null;
    }
    $verified = $claims['email_verified'] ?? false;
    if (!($verified === true || $verified === 'true' || $verified === 1)) {
        return null;
    }
    $email = strtolower(trim((string) ($claims['email'] ?? '')));
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        return null;
    }
    $kid = (string) ($header['kid'] ?? '');
    $signature = google_b64url_decode($signature64);
    if ($kid === '' || $signature === '') {
        return null;
    }
    $signed = $header64 . '.' . $payload64;
    $matches = static function (array $certs) use ($kid, $signed, $signature): bool {
        foreach ($certs as $jwk) {
            if (!is_array($jwk) || (string) ($jwk['kid'] ?? '') !== $kid) {
                continue;
            }
            $pem = google_jwk_pem($jwk);
            if ($pem === null) {
                continue;
            }
            $key = @openssl_pkey_get_public($pem);
            if ($key !== false && openssl_verify($signed, $signature, $key, OPENSSL_ALGO_SHA256) === 1) {
                return true;
            }
        }
        return false;
    };
    if ($matches(google_certs(false))) {
        return $claims;
    }
    if ($matches(google_certs(true))) {
        return $claims;
    }
    return null;
}

function lokaliti_chain(int $nodeId): array
{
    $stmt = db()->prepare(
        'SELECT l.id, l.name, l.parent, lt.name AS type_name
         FROM lokaliti l LEFT JOIN lokaliti_type lt ON lt.id = l.type
         WHERE l.id = ? LIMIT 1'
    );
    $levels = ['CAWANGAN' => null, 'KAWASAN' => null, 'NEGERI' => null];
    $seen = [];
    $node = null;
    $current = $nodeId;
    while ($current > 0 && count($seen) < 6 && !isset($seen[$current])) {
        $seen[$current] = true;
        $stmt->execute([$current]);
        $node = $stmt->fetch();
        if (!$node) {
            break;
        }
        $type = strtoupper((string) $node['type_name']);
        if (array_key_exists($type, $levels) && $levels[$type] === null) {
            $levels[$type] = ['id' => (int) $node['id'], 'name' => (string) $node['name']];
        }
        $current = (int) $node['parent'];
    }
    return $levels;
}

function setiausaha_rows(array $levels): array
{
    $stmt = db()->prepare(
        "SELECT u.name, u.email, u.tel, r.name AS role_name
         FROM lokaliti_people lp
         JOIN user u ON u.id = lp.user
         JOIN role r ON r.id = lp.role
         WHERE lp.lokaliti = ? AND " . membership_current_sql('lp') . "
               AND UPPER(r.name) LIKE '%SETIAUSAHA%'
         ORDER BY lp.id"
    );
    $rows = [];
    foreach ($levels as $level => $node) {
        if ($node === null) {
            $rows[] = ['level' => $level, 'lokaliti' => '', 'name' => null, 'email' => null, 'tel' => null, 'role' => null];
            continue;
        }
        $stmt->execute([$node['id']]);
        $people = $stmt->fetchAll();
        if (!$people) {
            $rows[] = ['level' => $level, 'lokaliti' => $node['name'], 'name' => null, 'email' => null, 'tel' => null, 'role' => null];
            continue;
        }
        foreach ($people as $person) {
            $rows[] = [
                'level' => $level,
                'lokaliti' => $node['name'],
                'name' => (string) $person['name'],
                'email' => (string) $person['email'],
                'tel' => (string) $person['tel'],
                'role' => (string) $person['role_name'],
            ];
        }
    }
    return $rows;
}

function waiting_users(): array
{
    return db()->query(
        user_select() . " WHERE u.status = 'WAITING' ORDER BY u.name LIMIT 50"
    )->fetchAll();
}

function role_filled(): array
{
    $counts = [];
    foreach (db()->query(
        "SELECT role, COUNT(*) AS c FROM (
             SELECT role, ROW_NUMBER() OVER (
                 PARTITION BY user ORDER BY (status = 'ACTIVE') DESC, id DESC
             ) AS rn
             FROM lokaliti_people
         ) t WHERE rn = 1 GROUP BY role"
    ) as $r) {
        $counts[(int) $r['role']] = (int) $r['c'];
    }
    return $counts;
}

function member_demographics(?array $scopeIds = null): array
{
    $gender = ['LELAKI' => 0, 'PEREMPUAN' => 0];
    $age = ['18-25' => 0, '26-40' => 0, '41-60' => 0, '61+' => 0];
    $otherGender = 0;
    $otherAge = 0;
    $total = 0;

    $pdo = db();
    if ($scopeIds === null) {
        $stmt = $pdo->query(
            "SELECT mykad FROM user WHERE type = 'AHLI' AND status = 'ACTIVE'"
        );
    } else {
        if ($scopeIds === []) {
            $stmt = null;
        } else {
            $in = implode(',', array_fill(0, count($scopeIds), '?'));
            $stmt = $pdo->prepare(
                "SELECT u.mykad
                   FROM (SELECT user, COALESCE(MAX(CASE WHEN status = 'ACTIVE' THEN id END), MAX(id)) AS cur_id
                           FROM lokaliti_people GROUP BY user) mc
                   JOIN lokaliti_people lp ON lp.id = mc.cur_id AND lp.lokaliti IN ($in)
                   JOIN user u ON u.id = lp.user
                  WHERE u.type = 'AHLI' AND u.status = 'ACTIVE'"
            );
            $stmt->execute($scopeIds);
        }
    }

    $todayYear = (int) date('Y');
    $todayMonth = (int) date('n');
    $todayDay = (int) date('j');
    $currentYY = $todayYear % 100;

    if ($stmt !== null) {
        while ($row = $stmt->fetch(PDO::FETCH_ASSOC)) {
            $total++;
            $digits = preg_replace('/\D+/', '', (string) ($row['mykad'] ?? ''));

            if ($digits === '') {
                $otherGender++;
            } else {
                $lastDigit = (int) substr($digits, -1);
                if ($lastDigit % 2 === 0) {
                    $gender['PEREMPUAN']++;
                } else {
                    $gender['LELAKI']++;
                }
            }

            $ageCounted = false;
            if (strlen($digits) >= 6) {
                $yy = (int) substr($digits, 0, 2);
                $mm = (int) substr($digits, 2, 2);
                $dd = (int) substr($digits, 4, 2);
                $year = $yy <= $currentYY ? 2000 + $yy : 1900 + $yy;
                if (checkdate($mm, $dd, $year)) {
                    $ageYears = $todayYear - $year;
                    if ($todayMonth < $mm || ($todayMonth === $mm && $todayDay < $dd)) {
                        $ageYears--;
                    }
                    if ($ageYears >= 0) {
                        $ageCounted = true;
                        if ($ageYears < 18) {
                            $otherAge++;
                        } elseif ($ageYears <= 25) {
                            $age['18-25']++;
                        } elseif ($ageYears <= 40) {
                            $age['26-40']++;
                        } elseif ($ageYears <= 60) {
                            $age['41-60']++;
                        } else {
                            $age['61+']++;
                        }
                    }
                }
            }
            if (!$ageCounted) {
                $otherAge++;
            }
        }
    }

    if ($otherGender > 0) {
        $gender['LAIN'] = $otherGender;
    }
    if ($otherAge > 0) {
        $age['LAIN'] = $otherAge;
    }

    return [
        'total' => $total,
        'gender' => $gender,
        'age' => $age,
    ];
}

function stats(): array
{
    $pdo = db();

    $byStatus = ['ACTIVE' => 0, 'WAITING' => 0, 'HOLD' => 0, '' => 0];
    $byType = ['ADMIN' => 0, 'AHLI' => 0, 'MANAGER' => 0, 'STAFF' => 0];
    foreach ($pdo->query('SELECT status, type, COUNT(*) AS c FROM user GROUP BY status, type') as $r) {
        $count = (int) $r['c'];
        $statusKey = (string) $r['status'];
        $typeKey = (string) $r['type'];
        $byStatus[$statusKey] = ($byStatus[$statusKey] ?? 0) + $count;
        $byType[$typeKey] = ($byType[$typeKey] ?? 0) + $count;
    }

    $lokalitiByType = [];
    $totalLokaliti = 0;
    foreach ($pdo->query(
        'SELECT lt.name, COUNT(*) AS c FROM lokaliti l
         JOIN lokaliti_type lt ON lt.id = l.type GROUP BY lt.name ORDER BY l.type'
    ) as $r) {
        $lokalitiByType[(string) $r['name']] = (int) $r['c'];
        $totalLokaliti += (int) $r['c'];
    }

    $filled = [];
    try {
        $filled = role_filled();
    } catch (Throwable $e) {
        $filled = [];
    }
    $totalRoles = 0;
    $totalQty = 0;
    $vacant = 0;
    foreach ($pdo->query('SELECT id, qty_vacant FROM role') as $r) {
        $totalRoles++;
        $qty = (int) $r['qty_vacant'];
        $used = $filled[(int) $r['id']] ?? 0;
        $totalQty += $qty;
        $vacant += max($qty - $used, 0);
    }

    $year = (int) date('Y');
    $membersRegistered = (int) $pdo->query("SELECT COUNT(*) FROM user WHERE type = 'AHLI'")->fetchColumn();
    $activitiesThisYear = 0;
    try {
        $stmt = $pdo->prepare('SELECT COUNT(*) FROM aktiviti WHERE YEAR(start_date) = ?');
        $stmt->execute([$year]);
        $activitiesThisYear = (int) $stmt->fetchColumn();
    } catch (Throwable $e) {
        // Aktiviti table is optional on older copies of the database.
        $activitiesThisYear = 0;
    }
    $pendingTransfer = 0;
    if (lokaliti_people_has_column('date_apply_transfer')) {
        $pendingTransfer = (int) $pdo->query(
            "SELECT COUNT(DISTINCT user) FROM lokaliti_people
              WHERE date_apply_transfer IS NOT NULL
                AND date_apply_transfer <> '0000-00-00 00:00:00'"
        )->fetchColumn();
    }
    $pendingBerhenti = 0;
    if (lokaliti_people_has_column('date_apply_berhenti')) {
        $pendingBerhenti = (int) $pdo->query(
            "SELECT COUNT(DISTINCT user) FROM lokaliti_people
              WHERE date_apply_berhenti IS NOT NULL
                AND date_apply_berhenti <> '0000-00-00 00:00:00'"
        )->fetchColumn();
    }
    $memberNew = array_fill(0, 12, 0);
    $stmt = $pdo->prepare(
        "SELECT MONTH(date_reg) AS m, COUNT(*) AS c FROM user
          WHERE type = 'AHLI' AND YEAR(date_reg) = ? GROUP BY MONTH(date_reg)"
    );
    $stmt->execute([$year]);
    foreach ($stmt->fetchAll() as $r) {
        $idx = (int) $r['m'] - 1;
        if ($idx >= 0 && $idx < 12) {
            $memberNew[$idx] = (int) $r['c'];
        }
    }
    $priorStmt = $pdo->prepare(
        "SELECT COUNT(*) FROM user WHERE type = 'AHLI' AND date_reg < ?"
    );
    $priorStmt->execute([sprintf('%04d-01-01 00:00:00', $year)]);
    $running = (int) $priorStmt->fetchColumn();
    $memberExisting = [];
    for ($i = 0; $i < 12; $i++) {
        $memberExisting[] = $running;
        $running += $memberNew[$i];
    }

    return [
        'users' => [
            'total' => array_sum($byStatus),
            'by_status' => $byStatus,
            'by_type' => $byType,
        ],
        'lokaliti' => [
            'total' => $totalLokaliti,
            'by_type' => $lokalitiByType,
        ],
        'roles' => [
            'total' => $totalRoles,
            'qty' => $totalQty,
            'filled' => $totalQty - $vacant,
            'vacant' => $vacant,
        ],
        'members' => [
            'registered' => $membersRegistered,
        ],
        'pertubuhan' => [
            'total' => $totalLokaliti,
        ],
        'aktiviti' => [
            'year' => $year,
            'total' => $activitiesThisYear,
        ],
        'applications' => [
            'transfer' => $pendingTransfer,
            'berhenti' => $pendingBerhenti,
        ],
        'member_report' => [
            'year' => $year,
            'new' => $memberNew,
            'existing' => $memberExisting,
        ],
        'demographics' => member_demographics(),
    ];
}

function stats_scoped(int $scopeId): array
{
    $pdo = db();
    $ids = lokaliti_descendant_ids($scopeId);
    $totalLokalitiRows = (int) $pdo->query('SELECT COUNT(*) FROM lokaliti')->fetchColumn();
    if ($ids !== [] && count($ids) >= $totalLokalitiRows) {
        return stats();
    }
    $year = (int) date('Y');
    $byStatus = ['ACTIVE' => 0, 'WAITING' => 0, 'HOLD' => 0, '' => 0];
    $byType = ['ADMIN' => 0, 'AHLI' => 0, 'MANAGER' => 0, 'STAFF' => 0];
    $lokalitiByType = [];
    $membersRegistered = 0;
    $activities = 0;
    $pendingTransfer = 0;
    $pendingBerhenti = 0;
    $memberNew = array_fill(0, 12, 0);
    $memberExisting = array_fill(0, 12, 0);
    if ($ids !== []) {
        $in = implode(',', array_fill(0, count($ids), '?'));
        $stmt = $pdo->prepare(
            "SELECT u.status, u.type, COUNT(*) AS c
               FROM (SELECT user, COALESCE(MAX(CASE WHEN status = 'ACTIVE' THEN id END), MAX(id)) AS cur_id
                       FROM lokaliti_people GROUP BY user) mc
               JOIN lokaliti_people lp ON lp.id = mc.cur_id AND lp.lokaliti IN ($in)
               JOIN user u ON u.id = lp.user
              GROUP BY u.status, u.type"
        );
        $stmt->execute($ids);
        foreach ($stmt->fetchAll() as $r) {
            $count = (int) $r['c'];
            $byStatus[(string) $r['status']] = ($byStatus[(string) $r['status']] ?? 0) + $count;
            $byType[(string) $r['type']] = ($byType[(string) $r['type']] ?? 0) + $count;
            if ((string) $r['type'] === 'AHLI') {
                $membersRegistered += $count;
            }
        }
        $stmt = $pdo->prepare(
            "SELECT lt.name, COUNT(*) AS c
               FROM lokaliti l
               JOIN lokaliti_type lt ON lt.id = l.type
              WHERE l.id IN ($in)
              GROUP BY lt.name"
        );
        $stmt->execute($ids);
        foreach ($stmt->fetchAll() as $r) {
            $lokalitiByType[(string) $r['name']] = (int) $r['c'];
        }
        try {
            $stmt = $pdo->prepare(
                "SELECT COUNT(*) FROM aktiviti WHERE YEAR(start_date) = ? AND locality IN ($in)"
            );
            $stmt->execute(array_merge([$year], $ids));
            $activities = (int) $stmt->fetchColumn();
        } catch (Throwable $e) {
            $activities = 0;
        }
        foreach (['transfer' => 'date_apply_transfer', 'berhenti' => 'date_apply_berhenti'] as $key => $col) {
            if (!lokaliti_people_has_column($col)) {
                continue;
            }
            $stmt = $pdo->prepare(
                "SELECT COUNT(DISTINCT lpp.user)
                   FROM lokaliti_people lpp
                  WHERE lpp.$col IS NOT NULL
                    AND lpp.$col <> '0000-00-00 00:00:00'
                    AND EXISTS (
                        SELECT 1 FROM lokaliti_people cur
                         WHERE cur.user = lpp.user
                           AND cur.lokaliti IN ($in)
                           AND cur.id = (
                               SELECT COALESCE(MAX(CASE WHEN x.status = 'ACTIVE' THEN x.id END), MAX(x.id))
                                 FROM lokaliti_people x WHERE x.user = lpp.user
                           )
                    )"
            );
            $stmt->execute($ids);
            $count = (int) $stmt->fetchColumn();
            if ($key === 'transfer') {
                $pendingTransfer = $count;
            } else {
                $pendingBerhenti = $count;
            }
        }
        $scopedUsers = "(SELECT su.type, su.date_reg
                           FROM (SELECT user, COALESCE(MAX(CASE WHEN status = 'ACTIVE' THEN id END), MAX(id)) AS cur_id
                                   FROM lokaliti_people GROUP BY user) mc
                           JOIN lokaliti_people lp ON lp.id = mc.cur_id AND lp.lokaliti IN ($in)
                           JOIN user su ON su.id = lp.user) scoped_users";
        $stmt = $pdo->prepare(
            "SELECT MONTH(date_reg) AS m, COUNT(*) AS c FROM $scopedUsers
              WHERE type = 'AHLI' AND YEAR(date_reg) = ? GROUP BY MONTH(date_reg)"
        );
        $stmt->execute(array_merge($ids, [$year]));
        foreach ($stmt->fetchAll() as $r) {
            $idx = (int) $r['m'] - 1;
            if ($idx >= 0 && $idx < 12) {
                $memberNew[$idx] = (int) $r['c'];
            }
        }
        $stmt = $pdo->prepare(
            "SELECT COUNT(*) FROM $scopedUsers WHERE type = 'AHLI' AND date_reg < ?"
        );
        $stmt->execute(array_merge($ids, [sprintf('%04d-01-01 00:00:00', $year)]));
        $running = (int) $stmt->fetchColumn();
        for ($i = 0; $i < 12; $i++) {
            $memberExisting[$i] = $running;
            $running += $memberNew[$i];
        }
    }
    $totalLokaliti = array_sum($lokalitiByType);
    return [
        'users' => [
            'total' => array_sum($byStatus),
            'by_status' => $byStatus,
            'by_type' => $byType,
        ],
        'lokaliti' => [
            'total' => $totalLokaliti,
            'by_type' => $lokalitiByType,
        ],
        'roles' => ['total' => 0, 'qty' => 0, 'filled' => 0, 'vacant' => 0],
        'members' => ['registered' => $membersRegistered],
        'pertubuhan' => ['total' => $totalLokaliti],
        'aktiviti' => ['year' => $year, 'total' => $activities],
        'applications' => [
            'transfer' => $pendingTransfer,
            'berhenti' => $pendingBerhenti,
        ],
        'member_report' => [
            'year' => $year,
            'new' => $memberNew,
            'existing' => $memberExisting,
        ],
        'demographics' => member_demographics($ids),
    ];
}

function toyyibpay_columns_ready(): bool
{
    static $ready = null;
    if ($ready === null) {
        $columns = [];
        try {
            foreach (db()->query('SHOW COLUMNS FROM project')->fetchAll(PDO::FETCH_COLUMN) as $name) {
                $columns[strtolower((string) $name)] = true;
            }
        } catch (Throwable $e) {
            $columns = [];
        }
        $ready = isset($columns['toyyibpay_secret_key'], $columns['toyyibpay_category_code']);
    }
    return $ready;
}

function toyyibpay_config(): array
{
    static $config = null;
    if ($config !== null) {
        return $config;
    }
    $config = ['secret' => '', 'category' => ''];
    if (!toyyibpay_columns_ready()) {
        return $config;
    }
    try {
        $row = db()->query(
            'SELECT toyyibpay_secret_key, toyyibpay_category_code FROM project ORDER BY id LIMIT 1'
        )->fetch();
        if ($row) {
            $config['secret'] = trim((string) ($row['toyyibpay_secret_key'] ?? ''));
            $config['category'] = trim((string) ($row['toyyibpay_category_code'] ?? ''));
        }
    } catch (Throwable $e) {
        error_log('[myamanah-toyyibpay-config] ' . $e->getMessage());
    }
    return $config;
}

function toyyibpay_request_base_url(): string
{
    if (defined('MYAMANAH_APP_ENV') && MYAMANAH_APP_ENV === 'live') {
        try {
            $ownerWeb = trim((string) (db()->query(
                'SELECT owner_web FROM project ORDER BY id LIMIT 1'
            )->fetchColumn() ?: ''));
        } catch (Throwable $e) {
            $ownerWeb = '';
        }
        if ($ownerWeb !== '') {
            return preg_match('#^https?://#i', $ownerWeb)
                ? rtrim($ownerWeb, '/')
                : 'https://' . rtrim($ownerWeb, '/');
        }
    }
    $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || (($_SERVER['SERVER_PORT'] ?? '') == 443);
    $host = trim((string) ($_SERVER['HTTP_HOST'] ?? 'localhost'));
    return ($https ? 'https' : 'http') . '://' . $host;
}

function toyyibpay_clean_text(string $value, int $max): string
{
    $clean = preg_replace('/[^A-Za-z0-9 _]+/', ' ', $value) ?? '';
    $clean = trim(preg_replace('/\s+/', ' ', $clean) ?? '');
    if ($max > 0 && strlen($clean) > $max) {
        $clean = rtrim(substr($clean, 0, $max));
    }
    return $clean;
}

function registration_fee_total(array $fee): float
{
    $amount = round((float) ($fee['rm'] ?? 0), 2);
    if (str_contains(strtoupper((string) ($fee['name'] ?? '')), 'KEAHLIAN TAHUNAN')) {
        $amount += 5.0;
    }
    return round($amount, 2);
}

function ivoter_http_get(string $url, string $apiKey): array
{
    $headers = ['Accept: application/json', 'X-API-Key: ' . $apiKey];
    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_HTTPGET => true,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_TIMEOUT => 15,
            CURLOPT_CONNECTTIMEOUT => 8,
        ]);
        $raw = curl_exec($ch);
        $status = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        $error = curl_error($ch);
        curl_close($ch);
        if ($raw === false) {
            throw new RuntimeException('iVoters: ' . ($error !== '' ? $error : 'sambungan gagal.'));
        }
        return ['status' => $status, 'body' => (string) $raw];
    }
    $context = stream_context_create(['http' => [
        'method' => 'GET',
        'header' => implode("\r\n", $headers),
        'timeout' => 15,
        'ignore_errors' => true,
    ]]);
    $raw = @file_get_contents($url, false, $context);
    $status = 0;
    foreach ($http_response_header ?? [] as $line) {
        if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $m)) {
            $status = (int) $m[1];
        }
    }
    if ($raw === false) {
        throw new RuntimeException('iVoters: tidak dapat menghubungi pelayan.');
    }
    return ['status' => $status, 'body' => (string) $raw];
}

function toyyibpay_http_post(string $url, array $params): array
{
    $payload = http_build_query($params);
    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_POST => true,
            CURLOPT_POSTFIELDS => $payload,
            CURLOPT_HTTPHEADER => [
                'Content-Type: application/x-www-form-urlencoded',
                'Accept: application/json',
            ],
            CURLOPT_TIMEOUT => 20,
            CURLOPT_CONNECTTIMEOUT => 8,
        ]);
        $raw = curl_exec($ch);
        $status = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        $error = curl_error($ch);
        curl_close($ch);
        if ($raw === false) {
            throw new RuntimeException('ToyyibPay: ' . ($error !== '' ? $error : 'sambungan gagal.'));
        }
        return ['status' => $status, 'body' => (string) $raw];
    }
    $context = stream_context_create(['http' => [
        'method' => 'POST',
        'header' => "Content-Type: application/x-www-form-urlencoded\r\nAccept: application/json",
        'content' => $payload,
        'timeout' => 20,
        'ignore_errors' => true,
    ]]);
    $raw = @file_get_contents($url, false, $context);
    $status = 0;
    foreach ($http_response_header ?? [] as $line) {
        if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $m)) {
            $status = (int) $m[1];
        }
    }
    if ($raw === false) {
        throw new RuntimeException('ToyyibPay: tidak dapat menghubungi gerbang pembayaran.');
    }
    return ['status' => $status, 'body' => (string) $raw];
}

function toyyibpay_create_bill(
    array $config,
    string $billName,
    string $billDescription,
    float $amount,
    string $refNo,
    string $billTo,
    string $billEmail,
    string $billPhone,
    string $returnUrl,
    string $callbackUrl
): string {
    $cents = (int) round($amount * 100);
    if ($cents < 100) {
        throw new RuntimeException('ToyyibPay: jumlah bayaran minimum RM1.00.');
    }
    $res = toyyibpay_http_post('https://toyyibpay.com/index.php/api/createBill', [
        'userSecretKey' => (string) $config['secret'],
        'categoryCode' => (string) $config['category'],
        'billName' => $billName,
        'billDescription' => $billDescription,
        'billPriceSetting' => 1,
        'billPayorInfo' => 1,
        'billAmount' => $cents,
        'billReturnUrl' => $returnUrl,
        'billCallbackUrl' => $callbackUrl,
        'billExternalReferenceNo' => $refNo,
        'billTo' => $billTo,
        'billEmail' => $billEmail,
        'billPhone' => $billPhone,
        'billSplitPayment' => 0,
        'billSplitPaymentArgs' => '',
        'billPaymentChannel' => '0',
    ]);
    $body = trim((string) ($res['body'] ?? ''));
    $decoded = json_decode($body, true);
    if (is_array($decoded)) {
        if (isset($decoded[0]) && is_array($decoded[0]) && !empty($decoded[0]['BillCode'])) {
            return (string) $decoded[0]['BillCode'];
        }
        if (!empty($decoded['BillCode'])) {
            return (string) $decoded['BillCode'];
        }
        if (strtolower((string) ($decoded['status'] ?? '')) === 'error' && !empty($decoded['msg'])) {
            throw new RuntimeException('ToyyibPay: ' . (string) $decoded['msg']);
        }
    }
    $plain = trim(strip_tags($body));
    throw new RuntimeException(
        'ToyyibPay: ' . ($plain !== '' ? mb_substr($plain, 0, 200) : 'respons createBill tidak sah.')
    );
}

function toyyibpay_bill_status(string $secret, string $billCode): string
{
    $res = toyyibpay_http_post('https://toyyibpay.com/index.php/api/getBillTransactions', [
        'billCode' => $billCode,
        'userSecretKey' => $secret,
    ]);
    $body = trim((string) ($res['body'] ?? ''));
    $decoded = json_decode($body, true);
    if (!is_array($decoded)) {
        $plain = trim(strip_tags($body));
        throw new RuntimeException(
            'ToyyibPay: ' . ($plain !== '' ? mb_substr($plain, 0, 200) : 'respons getBillTransactions tidak sah.')
        );
    }
    if (isset($decoded['status']) && strtolower((string) $decoded['status']) === 'error') {
        throw new RuntimeException('ToyyibPay: ' . (string) ($decoded['msg'] ?? 'getBillTransactions gagal.'));
    }
    $rows = isset($decoded[0]) ? $decoded : ($decoded === [] ? [] : []);
    foreach ($rows as $row) {
        if (is_array($row) && (string) ($row['billpaymentStatus'] ?? '') === '1') {
            return 'PAID';
        }
    }
    return 'WAITING';
}

function activate_pending_memberships(PDO $pdo, array $userIds): int
{
    $userIds = array_values(array_unique(array_filter(array_map('intval', $userIds))));
    if ($userIds === []) {
        return 0;
    }
    $placeholders = implode(',', array_fill(0, count($userIds), '?'));
    $stmt = $pdo->prepare(
        "UPDATE lokaliti_people SET status = 'ACTIVE'
          WHERE user IN ($placeholders)
            AND status = 'WAITING'
            AND (date_apply_transfer IS NULL OR date_apply_transfer = '0000-00-00 00:00:00')
            AND (date_apply_berhenti IS NULL OR date_apply_berhenti = '0000-00-00 00:00:00')"
    );
    $stmt->execute($userIds);
    return $stmt->rowCount();
}

function toyyibpay_fee_rows_by_bill(string $billCode): array
{
    $stmt = db()->prepare(
        'SELECT uf.id, uf.user, uf.fees, uf.status, uf.rm, uf.pay_ref,
                u.ref_no AS user_ref_no, u.name AS user_name, f.name AS fee_name
         FROM user_fees uf
         JOIN user u ON u.id = uf.user
         LEFT JOIN fees f ON f.id = uf.fees
         WHERE uf.pay_ref = ? ORDER BY uf.id DESC'
    );
    $stmt->execute([$billCode]);
    return $stmt->fetchAll() ?: [];
}

function toyyibpay_fee_row_by_bill(string $billCode): ?array
{
    $rows = toyyibpay_fee_rows_by_bill($billCode);
    if ($rows === []) {
        return null;
    }
    $row = $rows[0];
    if (count($rows) > 1) {
        $total = 0.0;
        foreach ($rows as $item) {
            $total += (float) ($item['rm'] ?? 0);
        }
        $row['rm'] = $total;
        $row['fee_name'] = count($rows) . ' rekod yuran';
    }
    return $row;
}

function toyyibpay_mark_fee(string $billCode, bool $paid): ?array
{
    $rows = toyyibpay_fee_rows_by_bill($billCode);
    if ($rows === []) {
        return null;
    }
    $pdo = db();
    if ($paid) {
        $pdo->beginTransaction();
        try {
            $unpaidIds = [];
            foreach ($rows as $feeRow) {
                if ((string) ($feeRow['status'] ?? '') !== 'PAID') {
                    $unpaidIds[] = (int) $feeRow['id'];
                }
            }
            $pdo->prepare(
                "UPDATE user_fees SET status = 'PAID', method = 'FPX', date = NOW() WHERE pay_ref = ?"
            )->execute([$billCode]);
            foreach ($unpaidIds as $feeId) {
                finance_fee_record_trans($pdo, $feeId);
            }
            activate_pending_memberships($pdo, array_map('intval', array_column($rows, 'user')));
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    } else {
        $pdo->prepare(
            "UPDATE user_fees SET status = 'WAITING', method = 'FPX' WHERE pay_ref = ? AND status <> 'PAID'"
        )->execute([$billCode]);
    }
    return toyyibpay_fee_row_by_bill($billCode);
}

function register_member(array $data, bool $requireAddress = true, bool $onlinePayment = false): array
{
    $name = mb_strtoupper(trim((string) ($data['name'] ?? '')), 'UTF-8');
    $mykadRaw = trim((string) ($data['mykad'] ?? ''));
    $email = strtolower(trim((string) ($data['email'] ?? '')));
    $telRaw = trim((string) ($data['tel'] ?? ''));
    $password = (string) ($data['password'] ?? '');
    $stateCode = trim((string) ($data['state'] ?? ''));
    $lokalitiId = (int) ($data['lokaliti'] ?? 0);
    $addressInput = trim((string) ($data['address'] ?? ''));
    $feeId = (int) ($data['fee'] ?? 0);

    $errors = [];
    if (mb_strlen($name) < 3) {
        $errors['name'] = 'Masukkan nama penuh.';
    }
    if ($requireAddress && mb_strlen($addressInput) < 5) {
        $errors['address'] = 'Masukkan alamat.';
    }
    $mykadDigits = preg_replace('/\D/', '', $mykadRaw);
    if (strlen($mykadDigits) !== 12) {
        $errors['mykad'] = 'Masukkan 12 digit MyKad tanpa -.';
    }
    if (!filter_var($email, FILTER_VALIDATE_EMAIL) || !preg_match('/@gmail\.com$/', $email)) {
        $errors['email'] = 'Guna alamat e-mel @gmail.com sahaja.';
    }
    $telDigits = preg_replace('/\D/', '', $telRaw);
    if (str_starts_with($telDigits, '60')) {
        $telDigits = substr($telDigits, 2);
    }
    if (str_starts_with($telDigits, '0')) {
        $telDigits = substr($telDigits, 1);
    }
    if (strlen($telDigits) < 9 || strlen($telDigits) > 10) {
        $errors['tel'] = 'Masukkan nombor telefon yang sah tanpa -.';
    }
    if ($password !== '' && strlen($password) < 6) {
        $errors['password'] = 'Kata laluan sekurang-kurangnya 6 aksara.';
    }
    $stateStmt = db()->prepare('SELECT id, code, name FROM state WHERE code = ? LIMIT 1');
    $stateStmt->execute([$stateCode]);
    $state = $stateStmt->fetch();
    if (!$state) {
        $errors['state'] = 'Pilih negeri yang sah.';
    }
    $feeStmt = db()->prepare('SELECT id, name, rm FROM fees WHERE id = ? LIMIT 1');
    $feeStmt->execute([$feeId]);
    $fee = $feeStmt->fetch();
    if (!$fee) {
        $errors['fee'] = 'Pilih yuran keahlian.';
    }

    $lokalitiPath = [];
    $cawanganAddress = '';
    if ($lokalitiId <= 0) {
        $errors['lokaliti'] = 'Sila pilih pertubuhan cawangan.';
    } else {
        $nodeStmt = db()->prepare(
            'SELECT l.id, l.name, l.parent, l.address, lt.name AS type_name
             FROM lokaliti l LEFT JOIN lokaliti_type lt ON lt.id = l.type
             WHERE l.id = ? LIMIT 1'
        );
        $nodeStmt->execute([$lokalitiId]);
        $node = $nodeStmt->fetch();
        $types = [];
        $seen = [];
        while ($node && count($types) < 6 && !isset($seen[(int) $node['id']])) {
            $seen[(int) $node['id']] = true;
            if ($lokalitiPath === []) {
                $cawanganAddress = trim((string) ($node['address'] ?? ''));
            }
            $types[] = strtoupper((string) $node['type_name']);
            $lokalitiPath[] = (string) $node['name'];
            $parentId = (int) $node['parent'];
            if ($parentId <= 0) {
                break;
            }
            $nodeStmt->execute([$parentId]);
            $node = $nodeStmt->fetch();
        }
        if (array_slice($types, 0, 3) !== ['CAWANGAN', 'KAWASAN', 'NEGERI']) {
            $errors['lokaliti'] = 'Pilihan pertubuhan tidak lengkap.';
        } else {
            $lokalitiPath = array_slice($lokalitiPath, 0, 3);
        }
    }
    if ($errors) {
        return [422, ['error' => 'Sila semak maklumat permohonan.', 'errors' => $errors]];
    }

    $dupIc = db()->prepare(
        "SELECT id FROM user WHERE REPLACE(REPLACE(mykad, '-', ''), ' ', '') = ? LIMIT 1"
    );
    $dupIc->execute([$mykadDigits]);
    if ($dupIc->fetch()) {
        return [409, [
            'error' => 'MyKad ini telah didaftarkan. Sila log masuk atau gunakan MyKad lain.',
            'errors' => ['mykad' => 'MyKad ini telah didaftarkan.'],
        ]];
    }
    $dup = db()->prepare('SELECT id FROM user WHERE LOWER(email) = LOWER(?) LIMIT 1');
    $dup->execute([$email]);
    if ($dup->fetch()) {
        return [409, [
            'error' => 'E-mel ini telah didaftarkan. Sila log masuk atau gunakan e-mel lain.',
            'errors' => ['email' => 'E-mel ini telah didaftarkan.'],
        ]];
    }

    $feeTotal = registration_fee_total($fee);
    $toyyibConfig = ['secret' => '', 'category' => ''];
    if ($onlinePayment) {
        $toyyibConfig = toyyibpay_config();
        if ($toyyibConfig['secret'] === '' || $toyyibConfig['category'] === '') {
            return [503, [
                'error' => 'Gerbang pembayaran ToyyibPay belum dikonfigurasi. Sila hubungi urus setia.',
            ]];
        }
    }

    $mykad = $mykadDigits;
    $tel = '+60' . $telDigits;
    $shortPath = [];
    foreach ($lokalitiPath as $part) {
        $part = preg_replace('/^PARTI AMANAH NEGARA\s+/i', '', trim($part));
        $part = preg_replace('/^(NEGERI|KAWASAN|CAWANGAN)\s+/i', '', (string) $part);
        if ($part !== '') {
            $shortPath[] = $part;
        }
    }
    $locality = $shortPath ? implode(', ', $shortPath) : 'Pertubuhan #' . $lokalitiId;
    $address = $addressInput !== '' ? $addressInput . ' — ' . $locality : ($cawanganAddress !== '' ? $cawanganAddress : $locality);

    $pdo = db();
    $feeRowId = 0;
    $pdo->beginTransaction();
    try {
        $lock = $pdo->prepare('SELECT ref_no FROM user WHERE ref_no LIKE ? FOR UPDATE');
        $lock->execute([$state['code'] . '%']);
        $next = 1;
        foreach ($lock->fetchAll() as $row) {
            $suffix = substr((string) $row['ref_no'], strlen((string) $state['code']));
            if ($suffix !== '' && ctype_digit($suffix)) {
                $next = max($next, ((int) $suffix) + 1);
            }
        }
        $refNo = $state['code'] . str_pad((string) $next, 8, '0', STR_PAD_LEFT);
        $passHash = password_hash($password !== '' ? $password : bin2hex(random_bytes(16)), PASSWORD_DEFAULT);
        $insert = $pdo->prepare(
            "INSERT INTO user (status, ref_no, type, mykad, email, tel, passw, name, address, state, avatar)
             VALUES ('WAITING', ?, 'AHLI', ?, ?, ?, ?, ?, ?, ?, 'user_avatar.webp')"
        );
        $insert->execute([
            $refNo,
            $mykad,
            $email,
            $tel,
            $passHash,
            $name,
            $address,
            (int) $state['id'],
        ]);
        $newId = (int) $pdo->lastInsertId();
        $roleStmt = $pdo->prepare(
            "SELECT r.id FROM role r
               JOIN lokaliti l ON l.type = r.lokaliti_type
              WHERE l.id = ? AND r.iso = 'AHLI'
              ORDER BY r.id LIMIT 1"
        );
        $roleStmt->execute([$lokalitiId]);
        $roleId = (int) ($roleStmt->fetchColumn() ?: 0);
        if ($roleId <= 0) {
            $roleId = (int) ($pdo->query("SELECT id FROM role WHERE iso = 'AHLI' ORDER BY id LIMIT 1")->fetchColumn() ?: 0);
        }
        if ($roleId > 0) {
            $pdo->prepare(
                "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_transfer, excuse_berhenti, date_apply_transfer, date_apply_berhenti)
                 VALUES ('WAITING', ?, ?, ?, '', '', NULL, NULL)"
            )->execute([$lokalitiId, $newId, $roleId]);
        }
        if ($onlinePayment) {
            $feeInsert = $pdo->prepare(
                "INSERT INTO user_fees (status, user, fees, date, rm, pay_ref, method)
                 VALUES ('WAITING', ?, ?, NOW(), ?, '', 'FPX')"
            );
            $feeInsert->execute([
                $newId,
                (int) $fee['id'],
                number_format($feeTotal, 2, '.', ''),
            ]);
            $feeRowId = (int) $pdo->lastInsertId();
        }
        $pdo->commit();
    } catch (Throwable $e) {
        $pdo->rollBack();
        throw $e;
    }

    $billCode = '';
    if ($onlinePayment) {
        $rollbackRegistration = static function () use ($newId, $feeRowId): void {
            try {
                if ($feeRowId > 0) {
                    db()->prepare('DELETE FROM user_fees WHERE id = ?')->execute([$feeRowId]);
                }
                db()->prepare('DELETE FROM lokaliti_people WHERE user = ?')->execute([$newId]);
                db()->prepare('DELETE FROM user WHERE id = ?')->execute([$newId]);
            } catch (Throwable $cleanupError) {
                error_log('[myamanah-toyyibpay-cleanup] ' . $cleanupError->getMessage());
            }
        };
        try {
            $appBase = toyyibpay_request_base_url();
            $billCode = toyyibpay_create_bill(
                $toyyibConfig,
                toyyibpay_clean_text('Yuran Ahli ' . $refNo, 30),
                toyyibpay_clean_text('Yuran ' . (string) $fee['name'] . ' ' . $refNo, 100),
                $feeTotal,
                $refNo,
                $name,
                $email,
                '0' . $telDigits,
                $appBase . '/bayaran',
                $appBase . '/api/v1/toyyibpay/callback'
            );
        } catch (Throwable $e) {
            error_log('[myamanah-toyyibpay-create] ' . $e->getMessage());
            $rollbackRegistration();
            return [502, ['error' => 'Gagal memulakan pembayaran ToyyibPay. Sila cuba lagi.']];
        }
        try {
            db()->prepare('UPDATE user_fees SET pay_ref = ? WHERE id = ?')
                ->execute([$billCode, $feeRowId]);
        } catch (Throwable $e) {
            error_log('[myamanah-toyyibpay-fee] ' . $e->getMessage());
            $rollbackRegistration();
            return [500, ['error' => 'Rekod yuran tidak dapat disimpan. Sila cuba lagi.']];
        }
    }

    $projectRow = db()->query(
        'SELECT smtp_host, smtp_port, smtp_email, smtp_passw, owner_email, owner_web
         FROM project ORDER BY id LIMIT 1'
    )->fetch();
    if ($projectRow && defined('MYAMANAH_APP_ENV') && MYAMANAH_APP_ENV === 'live') {
        $ownerWeb = trim((string) ($projectRow['owner_web'] ?? ''));
        if ($ownerWeb !== '') {
            $baseUrl = preg_match('#^https?://#i', $ownerWeb) ? rtrim($ownerWeb, '/') : 'https://' . rtrim($ownerWeb, '/');
        } else {
            $baseUrl = 'https://' . (string) ($_SERVER['HTTP_HOST'] ?? 'myamanah.my');
        }
        $token = confirm_token($newId, $lokalitiId);
        $confirmUrl = $baseUrl . '/konfirmasi?token=' . rawurlencode($token);
        $feeLine = $fee['name'] . ' (RM' . number_format($onlinePayment ? $feeTotal : (float) $fee['rm'], 2) . ')';
        $mailAddress = $addressInput !== '' ? $addressInput : ($cawanganAddress !== '' ? $cawanganAddress : $locality);
        $safe = static fn(string $v): string => htmlspecialchars($v, ENT_QUOTES, 'UTF-8');

        $mailBody = "Salam sejahtera, {$name}.\r\n\r\n"
            . "Permohonan pendaftaran ahli Parti Amanah Negara telah diterima.\r\n\r\n"
            . "No. rujukan : {$refNo}\r\n"
            . "Alamat      : {$mailAddress}\r\n"
            . "Pertubuhan  : {$locality}\r\n"
            . "Negeri      : {$state['name']}\r\n"
            . "Yuran       : {$feeLine}\r\n\r\n"
            . "Sila sahkan pendaftaran dan tetapkan kata laluan anda di pautan berikut:\r\n"
            . "{$confirmUrl}\r\n\r\n"
            . "Pautan ini sah selama 14 hari. Jika butang tidak berfungsi, salin dan tampal pautan di atas ke pelayar anda.\r\n\r\n"
            . "Permohonan akan disemak dalam tempoh 14 hari bekerja. "
            . "Sila semak inbox/spam untuk pengesahan pendaftaran.\r\n\r\n"
            . "Jika anda tidak membuat permohonan ini, sila abaikan e-mel ini.\r\n\r\n"
            . "MYAMANAH";

        $mailHtml = '<div style="background:#f6f7fa;padding:28px 12px;font-family:Arial,Helvetica,sans-serif;color:#0d1526;">'
            . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:600px;margin:0 auto;background:#ffffff;border-radius:16px;overflow:hidden;border:1px solid #e9ecf2;">'
            . '<tr><td style="background:#f7921f;padding:22px 28px;color:#ffffff;">'
            . '<div style="font-size:12px;letter-spacing:2px;text-transform:uppercase;opacity:.9;">Pengesahan Pendaftaran Ahli</div>'
            . '<div style="font-size:24px;font-weight:700;margin-top:4px;">MYAMANAH</div>'
            . '</td></tr>'
            . '<tr><td style="padding:28px;">'
            . '<p style="margin:0 0 12px;font-size:15px;">Salam sejahtera, <strong>' . $safe($name) . '</strong>.</p>'
            . '<p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#344054;">Permohonan pendaftaran ahli Parti Amanah Negara telah diterima. '
            . 'Sila sahkan e-mel anda dan tetapkan kata laluan untuk log masuk.</p>'
            . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#fff9f2;border:1px solid #ffe3c2;border-radius:12px;font-size:13px;">'
            . '<tr><td style="padding:14px 16px;color:#667085;">No. rujukan</td><td style="padding:14px 16px;font-weight:700;">' . $safe($refNo) . '</td></tr>'
            . '<tr><td style="padding:0 16px 8px;color:#667085;">Pertubuhan</td><td style="padding:0 16px 8px;">' . $safe($locality) . '</td></tr>'
            . '<tr><td style="padding:0 16px 8px;color:#667085;">Negeri</td><td style="padding:0 16px 8px;">' . $safe((string) $state['name']) . '</td></tr>'
            . '<tr><td style="padding:0 16px 8px;color:#667085;">Yuran</td><td style="padding:0 16px 8px;">' . $safe($feeLine) . '</td></tr>'
            . '<tr><td style="padding:0 16px 14px;color:#667085;">Alamat</td><td style="padding:0 16px 14px;">' . $safe($addressInput) . '</td></tr>'
            . '</table>'
            . '<div style="text-align:center;margin:24px 0 10px;">'
            . '<a href="' . $safe($confirmUrl) . '" style="display:inline-block;background:#f7921f;color:#ffffff;text-decoration:none;font-weight:700;font-size:14px;padding:14px 28px;border-radius:10px;">Sahkan Pendaftaran</a>'
            . '</div>'
            . '<p style="margin:0 0 6px;font-size:12px;color:#667085;text-align:center;">Jika butang tidak berfungsi, salin pautan alternatif ini:</p>'
            . '<div style="background:#f6f7fa;border:1px dashed #d0d5dd;border-radius:8px;padding:10px 12px;font-size:12px;color:#344054;word-break:break-all;">' . $safe($confirmUrl) . '</div>'
            . '<p style="margin:18px 0 0;font-size:12px;line-height:1.6;color:#667085;">Pautan ini sah selama 14 hari. '
            . 'Permohonan akan disemak dalam tempoh 14 hari bekerja. Jika anda tidak membuat permohonan ini, sila abaikan e-mel ini.</p>'
            . '</td></tr>'
            . '<tr><td style="background:#f6f7fa;padding:16px 28px;font-size:11px;color:#98a2b3;">E-mel ini dijana secara automatik oleh MYAMANAH.</td></tr>'
            . '</table></div>';

        require_once __DIR__ . '/mailer.php';
        try {
            smtp_send_mail(
                [
                    'host' => (string) ($projectRow['smtp_host'] ?? ''),
                    'port' => (int) ($projectRow['smtp_port'] ?? 0),
                    'user' => (string) ($projectRow['smtp_email'] ?? ''),
                    'pass' => (string) ($projectRow['smtp_passw'] ?? ''),
                ],
                $email,
                'Pengesahan Pendaftaran Ahli MYAMANAH',
                $mailBody,
                (string) ($projectRow['owner_email'] ?? ''),
                $mailHtml
            );
        } catch (Throwable $mailError) {
            error_log('[myamanah-register-mail] ' . $mailError->getMessage());
        }
    }

    $result = ['ref_no' => $refNo, 'user' => user_by_id($newId)];
    if ($onlinePayment && $billCode !== '') {
        $result['bill_code'] = $billCode;
        $result['payment_url'] = 'https://toyyibpay.com/' . rawurlencode($billCode);
        $result['fee_total'] = $feeTotal;
    }
    return [201, $result];
}

function log_action(string $table, int $tableId, string $action, int $userId): void
{
    try {
        db()->prepare('INSERT INTO action (table_name, table_id, action, reg_date, reg_user) VALUES (?, ?, ?, NOW(), ?)')
            ->execute([$table, $tableId, $action, $userId]);
    } catch (Throwable $e) {
        error_log('[myamanah-action] ' . $e->getMessage());
    }
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
$path = preg_replace('#^/api(/v1)?#', '', $path);
$path = '/' . trim($path, '/');
$segments = array_values(array_filter(explode('/', $path), fn($s) => $s !== ''));

$isPublicRoute = route_allows_public($method, $path, $segments);
$requestToken = auth_context_token();
if ($isPublicRoute) {
    if ($requestToken !== '') {
        $stored = auth_session_touch($requestToken);
        if ($stored !== null) {
            $sessionUser = user_by_id((int) ($stored['user'] ?? 0));
            if ($sessionUser !== null && $sessionUser['status'] === 'ACTIVE'
                && ((string) $sessionUser['type'] === 'ADMIN' || project_live())) {
                $GLOBALS['auth_token'] = $requestToken;
                $GLOBALS['auth_session'] = $stored;
                $GLOBALS['auth_user'] = $sessionUser;
            }
        }
    }
} else {
    if ($requestToken === '') {
        fail('Sesi log masuk diperlukan.', 401);
    }
    $stored = auth_session_touch($requestToken);
    if ($stored === null) {
        fail('Sesi log masuk telah tamat. Sila log masuk semula.', 401);
    }
    $sessionUser = user_by_id((int) ($stored['user'] ?? 0));
    if ($sessionUser === null) {
        auth_session_forget($requestToken);
        fail('Akaun tidak ditemui.', 404);
    }
    if ($sessionUser['status'] !== 'ACTIVE') {
        auth_session_forget($requestToken);
        fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
    }
    if ((string) $sessionUser['type'] !== 'ADMIN' && !project_live()) {
        auth_session_forget($requestToken);
        fail(project_maintenance_error(), 403);
    }
    $GLOBALS['auth_token'] = $requestToken;
    $GLOBALS['auth_session'] = $stored;
    $GLOBALS['auth_user'] = $sessionUser;

    $targetScopedRead = $method === 'GET' && in_array($path, [
        '/face-photo', '/profile/lokaliti', '/profile/ivoter', '/user_fees', '/complaints',
        '/activities', '/activity', '/lokaliti',
    ], true);
    $suppliedUser = isset($_GET['user']) && is_numeric($_GET['user']) ? (int) $_GET['user'] : 0;
    if ($method === 'POST') {
        $requestBody = body();
        if (isset($requestBody['user']) && is_numeric($requestBody['user'])) {
            $suppliedUser = (int) $requestBody['user'];
        }
    }
    if ($suppliedUser > 0 && $suppliedUser !== (int) $sessionUser['id'] && !$targetScopedRead) {
        fail('Sesi tidak sepadan dengan pengguna permintaan.', 403);
    }
}

try {
    if ($method === 'GET' && ($path === '/' || $path === '/health')) {
        db()->query('SELECT 1');
        respond(['ok' => true, 'db' => true, 'time' => date('c')]);
    }

    if ($method === 'POST' && $path === '/login') {
        $data = body();
        $email = trim((string) ($data['email'] ?? ''));
        $password = (string) ($data['password'] ?? '');
        if ($email === '' || $password === '') {
            fail('E-mel dan kata laluan diperlukan.', 422);
        }
        $loginKey = 'login:' . client_ip() . ':' . strtolower($email);
        throttle_check($loginKey, 8, 600);
        throttle_check('login-ip:' . client_ip(), 60, 600);
        $stmt = db()->prepare('SELECT id, passw FROM user WHERE LOWER(email) = LOWER(?) LIMIT 1');
        $stmt->execute([$email]);
        $found = $stmt->fetch();
        $verified = false;
        if ($found) {
            $stored = (string) $found['passw'];
            if (password_verify($password, $stored)) {
                $verified = true;
            } elseif (hash_equals($stored, $password)) {
                // Plaintext legacy row: upgrade to bcrypt on first successful login.
                db()->prepare('UPDATE user SET passw = ? WHERE id = ?')
                    ->execute([password_hash($password, PASSWORD_DEFAULT), (int) $found['id']]);
                $verified = true;
            }
        }
        if (!$verified) {
            throttle_hit($loginKey, 600);
            throttle_hit('login-ip:' . client_ip(), 600);
            fail('E-mel atau kata laluan tidak sah.', 401);
        }
        throttle_clear($loginKey);
        $user = user_by_id((int) $found['id']);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if ($user['status'] !== 'ACTIVE') {
            fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
        }
        if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
            fail(project_maintenance_error(), 403);
        }
        if (firebase_enabled()) {
            firebase_password_login($user, $email, $password);
        }
        log_action('user', (int) $user['id'], 'LOGIN', (int) $user['id']);
        respond(login_payload($user));
    }

    if ($method === 'GET' && $path === '/firebase/config') {
        respond(firebase_public_config());
    }

    if ($method === 'POST' && $path === '/firebase-login') {
        $data = body();
        $idToken = trim((string) ($data['id_token'] ?? ''));
        if ($idToken === '') {
            fail('Token Firebase diperlukan.', 422);
        }
        firebase_complete_login($idToken);
    }

    if ($method === 'POST' && $path === '/firebase/phone-otp/send') {
        firebase_phone_otp_send(body());
    }

    if ($method === 'POST' && $path === '/firebase/phone-otp/verify') {
        firebase_phone_otp_verify(body());
    }

    if ($method === 'POST' && $path === '/firebase/phone-otp/login/send') {
        firebase_phone_otp_login_send(body());
    }

    if ($method === 'POST' && $path === '/firebase/phone-otp/login/verify') {
        firebase_phone_otp_login_verify(body());
    }

    if ($method === 'GET' && $path === '/google/status') {
        $clientId = trim((string) (google_config()['client_id'] ?? ''));
        respond(['enabled' => $clientId !== '', 'client_id' => $clientId]);
    }

    if ($method === 'POST' && $path === '/google-login') {
        $data = body();
        $credential = trim((string) ($data['credential'] ?? ''));
        if ($credential === '') {
            fail('Pengesahan akaun Google diperlukan. Sila guna pemilih akaun Google.', 422);
        }
        throttle_check('glogin-ip:' . client_ip(), 40, 600);
        $claims = google_verify_id_token($credential);
        if ($claims === null) {
            throttle_hit('glogin-ip:' . client_ip(), 600);
            fail('Pengesahan akaun Google tidak sah atau telah tamat tempoh.', 401);
        }
        if (firebase_enabled()) {
            $fbRes = firebase_http_post('accounts:signInWithIdp', [
                'postBody' => 'id_token=' . rawurlencode($credential) . '&providerId=google.com',
                'requestUri' => 'http://localhost',
                'returnIdToken' => true,
                'returnSecureToken' => true,
            ]);
            if ($fbRes['status'] === 200 && !empty($fbRes['json']['idToken'])) {
                firebase_complete_login((string) $fbRes['json']['idToken']);
            }
            if ($fbRes['status'] === 0) {
                fail('Perkhidmatan Firebase tidak dapat dihubungi. Sila cuba lagi.', 502);
            }
            fail('Pengesahan Firebase Google gagal. Sila cuba lagi.', 401);
        }
        $email = strtolower(trim((string) ($claims['email'] ?? '')));
        $stmt = db()->prepare('SELECT id FROM user WHERE LOWER(email) = LOWER(?) LIMIT 1');
        $stmt->execute([$email]);
        $foundId = (int) ($stmt->fetchColumn() ?: 0);
        if ($foundId <= 0) {
            fail('Tiada akaun MYAMANAH didaftarkan dengan akaun Google ini.', 404);
        }
        $user = user_by_id($foundId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if ($user['status'] !== 'ACTIVE') {
            fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
        }
        if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
            fail(project_maintenance_error(), 403);
        }
        log_action('user', (int) $user['id'], 'LOGIN', (int) $user['id']);
        respond(login_payload($user));
    }

    if ($method === 'GET' && $path === '/session') {
        $token = trim((string) ($_GET['token'] ?? ''));
        $stored = auth_session_touch($token);
        if ($stored === null) {
            fail('Sesi log masuk telah tamat. Sila log masuk semula.', 401);
        }
        $user = user_by_id((int) ($stored['user'] ?? 0));
        if ($user === null) {
            auth_session_forget($token);
            fail('Akaun tidak ditemui.', 404);
        }
        if ($user['status'] !== 'ACTIVE') {
            auth_session_forget($token);
            fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
        }
        if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
            auth_session_forget($token);
            fail(project_maintenance_error(), 403);
        }
        respond(login_payload($user, $token));
    }

    if ($method === 'GET' && $path === '/session/check') {
        $token = trim((string) ($_GET['token'] ?? ''));
        $stored = auth_session_touch($token);
        if ($stored === null) {
            fail('Sesi log masuk telah tamat. Sila log masuk semula.', 401);
        }
        $user = user_by_id((int) ($stored['user'] ?? 0));
        if ($user === null) {
            auth_session_forget($token);
            fail('Akaun tidak ditemui.', 404);
        }
        if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
            auth_session_forget($token);
            fail(project_maintenance_error(), 403);
        }
        respond(['ok' => true]);
    }

    if ($method === 'POST' && $path === '/logout') {
        $data = body();
        $token = trim((string) ($data['session'] ?? ''));
        $stored = auth_session_touch($token);
        auth_session_forget($token);
        $logoutUser = (int) ($stored['user'] ?? 0);
        if ($logoutUser > 0) {
            log_action('user', $logoutUser, 'LOGOUT', $logoutUser);
        }
        respond(['ok' => true]);
    }

    if ($method === 'GET' && $path === '/activity/public') {
        $ref = trim((string) ($_GET['ref'] ?? ''));
        if ($ref === '' || mb_strlen($ref) > 64) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        $stmt = db()->prepare(
            activity_select() . " WHERE a.ref_no = ? AND a.status <> 'DELETED' ORDER BY a.id DESC LIMIT 1"
        );
        $stmt->execute([$ref]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        respond(['activity' => activity_payload($row, null)]);
    }

    if ($method === 'GET' && $path === '/activities/public') {
        if (!activity_type_supported() || !activity_type_column('type')) {
            respond(['activities' => []]);
        }
        $nationalId = (int) db()->query(
            "SELECT id FROM lokaliti WHERE type = 1 ORDER BY id ASC LIMIT 1"
        )->fetchColumn();
        if ($nationalId <= 0) {
            respond(['activities' => []]);
        }
        $stmt = db()->prepare(
            activity_select() . " WHERE a.status <> 'DELETED'
                AND at.type = 'AKTIVITI'
                AND a.locality = ?
                ORDER BY a.date_start DESC, a.id DESC LIMIT 2"
        );
        $stmt->execute([$nationalId]);
        $rows = [];
        foreach ($stmt->fetchAll() as $row) {
            $rows[] = activity_payload($row, null);
        }
        respond(['activities' => $rows]);
    }

    if ($method === 'GET' && $path === '/activities') {
        $requestedUser = (int) ($_GET['user'] ?? 0);
        $auth = auth_user();
        if ($auth !== null && !auth_is_management()) {
            $requestedUser = (int) $auth['id'];
        }
        $user = $requestedUser > 0 ? user_by_id($requestedUser) : null;
        $scope = activity_scope_ids($user);
        if ($scope === []) {
            respond(['activities' => [], 'all' => false]);
        }
        $sql = activity_select() . " WHERE a.status <> 'DELETED'";
        $params = [];
        if ($scope !== null) {
            $sql .= ' AND a.locality IN (' . implode(',', array_fill(0, count($scope), '?')) . ')';
            $params = array_merge($params, $scope);
        }
        $start = trim((string) ($_GET['start'] ?? ''));
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $start)) {
            $sql .= ' AND a.date_end >= ?';
            $params[] = $start . ' 00:00:00';
        }
        $end = trim((string) ($_GET['end'] ?? ''));
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $end)) {
            $sql .= ' AND a.date_start <= ?';
            $params[] = $end . ' 23:59:59';
        }
        $status = trim((string) ($_GET['status'] ?? ''));
        if (in_array($status, ACTIVITY_STATUSES, true)) {
            $sql .= ' AND a.status = ?';
            $params[] = $status;
        }
        $type = trim((string) ($_GET['type'] ?? ''));
        if (ctype_digit($type) && (int) $type > 0) {
            $sql .= ' AND a.type = ?';
            $params[] = (int) $type;
        }
        $lokaliti = (int) ($_GET['lokaliti'] ?? 0);
        if ($lokaliti > 0) {
            $sql .= ' AND a.locality = ?';
            $params[] = $lokaliti;
        }
        $sql .= ' ORDER BY a.date_start ASC, a.id ASC LIMIT 500';
        $stmt = db()->prepare($sql);
        $stmt->execute($params);
        $rawRows = $stmt->fetchAll();
        $attendedIds = null;
        if ($user !== null) {
            $statusWhere = activity_hadir_status_supported() ? " AND status = 'HADIR'" : '';
            $attStmt = db()->prepare("SELECT activity FROM activity_hadir WHERE people = ?$statusWhere");
            $attStmt->execute([(int) $user['id']]);
            $attendedIds = [];
            foreach ($attStmt->fetchAll(PDO::FETCH_COLUMN) as $attendedActivityId) {
                $attendedIds[(int) $attendedActivityId] = true;
            }
        }
        $rows = [];
        foreach ($rawRows as $row) {
            $rows[] = activity_payload($row, $user ? (int) $user['id'] : null, $attendedIds);
        }
        respond(['activities' => $rows, 'all' => $scope === null]);
    }

    if ($method === 'GET' && $path === '/activity') {
        $id = (int) ($_GET['id'] ?? 0);
        $stmt = db()->prepare(activity_select() . " WHERE a.id = ? AND a.status <> 'DELETED' LIMIT 1");
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        $requestedUser = (int) ($_GET['user'] ?? 0);
        $auth = auth_user();
        if ($auth !== null && !auth_is_management()) {
            $requestedUser = (int) $auth['id'];
        }
        $user = $requestedUser > 0 ? user_by_id($requestedUser) : null;
        $scope = activity_scope_ids($user);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        activity_sync_agenda((int) $row['id'], (int) $row['type']);
        $activity = activity_payload($row, $user ? (int) $user['id'] : null);
        $face = face_supported() ? 'u.face_registered_at' : 'NULL AS face_registered_at';
        $statusSelect = activity_hadir_status_supported()
            ? 'h.status, h.excuse,'
            : "'HADIR' AS status, NULL AS excuse,";
        $people = db()->prepare(
            "SELECT h.id AS hadir_id, u.id AS user_id, u.name, $face, $statusSelect
                    h.pay_method, h.pay_ref, DATE_FORMAT(h.date, '%Y-%m-%d %H:%i') AS date, h.fees_rm
             FROM activity_hadir h
             LEFT JOIN user u ON u.id = h.people
             WHERE h.activity = ?
             ORDER BY h.id DESC LIMIT 100"
        );
        $people->execute([$id]);
        $activity['attendees'] = array_map(static fn(array $p): array => [
            'id' => (int) ($p['hadir_id'] ?? 0),
            'user' => (int) ($p['user_id'] ?? 0),
            'name' => (string) ($p['name'] ?? 'Ahli'),
            'face_registered_at' => (string) ($p['face_registered_at'] ?? ''),
            'status' => (string) ($p['status'] ?? ''),
            'excuse' => (string) ($p['excuse'] ?? ''),
            'pay_method' => (string) ($p['pay_method'] ?? ''),
            'pay_ref' => (string) ($p['pay_ref'] ?? ''),
            'date' => (string) $p['date'],
            'fees' => (float) $p['fees_rm'],
        ], $people->fetchAll());
        $activity['agendas'] = activity_agendas_payload((int) $row['id'], (int) $row['type']);
        $activity['perwakilan'] = activity_meeting_reps_payload((int) $row['id']);
        $activity['perwakilan_enabled'] = activity_meeting_reps_supported();
        $activity['documents'] = activity_documents_payload((int) $row['id']);
        $activity['documents_enabled'] = attachment_supported();
        respond(['activity' => $activity]);
    }

    if ($method === 'POST' && $path === '/activity/save') {
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        $actor = user_by_id($userId);
        if ($actor === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        $isManager = in_array((string) $actor['type'], ACTIVITY_MANAGEMENT_TYPES, true);
        $id = (int) ($data['id'] ?? 0);
        if (!$isManager && $id > 0) {
            fail('Hanya pengurusan boleh mengubah aktiviti.', 403);
        }
        $name = trim((string) ($data['name'] ?? ''));
        $type = (int) ($data['type'] ?? 0);
        $status = $isManager ? trim((string) ($data['status'] ?? 'WAITING')) : 'WAITING';
        $locality = (int) ($data['locality'] ?? 0);
        $venue = trim((string) ($data['venue'] ?? ''));
        $gmap = trim((string) ($data['gmap'] ?? ''));
        $feesRaw = trim((string) ($data['fees'] ?? '0'));
        $photo = trim((string) ($data['photo'] ?? ''));
        if (!preg_match('/^act_[a-f0-9]{12}\.(jpg|png|webp)$/', $photo)) {
            $photo = '';
        }
        $dateStart = activity_normalize_dt((string) ($data['date_start'] ?? ''));
        $dateEnd = activity_normalize_dt((string) ($data['date_end'] ?? ''));

        $errors = [];
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama aktiviti.';
        }
        $typeOk = false;
        if ($type > 0) {
            if (activity_type_supported()) {
                $typeStmt = db()->prepare('SELECT id FROM activity_type WHERE id = ? LIMIT 1');
                $typeStmt->execute([$type]);
                $typeOk = (bool) $typeStmt->fetch();
            } else {
                $typeOk = true;
            }
        }
        if (!$typeOk) {
            $errors['type'] = 'Pilih jenis aktiviti.';
        }
        if (!in_array($status, ACTIVITY_STATUSES, true)) {
            $errors['status'] = 'Pilih status aktiviti.';
        }
        $lok = db()->prepare('SELECT id FROM lokaliti WHERE id = ? LIMIT 1');
        $lok->execute([$locality]);
        if (!$lok->fetch()) {
            $errors['locality'] = 'Pilih pertubuhan.';
        }
        if (!$isManager) {
            $scope = activity_scope_ids($actor);
            if ($scope !== null && !in_array($locality, $scope, true)) {
                $errors['locality'] = 'Pilih pertubuhan anda.';
            }
        }
        if ($dateStart === null) {
            $errors['date_start'] = 'Pilih tarikh mula.';
        }
        if ($dateEnd === null) {
            $errors['date_end'] = 'Pilih tarikh tamat.';
        }
        if ($dateStart !== null && $dateEnd !== null && strtotime($dateEnd) < strtotime($dateStart)) {
            $errors['date_end'] = 'Tarikh tamat mesti selepas tarikh mula.';
        }
        $applyCalmdown = $id <= 0;
        if ($id > 0) {
            $existingStmt = db()->prepare(
                "SELECT type, DATE_FORMAT(date_start, '%Y-%m-%d %H:%i') AS date_start
                 FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1"
            );
            $existingStmt->execute([$id]);
            $existingRow = $existingStmt->fetch();
            if ($existingRow) {
                $sameStart = $dateStart === null
                    || substr($dateStart, 0, 16) === (string) $existingRow['date_start'];
                $sameType = $type === (int) $existingRow['type'];
                $applyCalmdown = !$sameStart || !$sameType;
            }
        }
        if ($applyCalmdown && $dateStart !== null) {
            $calmDays = activity_type_day_calmdown($type) ?? 0;
            $minStart = (new DateTimeImmutable('today'))
                ->modify('+' . $calmDays . ' days')
                ->format('Y-m-d');
            if (substr($dateStart, 0, 10) < $minStart) {
                $errors['date_start'] = $calmDays > 0
                    ? "Tarikh mula mesti pada atau selepas $minStart ($calmDays hari selepas hari ini)."
                    : 'Tarikh mula tidak boleh sebelum hari ini.';
            }
        }
        if (!is_numeric($feesRaw) || (float) $feesRaw < 0) {
            $errors['fees'] = 'Masukkan yuran yang sah.';
        }
        if ($gmap !== '') {
            if (!preg_match('#^https?://#i', $gmap)) {
                if (preg_match('#^[a-z][a-z0-9+.-]*:#i', $gmap)) {
                    $errors['gmap'] = 'Pautan Google Maps mesti bermula dengan http:// atau https://.';
                } else {
                    $gmap = 'https://' . $gmap;
                }
            }
            if (!isset($errors['gmap']) && !filter_var($gmap, FILTER_VALIDATE_URL)) {
                $errors['gmap'] = 'Masukkan pautan Google Maps yang sah.';
            }
            if (!isset($errors['gmap']) && mb_strlen($gmap) > 1000) {
                $errors['gmap'] = 'Pautan Google Maps terlalu panjang.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat aktiviti.', 'errors' => $errors], 422);
        }
        $fees = number_format((float) $feesRaw, 2, '.', '');

        $wasEdit = $id > 0;
        $previousType = 0;
        $previousLocality = 0;
        $gmapSupported = activity_gmap_supported();
        if ($id > 0) {
            $exists = db()->prepare("SELECT id, type, locality FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1");
            $exists->execute([$id]);
            $existing = $exists->fetch();
            if (!$existing) {
                fail('Aktiviti tidak ditemui.', 404);
            }
            $previousType = (int) $existing['type'];
            $previousLocality = (int) $existing['locality'];
            $missingReps = activity_agenda_perwakilan_missing($id, $type);
            if ($missingReps !== null) {
                respond([
                    'error' => $missingReps,
                    'errors' => ['agenda_perwakilan' => $missingReps],
                ], 422);
            }
            if ($gmapSupported) {
                db()->prepare(
                    'UPDATE activity SET locality = ?, type = ?, status = ?, name = ?, date_start = ?,
                            date_end = ?, venue = ?, gmap = ?, fees = ?, photo = ? WHERE id = ?'
                )->execute([$locality, $type, $status, $name, $dateStart, $dateEnd, $venue, $gmap, $fees, $photo, $id]);
            } else {
                db()->prepare(
                    'UPDATE activity SET locality = ?, type = ?, status = ?, name = ?, date_start = ?,
                            date_end = ?, venue = ?, fees = ?, photo = ? WHERE id = ?'
                )->execute([$locality, $type, $status, $name, $dateStart, $dateEnd, $venue, $fees, $photo, $id]);
            }
        } else {
            if ($gmapSupported) {
                db()->prepare(
                    'INSERT INTO activity (locality, type, status, ref_no, name, date_start, date_end, venue, gmap, fees, photo, reg_user)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
                )->execute([$locality, $type, $status, activity_ref(), $name, $dateStart, $dateEnd, $venue, $gmap, $fees, $photo, $userId]);
            } else {
                db()->prepare(
                    'INSERT INTO activity (locality, type, status, ref_no, name, date_start, date_end, venue, fees, photo, reg_user)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
                )->execute([$locality, $type, $status, activity_ref(), $name, $dateStart, $dateEnd, $venue, $fees, $photo, $userId]);
            }
            $id = (int) db()->lastInsertId();
        }
        $localityChanged = $wasEdit && $previousLocality !== $locality;
        if ($localityChanged && activity_perwakilan_supported()) {
            $peopleCol = activity_perwakilan_people_column();
            $oldReps = db()->prepare(
                "SELECT DISTINCT ap.`$peopleCol`
                 FROM activity_perwakilan ap
                 JOIN activity_agenda aa ON aa.id = ap.activity_agenda
                 WHERE aa.activity = ?"
            );
            $oldReps->execute([$id]);
            $oldPeople = array_map('intval', $oldReps->fetchAll(PDO::FETCH_COLUMN));
            db()->prepare(
                'DELETE ap FROM activity_perwakilan ap
                 JOIN activity_agenda aa ON aa.id = ap.activity_agenda
                 WHERE aa.activity = ?'
            )->execute([$id]);
            if ($oldPeople && activity_hadir_status_supported()) {
                $removeMaybe = db()->prepare(
                    "DELETE FROM activity_hadir WHERE activity = ? AND people = ? AND status = 'MAYBE'"
                );
                foreach ($oldPeople as $oldPerson) {
                    $removeMaybe->execute([$id, $oldPerson]);
                }
            }
        }
        activity_sync_agenda($id, $type, $wasEdit && ($previousType !== $type || $localityChanged));
        log_action('activity', $id, $wasEdit ? 'EDIT' : 'ADD', $userId);
        $stmt = db()->prepare(activity_select() . ' WHERE a.id = ? LIMIT 1');
        $stmt->execute([$id]);
        $activity = activity_payload($stmt->fetch(), $userId);
        $activity['agendas'] = activity_agendas_payload($id, $type);
        respond(['activity' => $activity]);
    }

    if ($method === 'POST' && $path === '/activity/delete') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        if ($id <= 0) {
            fail('Aktiviti tidak sah.', 422);
        }
        $hadirWhere = activity_hadir_status_supported() ? " AND status = 'HADIR'" : '';
        $hadir = db()->prepare("SELECT COUNT(*) FROM activity_hadir WHERE activity = ?$hadirWhere");
        $hadir->execute([$id]);
        if ((int) $hadir->fetchColumn() > 0) {
            fail('Aktiviti tidak boleh dipadam kerana mempunyai rekod kehadiran.', 422);
        }
        if (activity_perwakilan_supported()) {
            $rep = db()->prepare(
                'SELECT COUNT(*) FROM activity_perwakilan ap
                 JOIN activity_agenda aa ON aa.id = ap.activity_agenda
                 WHERE aa.activity = ?'
            );
            $rep->execute([$id]);
            if ((int) $rep->fetchColumn() > 0) {
                fail('Aktiviti tidak boleh dipadam kerana mempunyai rekod perwakilan.', 422);
            }
        }
        $docFiles = [];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            if (attachment_supported()) {
                $docs = $pdo->prepare(
                    "SELECT file FROM attachment WHERE table_name = 'activity' AND table_id = ?"
                );
                $docs->execute([$id]);
                $docFiles = $docs->fetchAll(PDO::FETCH_COLUMN);
                $pdo->prepare(
                    "DELETE FROM attachment WHERE table_name = 'activity' AND table_id = ?"
                )->execute([$id]);
            }
            if (activity_hadir_status_supported()) {
                $pdo->prepare("DELETE FROM activity_hadir WHERE activity = ? AND status = 'MAYBE'")->execute([$id]);
            }
            $pdo->prepare("UPDATE activity SET status = 'DELETED' WHERE id = ?")->execute([$id]);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
        foreach ($docFiles as $docFile) {
            $docFile = (string) $docFile;
            if (preg_match('/^doc_[a-f0-9]{12}\.[a-z0-9]{1,8}$/', $docFile)) {
                @unlink(__DIR__ . '/uploads/activity_doc/' . $docFile);
            }
        }
        log_action('activity', $id, 'DELETE', (int) $actor['id']);
        respond(['ok' => true]);
    }

    if ($method === 'POST' && $path === '/activity/attend') {
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        $activityId = (int) ($data['activity'] ?? 0);
        $user = user_by_id($userId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if ($user['status'] !== 'ACTIVE') {
            fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
        }
        $stmt = db()->prepare("SELECT id, locality FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1");
        $stmt->execute([$activityId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($user);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        $statusPick = activity_hadir_status_supported() ? ', status' : '';
        $exists = db()->prepare("SELECT id$statusPick FROM activity_hadir WHERE activity = ? AND people = ? LIMIT 1");
        $exists->execute([$activityId, $userId]);
        $existing = $exists->fetch();
        $already = (bool) $existing && (!activity_hadir_status_supported() || (string) ($existing['status'] ?? '') === 'HADIR');
        if ($existing) {
            if (!$already && activity_hadir_status_supported()) {
                db()->prepare("UPDATE activity_hadir SET status = 'HADIR', excuse = NULL WHERE id = ?")
                    ->execute([(int) $existing['id']]);
                log_action('activity_hadir', (int) $existing['id'], 'EDIT', $userId);
            }
        } elseif (activity_hadir_status_supported()) {
            db()->prepare(
                "INSERT INTO activity_hadir (activity, people, status, fees_rm, pay_ref, pay_method, reg_user)
                 VALUES (?, ?, 'HADIR', 0.00, '', '', ?)"
            )->execute([$activityId, $userId, $userId]);
            log_action('activity_hadir', (int) db()->lastInsertId(), 'ADD', $userId);
        } else {
            db()->prepare(
                "INSERT INTO activity_hadir (activity, people, fees_rm, pay_ref, pay_method, reg_user)
                 VALUES (?, ?, 0.00, ?, '', ?)"
            )->execute([$activityId, $userId, '', $userId]);
            log_action('activity_hadir', (int) db()->lastInsertId(), 'ADD', $userId);
        }
        respond([
            'ok' => true,
            'attended' => true,
            'already' => $already,
            'hadir' => activity_hadir_count($activityId),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/attendance/record') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $activityId = (int) ($data['activity'] ?? 0);
        $peopleId = (int) ($data['people'] ?? 0);
        $method = activity_pay_method_code((string) ($data['method'] ?? ''));
        $amountRaw = trim((string) ($data['amount'] ?? ''));

        $stmt = db()->prepare("SELECT id, locality FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1");
        $stmt->execute([$activityId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        $person = user_by_id($peopleId);
        if ($person === null) {
            fail('Ahli tidak ditemui.', 422);
        }
        if ($person['status'] !== 'ACTIVE') {
            fail('Kehadiran hanya boleh direkod untuk ahli aktif.', 422);
        }
        $errors = [];
        if (!in_array($method, ACTIVITY_PAY_METHODS, true)) {
            $errors['method'] = 'Pilih kaedah bayaran.';
        }
        if (!is_numeric($amountRaw) || (float) $amountRaw < 0) {
            $errors['amount'] = 'Masukkan jumlah yang sah.';
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat kehadiran.', 'errors' => $errors], 422);
        }
        $statusPick = activity_hadir_status_supported() ? ', status' : '';
        $exists = db()->prepare("SELECT id$statusPick FROM activity_hadir WHERE activity = ? AND people = ? LIMIT 1");
        $exists->execute([$activityId, $peopleId]);
        $existing = $exists->fetch();
        $amount = number_format((float) $amountRaw, 2, '.', '');
        if ($existing) {
            if (activity_hadir_status_supported() && (string) ($existing['status'] ?? '') !== 'HADIR') {
                db()->prepare(
                    "UPDATE activity_hadir
                     SET status = 'HADIR', excuse = NULL, fees_rm = ?, pay_ref = '', pay_method = ?, reg_user = ?
                     WHERE id = ?"
                )->execute([$amount, $method, (int) $actor['id'], (int) $existing['id']]);
                log_action('activity_hadir', (int) $existing['id'], 'EDIT', (int) $actor['id']);
            } else {
                fail('Ahli ini telah direkod hadir untuk aktiviti ini.', 422);
            }
        } elseif (activity_hadir_status_supported()) {
            db()->prepare(
                "INSERT INTO activity_hadir (activity, people, status, fees_rm, pay_ref, pay_method, reg_user)
                 VALUES (?, ?, 'HADIR', ?, '', ?, ?)"
            )->execute([$activityId, $peopleId, $amount, $method, (int) $actor['id']]);
            log_action('activity_hadir', (int) db()->lastInsertId(), 'ADD', (int) $actor['id']);
        } else {
            db()->prepare(
                'INSERT INTO activity_hadir (activity, people, fees_rm, pay_ref, pay_method, reg_user)
                 VALUES (?, ?, ?, ?, ?, ?)'
            )->execute([$activityId, $peopleId, $amount, '', $method, (int) $actor['id']]);
            log_action('activity_hadir', (int) db()->lastInsertId(), 'ADD', (int) $actor['id']);
        }
        respond(['ok' => true, 'hadir' => activity_hadir_count($activityId)]);
    }

    if ($method === 'POST' && $path === '/activity/attendance/status') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        if (!activity_hadir_status_supported()) {
            fail('Status kehadiran tidak disokong.', 422);
        }
        $activityId = (int) ($data['activity'] ?? 0);
        $hadirId = (int) ($data['id'] ?? 0);
        $status = strtoupper(trim((string) ($data['status'] ?? '')));
        $excuse = trim((string) ($data['excuse'] ?? ''));
        if (mb_strlen($excuse) > 500) {
            $excuse = mb_substr($excuse, 0, 500);
        }
        $errors = [];
        if (!in_array($status, ACTIVITY_ATTEND_STATUSES, true)) {
            $errors['status'] = 'Pilih status kehadiran.';
        }
        $stmt = db()->prepare(
            "SELECT h.id FROM activity_hadir h
             JOIN activity a ON a.id = h.activity
             WHERE h.id = ? AND h.activity = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$hadirId, $activityId]);
        if (!$stmt->fetch()) {
            fail('Rekod kehadiran tidak ditemui.', 404);
        }
        $actStmt = db()->prepare("SELECT locality FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1");
        $actStmt->execute([$activityId]);
        $locality = (int) ($actStmt->fetchColumn() ?: 0);
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array($locality, $scope, true)) {
            fail('Rekod kehadiran tidak ditemui.', 404);
        }
        if ($errors) {
            respond(['error' => 'Sila semak status kehadiran.', 'errors' => $errors], 422);
        }
        db()->prepare('UPDATE activity_hadir SET status = ?, excuse = ? WHERE id = ?')
            ->execute([$status, $excuse === '' ? null : $excuse, $hadirId]);
        log_action('activity_hadir', $hadirId, 'EDIT', (int) $actor['id']);
        respond(['ok' => true, 'hadir' => activity_hadir_count($activityId)]);
    }

    if ($method === 'POST' && $path === '/activity/agenda/save') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        if (!activity_agenda_supported()) {
            fail('Agenda tidak disokong.', 422);
        }
        $agendaId = (int) ($data['id'] ?? 0);
        $stmt = db()->prepare(
            "SELECT aa.id, aa.activity, aa.agenda, a.locality, a.type, ag.wajib_cadang_sokong
             FROM activity_agenda aa
             JOIN agenda ag ON ag.id = aa.agenda
             JOIN activity a ON a.id = aa.activity
             WHERE aa.id = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$agendaId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Agenda tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Agenda tidak ditemui.', 404);
        }
        $result = trim((string) ($data['result'] ?? ''));
        if (mb_strlen($result) > 5000) {
            $result = mb_substr($result, 0, 5000);
        }
        $pencadang = max(0, (int) ($data['pencadang'] ?? 0));
        $penyokong = max(0, (int) ($data['penyokong'] ?? 0));
        $errors = [];
        foreach (['pencadang' => $pencadang, 'penyokong' => $penyokong] as $field => $personId) {
            if ($personId <= 0) {
                continue;
            }
            $person = user_by_id($personId);
            if ($person === null || (string) $person['status'] !== 'ACTIVE') {
                $errors[$field] = 'Pilih ahli aktif.';
            }
        }
        if (strtoupper((string) $row['wajib_cadang_sokong']) === 'YES') {
            if ($pencadang <= 0) {
                $errors['pencadang'] = 'Pilih pencadang.';
            }
            if ($penyokong <= 0) {
                $errors['penyokong'] = 'Pilih penyokong.';
            }
            if ($pencadang > 0 && $pencadang === $penyokong) {
                $errors['penyokong'] = 'Pencadang dan penyokong mesti berlainan.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat agenda.', 'errors' => $errors], 422);
        }
        db()->prepare('UPDATE activity_agenda SET result = ?, pencadang = ?, penyokong = ? WHERE id = ?')
            ->execute([$result, $pencadang, $penyokong, $agendaId]);
        log_action('activity_agenda', $agendaId, 'EDIT', (int) $actor['id']);
        respond([
            'ok' => true,
            'agendas' => activity_agendas_payload((int) $row['activity'], (int) $row['type']),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/perwakilan/add') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        if (!activity_perwakilan_supported()) {
            fail('Perwakilan tidak disokong.', 422);
        }
        $agendaId = (int) ($data['agenda'] ?? 0);
        $peopleId = (int) ($data['people'] ?? 0);
        $wajibExpr = activity_table_column('agenda', 'wajib_perwakilan')
            ? 'ag.wajib_perwakilan'
            : 'NULL AS wajib_perwakilan';
        $stmt = db()->prepare(
            "SELECT aa.id, aa.activity, a.locality, a.type, $wajibExpr
             FROM activity_agenda aa
             JOIN agenda ag ON ag.id = aa.agenda
             JOIN activity a ON a.id = aa.activity
             WHERE aa.id = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$agendaId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Agenda tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Agenda tidak ditemui.', 404);
        }
        $qty = activity_agenda_wajib_perwakilan($row['wajib_perwakilan'] ?? null);
        if ($qty === null) {
            fail('Agenda ini tidak memerlukan perwakilan.', 422);
        }
        if (activity_type_group((int) $row['type']) !== 'MESYUARAT') {
            fail('Perwakilan hanya untuk mesyuarat.', 422);
        }
        $person = user_by_id($peopleId);
        if ($person === null) {
            fail('Ahli tidak ditemui.', 422);
        }
        if ((string) $person['status'] !== 'ACTIVE') {
            fail('Perwakilan mesti ahli yang aktif.', 422);
        }
        $member = db()->prepare(
            'SELECT 1 FROM lokaliti_people lp
             WHERE lp.lokaliti = ? AND lp.user = ? AND ' . membership_current_sql('lp') . ' LIMIT 1'
        );
        $member->execute([(int) $row['locality'], $peopleId]);
        if (!$member->fetchColumn()) {
            fail('Pilih ahli pertubuhan ini.', 422);
        }
        $peopleCol = activity_perwakilan_people_column();
        $dup = db()->prepare(
            "SELECT id FROM activity_perwakilan WHERE activity_agenda = ? AND `$peopleCol` = ? LIMIT 1"
        );
        $dup->execute([$agendaId, $peopleId]);
        if ($dup->fetch()) {
            fail('Ahli ini telah dipilih sebagai perwakilan untuk agenda ini.', 422);
        }
        $count = db()->prepare('SELECT COUNT(*) FROM activity_perwakilan WHERE activity_agenda = ?');
        $count->execute([$agendaId]);
        if ((int) $count->fetchColumn() >= $qty) {
            fail("Kuota perwakilan ($qty orang) telah penuh.", 422);
        }
        $lokaliti = (int) $row['locality'];
        $activityId = (int) $row['activity'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $repId = activity_perwakilan_insert($agendaId, $lokaliti, $peopleId, (int) $actor['id']);
            log_action('activity_perwakilan', $repId, 'ADD', (int) $actor['id']);
            activity_hadir_add_maybe($activityId, $peopleId, (int) $actor['id']);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
        respond([
            'ok' => true,
            'agendas' => activity_agendas_payload($activityId, (int) $row['type']),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/agenda/perwakilan/save') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        if (!activity_perwakilan_supported()) {
            fail('Perwakilan tidak disokong.', 422);
        }
        $agendaId = (int) ($data['agenda'] ?? 0);
        $wajibExpr = activity_table_column('agenda', 'wajib_perwakilan')
            ? 'ag.wajib_perwakilan'
            : 'NULL AS wajib_perwakilan';
        $stmt = db()->prepare(
            "SELECT aa.id, aa.activity, a.locality, a.type, $wajibExpr
             FROM activity_agenda aa
             JOIN agenda ag ON ag.id = aa.agenda
             JOIN activity a ON a.id = aa.activity
             WHERE aa.id = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$agendaId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Agenda tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Agenda tidak ditemui.', 404);
        }
        $qty = activity_agenda_wajib_perwakilan($row['wajib_perwakilan'] ?? null);
        if ($qty === null) {
            fail('Agenda ini tidak memerlukan perwakilan.', 422);
        }
        if (activity_type_group((int) $row['type']) !== 'MESYUARAT') {
            fail('Perwakilan hanya untuk mesyuarat.', 422);
        }
        $rawPeople = $data['people'] ?? [];
        if (!is_array($rawPeople)) {
            $rawPeople = [$rawPeople];
        }
        $ids = [];
        foreach ($rawPeople as $value) {
            $pid = (int) $value;
            if ($pid > 0) {
                $ids[$pid] = true;
            }
        }
        $peopleIds = array_keys($ids);
        if (count($peopleIds) !== $qty) {
            $message = "Pilih tepat $qty ahli sebagai perwakilan.";
            respond(['error' => $message, 'errors' => ['people' => $message]], 422);
        }
        $member = db()->prepare(
            'SELECT 1 FROM lokaliti_people lp
             WHERE lp.lokaliti = ? AND lp.user = ? AND ' . membership_current_sql('lp') . ' LIMIT 1'
        );
        foreach ($peopleIds as $peopleId) {
            $person = user_by_id((int) $peopleId);
            if ($person === null || (string) $person['status'] !== 'ACTIVE') {
                $message = 'Pilih ahli aktif sebagai perwakilan.';
                respond(['error' => $message, 'errors' => ['people' => $message]], 422);
            }
            $member->execute([(int) $row['locality'], (int) $peopleId]);
            if (!$member->fetchColumn()) {
                $message = 'Perwakilan mesti ahli pertubuhan ini.';
                respond(['error' => $message, 'errors' => ['people' => $message]], 422);
            }
        }
        $activityId = (int) $row['activity'];
        $lokaliti = (int) $row['locality'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare('DELETE FROM activity_perwakilan WHERE activity_agenda = ?')
                ->execute([$agendaId]);
            foreach ($peopleIds as $peopleId) {
                $repId = activity_perwakilan_insert($agendaId, $lokaliti, (int) $peopleId, (int) $actor['id']);
                log_action('activity_perwakilan', $repId, 'ADD', (int) $actor['id']);
                activity_hadir_add_maybe($activityId, (int) $peopleId, (int) $actor['id']);
            }
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
        respond([
            'ok' => true,
            'agendas' => activity_agendas_payload($activityId, (int) $row['type']),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/perwakilan/delete') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        if (!activity_perwakilan_supported()) {
            fail('Perwakilan tidak disokong.', 422);
        }
        $id = (int) ($data['id'] ?? 0);
        $stmt = db()->prepare(
            "SELECT ap.id, aa.activity, a.locality, a.type
             FROM activity_perwakilan ap
             JOIN activity_agenda aa ON aa.id = ap.activity_agenda
             JOIN activity a ON a.id = aa.activity
             WHERE ap.id = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Rekod perwakilan tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Rekod perwakilan tidak ditemui.', 404);
        }
        db()->prepare('DELETE FROM activity_perwakilan WHERE id = ?')->execute([$id]);
        log_action('activity_perwakilan', $id, 'DELETE', (int) $actor['id']);
        respond([
            'ok' => true,
            'agendas' => activity_agendas_payload((int) $row['activity'], (int) $row['type']),
        ]);
    }

    if ($method === 'GET' && $path === '/activity/agenda/templates') {
        $viewer = auth_user();
        $typeId = (int) ($_GET['type'] ?? 0);
        $localityId = (int) ($_GET['locality'] ?? 0);
        if ($localityId > 0) {
            $lok = db()->prepare('SELECT id FROM lokaliti WHERE id = ? LIMIT 1');
            $lok->execute([$localityId]);
            if (!$lok->fetchColumn()) {
                fail('Pertubuhan tidak ditemui.', 422);
            }
            $scope = activity_scope_ids($viewer);
            if ($scope !== null && !in_array($localityId, $scope, true)) {
                fail('Pertubuhan tidak ditemui.', 404);
            }
        }
        respond([
            'agendas' => activity_agenda_templates_payload($typeId, $localityId),
        ]);
    }

    if ($method === 'GET' && $path === '/activity/meeting/perwakilan/candidates') {
        $viewer = auth_user();
        if (!activity_meeting_reps_supported()) {
            fail('Perwakilan tidak disokong.', 422);
        }
        $activityId = (int) ($_GET['activity'] ?? 0);
        $localityId = (int) ($_GET['locality'] ?? 0);
        if ($activityId > 0) {
            $stmt = db()->prepare(
                "SELECT id, locality, type FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1"
            );
            $stmt->execute([$activityId]);
            $row = $stmt->fetch();
            if (!$row) {
                fail('Aktiviti tidak ditemui.', 404);
            }
            if (activity_type_group((int) $row['type']) !== 'MESYUARAT') {
                fail('Perwakilan hanya untuk mesyuarat.', 422);
            }
            $localityId = (int) $row['locality'];
        } else {
            if ($localityId <= 0) {
                fail('Aktiviti tidak ditemui.', 404);
            }
            $lok = db()->prepare('SELECT id FROM lokaliti WHERE id = ? LIMIT 1');
            $lok->execute([$localityId]);
            if (!$lok->fetchColumn()) {
                fail('Pertubuhan tidak ditemui.', 422);
            }
        }
        $scope = activity_scope_ids($viewer);
        if ($scope !== null && !in_array($localityId, $scope, true)) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        respond([
            'candidates' => activity_meeting_candidates_payload(
                $activityId,
                $localityId,
                (string) ($_GET['q'] ?? ''),
                strtolower(trim((string) ($_GET['for'] ?? ''))) !== 'agenda'
            ),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/meeting/perwakilan/delete') {
        $data = body();
        $actor = auth_user();
        if (!activity_meeting_reps_supported()) {
            fail('Perwakilan tidak disokong.', 422);
        }
        $id = (int) ($data['id'] ?? 0);
        $peopleCol = activity_perwakilan_people_column();
        $stmt = db()->prepare(
            "SELECT ap.id, aa.activity, ap.`$peopleCol` AS people, a.locality, a.reg_user
             FROM activity_perwakilan ap
             JOIN activity_agenda aa ON aa.id = ap.activity_agenda
             JOIN activity a ON a.id = aa.activity
             WHERE ap.id = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Rekod perwakilan tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Rekod perwakilan tidak ditemui.', 404);
        }
        if (!activity_actor_can_manage($actor, (int) ($row['reg_user'] ?? 0))) {
            fail('Hanya pencipta atau pengurusan boleh mengurus perwakilan.', 403);
        }
        $activityId = (int) $row['activity'];
        $peopleId = (int) $row['people'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare(
                "DELETE ap FROM activity_perwakilan ap
                 JOIN activity_agenda aa ON aa.id = ap.activity_agenda
                 WHERE aa.activity = ? AND ap.`$peopleCol` = ?"
            )->execute([$activityId, $peopleId]);
            if (activity_hadir_status_supported()) {
                $pdo->prepare(
                    "DELETE FROM activity_hadir WHERE activity = ? AND people = ? AND status = 'MAYBE'"
                )->execute([$activityId, $peopleId]);
            }
            log_action('activity_perwakilan', $id, 'DELETE', (int) ($actor['id'] ?? 0));
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
        respond([
            'ok' => true,
            'perwakilan' => activity_meeting_reps_payload($activityId),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/document/upload') {
        $data = body();
        $actor = auth_user();
        if (!attachment_supported()) {
            fail('Lampiran dokumen tidak disokong.', 422);
        }
        $activityId = (int) ($data['activity'] ?? 0);
        $stmt = db()->prepare(
            "SELECT id, locality, type, reg_user FROM activity WHERE id = ? AND status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$activityId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        if (activity_type_group((int) $row['type']) !== 'MESYUARAT') {
            fail('Lampiran dokumen hanya untuk mesyuarat.', 422);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Aktiviti tidak ditemui.', 404);
        }
        if (!activity_actor_can_manage($actor, (int) ($row['reg_user'] ?? 0))) {
            fail('Hanya pencipta atau pengurusan boleh memuat naik lampiran.', 403);
        }
        $name = trim((string) ($data['name'] ?? ''));
        $name = preg_replace('/[\x00-\x1F\x7F]/u', '', $name);
        $name = mb_substr(trim((string) $name), 0, 200);
        $raw = trim((string) ($data['data'] ?? ''));
        if (preg_match('#^data:[^,;]+(?:;[^,;]+)*;base64,#i', $raw, $match)) {
            $raw = substr($raw, strlen($match[0]));
        }
        $bytes = base64_decode(preg_replace('/\s+/', '', $raw), true);
        if ($bytes === false || strlen($bytes) < 1 || strlen($bytes) > 8 * 1024 * 1024) {
            fail('Fail tidak sah (maksimum 8MB).', 422);
        }
        $ext = strtolower(pathinfo($name, PATHINFO_EXTENSION));
        $mimes = activity_document_mimes();
        if ($ext === '' || !isset($mimes[$ext])) {
            fail('Format fail tidak dibenarkan.', 422);
        }
        if ($name === '') {
            $name = 'Lampiran.' . $ext;
        }
        $dir = __DIR__ . '/uploads/activity_doc';
        if (!is_dir($dir) && !mkdir($dir, 0775, true) && !is_dir($dir)) {
            fail('Penyimpanan lampiran tidak tersedia.', 500);
        }
        $file = 'doc_' . bin2hex(random_bytes(6)) . '.' . $ext;
        $path = $dir . '/' . $file;
        if (file_put_contents($path, $bytes) === false) {
            fail('Fail gagal disimpan.', 500);
        }
        try {
            db()->prepare(
                "INSERT INTO attachment (table_name, table_id, user, file, mime, size)
                 VALUES ('activity', ?, ?, ?, ?, ?)"
            )->execute([$activityId, (int) $actor['id'], $file, $mimes[$ext], strlen($bytes)]);
            $docId = (int) db()->lastInsertId();
            log_action('attachment', $docId, 'ADD', (int) $actor['id']);
        } catch (Throwable $e) {
            @unlink($path);
            throw $e;
        }
        respond([
            'ok' => true,
            'documents' => activity_documents_payload($activityId),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/document/delete') {
        $data = body();
        $actor = auth_user();
        if (!attachment_supported()) {
            fail('Lampiran dokumen tidak disokong.', 422);
        }
        $id = (int) ($data['id'] ?? 0);
        $stmt = db()->prepare(
            "SELECT att.id, att.table_id AS activity, att.file, a.locality, a.reg_user
             FROM attachment att
             JOIN activity a ON a.id = att.table_id
             WHERE att.id = ? AND att.table_name = 'activity' AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$id]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($actor);
        if ($scope !== null && !in_array((int) $row['locality'], $scope, true)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        if (!activity_actor_can_manage($actor, (int) ($row['reg_user'] ?? 0))) {
            fail('Hanya pencipta atau pengurusan boleh memadam lampiran.', 403);
        }
        db()->prepare(
            "DELETE FROM attachment WHERE id = ? AND table_name = 'activity'"
        )->execute([$id]);
        $file = (string) $row['file'];
        if (preg_match('/^doc_[a-f0-9]{12}\.[a-z0-9]{1,8}$/', $file)) {
            @unlink(__DIR__ . '/uploads/activity_doc/' . $file);
        }
        log_action('attachment', $id, 'DELETE', (int) $actor['id']);
        respond([
            'ok' => true,
            'documents' => activity_documents_payload((int) $row['activity']),
        ]);
    }

    if ($method === 'POST' && $path === '/activity/banner') {
        activity_management_user((int) auth_user()['id']);
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        if (user_by_id($userId) === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        $raw = trim((string) ($data['data'] ?? ''));
        $mime = '';
        if (preg_match('#^data:(image/(?:jpeg|png|webp));base64,#', $raw, $match)) {
            $mime = $match[1];
            $raw = substr($raw, strlen($match[0]));
        }
        $bytes = base64_decode($raw, true);
        if ($bytes === false || strlen($bytes) < 500 || strlen($bytes) > 3 * 1024 * 1024) {
            fail('Imej sepanduk tidak sah (maksimum 3MB).', 422);
        }
        $valid = [
            'image/jpeg' => ['jpg', "\xFF\xD8\xFF"],
            'image/png' => ['png', "\x89PNG"],
            'image/webp' => ['webp', 'RIFF'],
        ];
        if (!isset($valid[$mime]) || !str_starts_with($bytes, $valid[$mime][1])) {
            fail('Format imej mesti JPG, PNG atau WEBP.', 422);
        }
        if ($mime === 'image/webp' && substr($bytes, 8, 4) !== 'WEBP') {
            fail('Format imej mesti JPG, PNG atau WEBP.', 422);
        }
        $dir = __DIR__ . '/uploads/activity';
        if (!is_dir($dir) && !mkdir($dir, 0775, true) && !is_dir($dir)) {
            fail('Penyimpanan sepanduk tidak tersedia.', 500);
        }
        $photo = 'act_' . bin2hex(random_bytes(6)) . '.' . $valid[$mime][0];
        if (file_put_contents($dir . '/' . $photo, $bytes) === false) {
            fail('Imej sepanduk gagal disimpan.', 500);
        }
        respond(['photo' => $photo]);
    }

    if ($method === 'GET' && $path === '/profile/ivoter') {
        $target = auth_target_user((int) ($_GET['user'] ?? 0));
        $mykad = preg_replace('/\D+/', '', (string) ($target['mykad'] ?? ''));
        if ($mykad === '') {
            fail('MyKad belum didaftarkan pada profil anda.', 422);
        }
        $cfg = db()->query(
            'SELECT ivoter_api_url, ivoter_api_key FROM project ORDER BY id LIMIT 1'
        )->fetch() ?: [];
        $base = rtrim(trim((string) ($cfg['ivoter_api_url'] ?? '')), '/');
        $apiKey = trim((string) ($cfg['ivoter_api_key'] ?? ''));
        if ($base === '' || $apiKey === '') {
            fail('API iVoters belum dikonfigurasi.', 503);
        }
        try {
            $response = ivoter_http_get($base . '/' . rawurlencode($mykad), $apiKey);
        } catch (Throwable $e) {
            fail('Perkhidmatan iVoters tidak dapat dihubungi. Sila cuba lagi.', 502);
        }
        $status = (int) ($response['status'] ?? 0);
        if ($status === 400 || $status === 404 || $status === 422) {
            fail('Rekod iVoters tidak dijumpai untuk MyKad ini.', 404);
        }
        if ($status < 200 || $status >= 300) {
            fail('Perkhidmatan iVoters mengembalikan ralat.', 502);
        }
        $record = json_decode((string) ($response['body'] ?? ''), true);
        if (!is_array($record)) {
            fail('Respons iVoters tidak sah.', 502);
        }
        respond(['record' => $record, 'mykad' => $mykad]);
    }

    if ($method === 'GET' && $path === '/profile/lokaliti') {
        $target = auth_target_user((int) ($_GET['user'] ?? 0));
        $userId = (int) $target['id'];
        $pendingStmt = db()->prepare(
            "SELECT l.name, DATE_FORMAT(COALESCE(NULLIF(lp.date_apply_transfer, '0000-00-00 00:00:00'), NULLIF(lp.date_approve_transfer, '0000-00-00 00:00:00')), '%Y-%m-%d') AS date
             FROM lokaliti_people lp
             JOIN lokaliti l ON l.id = lp.lokaliti
             WHERE lp.user = ? AND lp.status = 'WAITING'
                   AND lp.id > COALESCE(
                       (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = ? AND x.status = 'ACTIVE'),
                       (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = ?))
             ORDER BY lp.id DESC LIMIT 1"
        );
        $pendingStmt->execute([$userId, $userId, $userId]);
        $pending = $pendingStmt->fetch() ?: null;
        $iso = lokaliti_iso_select();
        $name2 = lokaliti_name2_select('l', 'name2');
        $listStmt = db()->prepare(
            "SELECT l.id, l.name, $name2, $iso, lt.name AS type_name, lp.status, r.name AS role_name
             FROM lokaliti_people lp
             JOIN lokaliti l ON l.id = lp.lokaliti
             LEFT JOIN lokaliti_type lt ON lt.id = l.type
             LEFT JOIN role r ON r.id = lp.role
             WHERE lp.user = ? AND lp.status = 'ACTIVE'
             ORDER BY lp.id DESC"
        );
        $listStmt->execute([$userId]);
        $lokalitis = [];
        $seen = [];
        foreach ($listStmt->fetchAll() as $row) {
            $lid = (int) $row['id'];
            if (isset($seen[$lid])) {
                continue;
            }
            $seen[$lid] = true;
            $lokalitis[] = [
                'id' => $lid,
                'name' => (string) $row['name'],
                'name2' => (string) ($row['name2'] ?? ''),
                'iso' => (string) ($row['iso'] ?? ''),
                'type_name' => (string) ($row['type_name'] ?? ''),
                'role_name' => (string) ($row['role_name'] ?? ''),
                'status' => (string) $row['status'],
            ];
        }
        if (!$lokalitis) {
            $latestStmt = db()->prepare(
                "SELECT l.id, l.name, $name2, $iso, lt.name AS type_name, lp.status, r.name AS role_name
                 FROM lokaliti_people lp
                 JOIN lokaliti l ON l.id = lp.lokaliti
                 LEFT JOIN lokaliti_type lt ON lt.id = l.type
                 LEFT JOIN role r ON r.id = lp.role
                 WHERE lp.user = ?
                 ORDER BY lp.id DESC LIMIT 1"
            );
            $latestStmt->execute([$userId]);
            $latest = $latestStmt->fetch();
            if ($latest) {
                $lokalitis[] = [
                    'id' => (int) $latest['id'],
                    'name' => (string) $latest['name'],
                    'name2' => (string) ($latest['name2'] ?? ''),
                    'iso' => (string) ($latest['iso'] ?? ''),
                    'type_name' => (string) ($latest['type_name'] ?? ''),
                    'role_name' => (string) ($latest['role_name'] ?? ''),
                    'status' => (string) $latest['status'],
                ];
            }
        }
        $lokalitiId = current_lokaliti_id($userId);
        if ($lokalitiId <= 0) {
            respond(['lokaliti' => null, 'setiausaha' => null, 'pending' => $pending, 'lokalitis' => $lokalitis]);
        }
        $stmt = db()->prepare(
            "SELECT l.id, l.name, $iso, l.tel, l.email, l.address, lt.name AS type_name
             FROM lokaliti l
             LEFT JOIN lokaliti_type lt ON lt.id = l.type
             WHERE l.id = ? LIMIT 1"
        );
        $stmt->execute([$lokalitiId]);
        $lokaliti = $stmt->fetch();
        if (!$lokaliti) {
            respond(['lokaliti' => null, 'setiausaha' => null, 'pending' => $pending, 'lokalitis' => $lokalitis]);
        }
        $face = face_supported() ? 'u.face_registered_at' : 'NULL AS face_registered_at';
        $stmt = db()->prepare(
            "SELECT u.id, u.name, u.tel, u.email, $face, r.name AS role_name
             FROM lokaliti_people lp
             JOIN user u ON u.id = lp.user
             LEFT JOIN role r ON r.id = lp.role
             WHERE lp.lokaliti = ? AND " . membership_current_sql('lp') . "
                   AND r.name LIKE '%SETIAUSAHA%'
             ORDER BY (r.name = 'SETIAUSAHA') DESC, (r.name LIKE 'SETIAUSAHA%') DESC, lp.id ASC
             LIMIT 1"
        );
        $stmt->execute([$lokalitiId]);
        $setiausaha = $stmt->fetch() ?: null;
        respond([
            'lokaliti' => [
                'id' => (int) $lokaliti['id'],
                'name' => (string) $lokaliti['name'],
                'iso' => (string) ($lokaliti['iso'] ?? ''),
                'type_name' => (string) ($lokaliti['type_name'] ?? ''),
                'tel' => (string) ($lokaliti['tel'] ?? ''),
                'email' => (string) ($lokaliti['email'] ?? ''),
                'address' => (string) ($lokaliti['address'] ?? ''),
            ],
            'setiausaha' => $setiausaha === null ? null : [
                'id' => (int) $setiausaha['id'],
                'name' => (string) $setiausaha['name'],
                'tel' => (string) ($setiausaha['tel'] ?? ''),
                'email' => (string) ($setiausaha['email'] ?? ''),
                'role_name' => (string) ($setiausaha['role_name'] ?? ''),
                'face_registered_at' => (string) ($setiausaha['face_registered_at'] ?? ''),
            ],
            'pending' => $pending === null ? null : [
                'name' => (string) $pending['name'],
                'date' => (string) $pending['date'],
            ],
            'lokalitis' => $lokalitis,
        ]);
    }

    if ($method === 'POST' && $path === '/profile/lokaliti') {
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        $user = user_by_id($userId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        $rawIds = $data['lokalitis'] ?? [];
        if (!is_array($rawIds)) {
            $rawIds = [];
        }
        $password = (string) ($data['password'] ?? '');
        $errors = [];
        $targets = [];
        foreach ($rawIds as $raw) {
            $id = (int) $raw;
            if ($id > 0 && !in_array($id, $targets, true)) {
                $targets[] = $id;
            }
        }
        if (!$targets) {
            $errors['lokaliti'] = 'Pilih sekurang-kurangnya satu pertubuhan baharu.';
        } else {
            $place = implode(',', array_fill(0, count($targets), '?'));
            $stmt = db()->prepare("SELECT id FROM lokaliti WHERE id IN ($place)");
            $stmt->execute($targets);
            $found = [];
            foreach ($stmt->fetchAll() as $row) {
                $found[] = (int) $row['id'];
            }
            if (array_diff($targets, $found)) {
                $errors['lokaliti'] = 'Pertubuhan tidak ditemui.';
            }
        }
        if ($password === '') {
            $errors['password'] = 'Masukkan kata laluan anda.';
        } else {
            $stmt = db()->prepare('SELECT passw FROM user WHERE id = ? LIMIT 1');
            $stmt->execute([$userId]);
            $stored = (string) $stmt->fetchColumn();
            if (!password_verify($password, $stored) && !hash_equals($stored, $password)) {
                $errors['password'] = 'Kata laluan tidak sah.';
            }
        }
        $excuse = trim((string) ($data['excuse'] ?? ''));
        if ($excuse === '') {
            $errors['excuse'] = 'Masukkan alasan pertukaran.';
        } elseif (mb_strlen($excuse) > 500) {
            $errors['excuse'] = 'Alasan terlalu panjang (maksimum 500 aksara).';
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat pertukaran pertubuhan.', 'errors' => $errors], 422);
        }
        $stmt = db()->prepare("SELECT lokaliti FROM lokaliti_people WHERE user = ? AND status = 'ACTIVE'");
        $stmt->execute([$userId]);
        $currentIds = [];
        foreach ($stmt->fetchAll() as $row) {
            $currentIds[] = (int) $row['lokaliti'];
        }
        $targets = array_values(array_diff($targets, $currentIds));
        if (!$targets) {
            fail('Tiada pertukaran pertubuhan baharu dipilih.', 422);
        }
        $stmt = db()->prepare('SELECT role FROM lokaliti_people WHERE user = ? ORDER BY id DESC LIMIT 1');
        $stmt->execute([$userId]);
        $roleId = (int) ($stmt->fetchColumn() ?: 0);
        if ($roleId <= 0) {
            $roleId = (int) (db()->query("SELECT id FROM role WHERE iso = 'AHLI' LIMIT 1")->fetchColumn() ?: 0);
        }
        $insert = db()->prepare(
            "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_transfer, date_apply_transfer)
             VALUES ('ACTIVE', ?, ?, ?, ?, NOW())"
        );
        $firstLpId = 0;
        foreach ($targets as $lokalitiId) {
            $insert->execute([$lokalitiId, $userId, $roleId, $excuse]);
            if ($firstLpId === 0) {
                $firstLpId = (int) db()->lastInsertId();
            }
        }
        log_action('lokaliti_people', $firstLpId, 'ADD', $userId);
        respond(['ok' => true, 'inserted' => count($targets), 'user' => user_by_id($userId)]);
    }

    if ($method === 'POST' && $path === '/profile/update') {
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        if (user_by_id($userId) === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        $name = mb_strtoupper(trim((string) ($data['name'] ?? '')), 'UTF-8');
        $email = strtolower(trim((string) ($data['email'] ?? '')));
        $telRaw = trim((string) ($data['tel'] ?? ''));
        $mykadRaw = trim((string) ($data['mykad'] ?? ''));
        $address = trim((string) ($data['address'] ?? ''));
        $errors = [];
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama penuh.';
        }
        if (!filter_var($email, FILTER_VALIDATE_EMAIL) || !preg_match('/@gmail\.com$/', $email)) {
            $errors['email'] = 'Guna alamat e-mel @gmail.com sahaja.';
        }
        $telDigits = preg_replace('/\D/', '', $telRaw);
        if (str_starts_with($telDigits, '60')) {
            $telDigits = substr($telDigits, 2);
        }
        if (str_starts_with($telDigits, '0')) {
            $telDigits = substr($telDigits, 1);
        }
        if (strlen($telDigits) < 9 || strlen($telDigits) > 10) {
            $errors['tel'] = 'Masukkan nombor telefon yang sah tanpa -.';
        }
        $mykadDigits = preg_replace('/\D/', '', $mykadRaw);
        if (strlen($mykadDigits) !== 12) {
            $errors['mykad'] = 'Masukkan 12 digit MyKad tanpa -.';
        }
        if (mb_strlen($address) < 5) {
            $errors['address'] = 'Masukkan alamat.';
        }
        if (!$errors) {
            $dup = db()->prepare('SELECT id FROM user WHERE LOWER(email) = LOWER(?) AND id <> ? LIMIT 1');
            $dup->execute([$email, $userId]);
            if ($dup->fetch()) {
                $errors['email'] = 'E-mel ini telah digunakan oleh akaun lain.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat profil.', 'errors' => $errors], 422);
        }
        $mykad = $mykadDigits;
        $tel = '+60' . $telDigits;
        $currentUser = user_by_id($userId);
        $emailChanged = strtolower(trim((string) ($currentUser['email'] ?? ''))) !== $email;
        $telChanged = phone_digits_my((string) ($currentUser['tel'] ?? '')) !== $telDigits;
        db()->prepare('UPDATE user SET name = ?, email = ?, tel = ?, mykad = ?, address = ? WHERE id = ?')
            ->execute([$name, $email, $tel, $mykad, $address, $userId]);
        if (firebase_user_columns_ready() && ($emailChanged || $telChanged)) {
            $sets = [];
            if ($emailChanged) {
                $sets[] = 'email_verified_at = NULL';
            }
            if ($telChanged) {
                $sets[] = 'phone_verified_at = NULL';
            }
            if ($sets) {
                db()->prepare('UPDATE user SET ' . implode(', ', $sets) . ' WHERE id = ?')
                    ->execute([$userId]);
            }
        }
        log_action('user', $userId, 'EDIT', $userId);
        respond(['user' => user_by_id($userId)]);
    }

    if ($method === 'GET' && $path === '/face-photo') {
        $userId = (int) ($_GET['user'] ?? 0);
        if ($userId <= 0) {
            $userId = (int) (auth_user()['id'] ?? 0);
        }
        auth_target_user($userId);
        if ($userId <= 0 || !face_supported()) {
            fail('Foto muka tidak ditemui.', 404);
        }
        $stmt = db()->prepare('SELECT face_image FROM user WHERE id = ? LIMIT 1');
        $stmt->execute([$userId]);
        $image = face_image_clean((string) ($stmt->fetchColumn() ?: ''));
        $bytes = $image === '' ? false : base64_decode($image, true);
        if ($bytes === false || $bytes === '') {
            fail('Foto muka tidak ditemui.', 404);
        }
        header('Content-Type: ' . (str_starts_with($bytes, "\x89PNG") ? 'image/png' : 'image/jpeg'));
        header('Cache-Control: private, max-age=3600');
        header('Content-Length: ' . strlen($bytes));
        echo $bytes;
        exit;
    }

    if ($method === 'GET' && count($segments) === 3 && $segments[0] === 'upload' && $segments[1] === 'avatar') {
        $file = (string) $segments[2];
        if (!preg_match('/^ava_[a-f0-9]{12}\.(jpg|png|webp)$/', $file)) {
            fail('Imej tidak ditemui.', 404);
        }
        $filePath = __DIR__ . '/uploads/avatar/' . $file;
        if (!is_file($filePath)) {
            fail('Imej tidak ditemui.', 404);
        }
        $mime = str_ends_with($file, '.png') ? 'image/png' : (str_ends_with($file, '.webp') ? 'image/webp' : 'image/jpeg');
        header('Content-Type: ' . $mime);
        header('Cache-Control: public, max-age=86400');
        header('Content-Length: ' . filesize($filePath));
        readfile($filePath);
        exit;
    }

    if ($method === 'GET' && count($segments) === 3 && $segments[0] === 'upload' && $segments[1] === 'activity') {
        $file = (string) $segments[2];
        if (!preg_match('/^act_[a-f0-9]{12}\.(jpg|png|webp)$/', $file)) {
            fail('Imej tidak ditemui.', 404);
        }
        $filePath = __DIR__ . '/uploads/activity/' . $file;
        if (!is_file($filePath)) {
            fail('Imej tidak ditemui.', 404);
        }
        $mime = str_ends_with($file, '.png') ? 'image/png' : (str_ends_with($file, '.webp') ? 'image/webp' : 'image/jpeg');
        header('Content-Type: ' . $mime);
        header('Cache-Control: public, max-age=86400');
        header('Content-Length: ' . filesize($filePath));
        readfile($filePath);
        exit;
    }

    if ($method === 'GET' && count($segments) === 3 && $segments[0] === 'upload' && $segments[1] === 'activity_doc') {
        $file = (string) $segments[2];
        if (!preg_match('/^doc_[a-f0-9]{12}\.[a-z0-9]{1,8}$/', $file)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $viewer = auth_user();
        if (!attachment_supported()) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $stmt = db()->prepare(
            "SELECT att.file, att.mime, att.size, att.table_id AS activity, a.locality
             FROM attachment att
             JOIN activity a ON a.id = att.table_id
             WHERE att.table_name = 'activity' AND att.file = ? AND a.status <> 'DELETED' LIMIT 1"
        );
        $stmt->execute([$file]);
        $doc = $stmt->fetch();
        if (!$doc) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $scope = activity_scope_ids($viewer);
        if ($scope !== null && !in_array((int) $doc['locality'], $scope, true)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $filePath = __DIR__ . '/uploads/activity_doc/' . $file;
        if (!is_file($filePath)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $ext = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        $mimes = activity_document_mimes();
        $name = str_replace(['"', '\\', "\r", "\n"], '', (string) ($doc['file'] ?? $file));
        $name = $name === '' ? $file : $name;
        $ascii = preg_replace('/[^\x20-\x7E]/', '_', $name);
        $disposition = (string) ($_GET['download'] ?? '') === '1' ? 'attachment' : 'inline';
        header('Content-Type: ' . ($mimes[$ext] ?? 'application/octet-stream'));
        header('X-Content-Type-Options: nosniff');
        header('Cache-Control: private, max-age=3600');
        header(
            'Content-Disposition: ' . $disposition . '; filename="' . $ascii . '"; filename*=UTF-8\'\''
            . rawurlencode($name)
        );
        header('Content-Length: ' . filesize($filePath));
        readfile($filePath);
        exit;
    }

    if ($method === 'GET' && count($segments) === 3 && $segments[0] === 'upload' && $segments[1] === 'finance') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran membuka lampiran kewangan.', 403);
        }
        $file = (string) $segments[2];
        if (!preg_match('/^fin_[a-f0-9]{12}\.[a-z0-9]{1,8}$/', $file)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $filePath = __DIR__ . '/uploads/finance/' . $file;
        if (!is_file($filePath)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $ext = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        $mimes = [
            'pdf' => 'application/pdf',
            'jpg' => 'image/jpeg',
            'jpeg' => 'image/jpeg',
            'png' => 'image/png',
            'webp' => 'image/webp',
            'doc' => 'application/msword',
            'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'xls' => 'application/vnd.ms-excel',
            'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'csv' => 'text/csv',
            'txt' => 'text/plain',
        ];
        header('Content-Type: ' . ($mimes[$ext] ?? 'application/octet-stream'));
        header('Content-Disposition: inline; filename="' . $file . '"');
        header('Content-Length: ' . filesize($filePath));
        readfile($filePath);
        exit;
    }

    if ($method === 'GET' && count($segments) === 3 && $segments[0] === 'upload' && $segments[1] === 'aduan') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran membuka lampiran aduan.', 403);
        }
        $file = (string) $segments[2];
        if (!preg_match('/^adu_[a-f0-9]{12}\.[a-z0-9]{1,8}$/', $file)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $filePath = __DIR__ . '/uploads/aduan/' . $file;
        if (!is_file($filePath)) {
            fail('Lampiran tidak ditemui.', 404);
        }
        $ext = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        $mimes = [
            'pdf' => 'application/pdf',
            'jpg' => 'image/jpeg',
            'jpeg' => 'image/jpeg',
            'png' => 'image/png',
            'webp' => 'image/webp',
            'doc' => 'application/msword',
            'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'xls' => 'application/vnd.ms-excel',
            'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'csv' => 'text/csv',
            'txt' => 'text/plain',
        ];
        header('Content-Type: ' . ($mimes[$ext] ?? 'application/octet-stream'));
        header('Content-Disposition: inline; filename="' . $file . '"');
        header('Content-Length: ' . filesize($filePath));
        readfile($filePath);
        exit;
    }

    if ($method === 'GET' && $path === '/mydigitalid/status') {
        respond(['enabled' => myid_enabled(myid_config())]);
    }

    if ($method === 'GET' && $path === '/mydigitalid/authorize') {
        $config = myid_config();
        if (!myid_enabled($config)) {
            myid_back_to_app($config, ['mydid_error' => 'unconfigured']);
        }
        $state = myid_store_put('state', [], 600);
        $query = http_build_query([
            'response_type' => 'code',
            'client_id' => trim((string) $config['client_id']),
            'redirect_uri' => trim((string) $config['redirect_uri']),
            'scope' => trim((string) $config['scopes']) ?: 'openid profile email',
            'state' => $state,
        ], '', '&', PHP_QUERY_RFC3986);
        header('Location: ' . myid_endpoint($config, 'auth') . '?' . $query, true, 302);
        exit;
    }

    if ($method === 'GET' && $path === '/mydigitalid/callback') {
        $config = myid_config();
        if (!myid_enabled($config)) {
            myid_back_to_app($config, ['mydid_error' => 'unconfigured']);
        }
        if (trim((string) ($_GET['error'] ?? '')) !== '') {
            myid_back_to_app($config, ['mydid_error' => 'cancelled']);
        }
        if (myid_store_take('state', (string) ($_GET['state'] ?? '')) === null) {
            myid_back_to_app($config, ['mydid_error' => 'state']);
        }
        $code = trim((string) ($_GET['code'] ?? ''));
        if ($code === '') {
            myid_back_to_app($config, ['mydid_error' => 'provider']);
        }
        try {
            $res = myid_http('POST', myid_endpoint($config, 'token'), [
                'Content-Type: application/x-www-form-urlencoded',
                'Accept: application/json',
            ], http_build_query([
                'grant_type' => 'authorization_code',
                'code' => $code,
                'redirect_uri' => trim((string) $config['redirect_uri']),
                'client_id' => trim((string) $config['client_id']),
                'client_secret' => (string) $config['client_secret'],
            ], '', '&', PHP_QUERY_RFC3986));
        } catch (Throwable $e) {
            error_log('[myamanah-mydigitalid] token: ' . $e->getMessage());
            myid_back_to_app($config, ['mydid_error' => 'provider']);
        }
        $tokens = json_decode($res['body'], true);
        $access = is_array($tokens) ? trim((string) ($tokens['access_token'] ?? '')) : '';
        if ($res['status'] >= 400 || $access === '') {
            error_log('[myamanah-mydigitalid] token status ' . $res['status']);
            myid_back_to_app($config, ['mydid_error' => 'provider']);
        }
        try {
            $info = myid_http('GET', myid_endpoint($config, 'userinfo'), [
                'Authorization: Bearer ' . $access,
                'Accept: application/json',
            ]);
        } catch (Throwable $e) {
            error_log('[myamanah-mydigitalid] userinfo: ' . $e->getMessage());
            myid_back_to_app($config, ['mydid_error' => 'provider']);
        }
        $claims = json_decode($info['body'], true);
        if ($info['status'] >= 400 || !is_array($claims)) {
            myid_back_to_app($config, ['mydid_error' => 'provider']);
        }
        $nric = preg_replace('/\D/', '', (string) ($claims['nric'] ?? $claims['mykad'] ?? '')) ?? '';
        $email = strtolower(trim((string) ($claims['email'] ?? '')));
        $row = null;
        if ($nric !== '') {
            $stmt = db()->prepare(
                "SELECT id FROM user WHERE REPLACE(REPLACE(mykad, '-', ''), ' ', '') = ? LIMIT 1"
            );
            $stmt->execute([$nric]);
            $row = $stmt->fetch();
        }
        if (!$row && $email !== '') {
            $stmt = db()->prepare('SELECT id FROM user WHERE LOWER(email) = LOWER(?) LIMIT 1');
            $stmt->execute([$email]);
            $row = $stmt->fetch();
        }
        if (!$row) {
            myid_back_to_app($config, ['mydid_error' => 'noaccount']);
        }
        $user = user_by_id((int) $row['id']);
        if ($user === null) {
            myid_back_to_app($config, ['mydid_error' => 'noaccount']);
        }
        if ($user['status'] !== 'ACTIVE') {
            myid_back_to_app($config, ['mydid_error' => 'inactive']);
        }
        $token = myid_store_put('login', ['user' => (int) $row['id']], 180);
        myid_back_to_app($config, ['mydid' => $token]);
    }

    if ($method === 'GET' && $path === '/mydigitalid/session') {
        $stored = myid_store_take('login', trim((string) ($_GET['token'] ?? '')));
        if ($stored === null) {
            fail('Sesi log masuk MYDigitalID tidak sah atau telah tamat. Sila cuba lagi.', 410);
        }
        $user = user_by_id((int) ($stored['user'] ?? 0));
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if ($user['status'] !== 'ACTIVE') {
            fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
        }
        if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
            fail(project_maintenance_error(), 403);
        }
        log_action('user', (int) $user['id'], 'LOGIN', (int) $user['id']);
        respond(login_payload($user));
    }

    if ($method === 'POST' && $path === '/face') {
        if (!face_supported()) {
            fail('Ciri pengenalan muka belum diaktifkan pada pelayan.', 503);
        }
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        $image = face_image_clean((string) ($data['image'] ?? ''));
        if ($userId <= 0) {
            fail('Akaun tidak sah.', 422);
        }
        if (!face_image_valid($image)) {
            fail('Imej muka tidak sah. Sila ambil semula.', 422);
        }
        $exists = db()->prepare('SELECT id, face_descriptor FROM user WHERE id = ? LIMIT 1');
        $exists->execute([$userId]);
        $row = $exists->fetch();
        if (!$row) {
            fail('Akaun tidak ditemui.', 404);
        }

        $templates = face_descriptor_templates((string) ($row['face_descriptor'] ?? ''));
        $probe = face_descriptor_vector($data['descriptor'] ?? null);
        if ($probe !== null) {
            $replaced = false;
            foreach ($templates as $index => $existing) {
                // Same pose re-recorded: refresh the sample instead of piling up copies.
                if (face_distance($existing, $probe) < 0.35) {
                    $templates[$index] = $probe;
                    $replaced = true;
                    break;
                }
            }
            if (!$replaced) {
                $templates[] = $probe;
            }
            while (count($templates) > 3) {
                array_shift($templates);
            }
        } elseif (($data['descriptor'] ?? null) !== null) {
            fail('Data pengenalan muka tidak sah. Sila imbas semula.', 422);
        }

        $stored = $templates ? face_descriptor_encode($templates) : null;
        db()->prepare(
            'UPDATE user SET face_image = ?, face_descriptor = ?, face_registered_at = NOW() WHERE id = ?'
        )->execute([$image, $stored, $userId]);
        $stamp = db()->prepare('SELECT face_registered_at FROM user WHERE id = ? LIMIT 1');
        $stamp->execute([$userId]);
        log_action('user', $userId, 'EDIT', $userId);
        respond([
            'ok' => true,
            'face_registered_at' => (string) $stamp->fetchColumn(),
            'samples' => max(1, count($templates)),
        ]);
    }

    if ($method === 'POST' && $path === '/face-login') {
        if (!face_supported()) {
            fail('Ciri pengenalan muka belum diaktifkan pada pelayan.', 503);
        }
        throttle_check('face-ip:' . client_ip(), 60, 600);
        throttle_hit('face-ip:' . client_ip(), 600);
        $data = body();
        $email = strtolower(trim((string) ($data['email'] ?? '')));
        $image = face_image_clean((string) ($data['image'] ?? ''));
        $probe = face_descriptor_vector($data['descriptor'] ?? null);

        if ($probe === null && ($data['descriptor'] ?? null) !== null && $data['descriptor'] !== '') {
            fail('Data pengenalan muka tidak sah. Sila imbas semula.', 422);
        }

        if ($probe === null) {
            fail('Log masuk Imbas Muka memerlukan pengesanan muka pada peranti ini. Sila log masuk dengan e-mel dan kata laluan.', 422);
        }

        // Face-api euclidean distance: matches below this are the same person,
        // slightly above it nearby twins/relatives start colliding.
        $threshold = 0.55;
        $matchedUserId = 0;

        if ($email !== '') {
            $stmt = db()->prepare(
                'SELECT id, face_descriptor, face_image FROM user WHERE LOWER(email) = LOWER(?) LIMIT 1'
            );
            $stmt->execute([$email]);
            $row = $stmt->fetch();
            if (!$row) {
                fail('Tiada akaun dengan e-mel tersebut.', 404);
            }
            $templates = face_descriptor_templates((string) ($row['face_descriptor'] ?? ''));
            if (!$templates) {
                fail('Muka belum didaftarkan untuk akaun ini. Sila rekod muka melalui profil anda.', 403);
            }
            $best = null;
            foreach ($templates as $template) {
                $distance = face_distance($probe, $template);
                if ($best === null || $distance < $best) {
                    $best = $distance;
                }
            }
            if ($best === null || $best > $threshold) {
                fail('Muka tidak sepadan dengan akaun ini. Sila cuba lagi atau log masuk dengan kata laluan.', 401);
            }
            $matchedUserId = (int) $row['id'];
        } else {
            $candidates = db()->query(
                'SELECT id, face_descriptor FROM user WHERE face_descriptor IS NOT NULL AND face_descriptor <> \'\''
            );
            $best = null;
            $second = null;
            foreach ($candidates->fetchAll() as $row) {
                $templates = face_descriptor_templates((string) ($row['face_descriptor'] ?? ''));
                $userBest = null;
                foreach ($templates as $template) {
                    $distance = face_distance($probe, $template);
                    if ($userBest === null || $distance < $userBest) {
                        $userBest = $distance;
                    }
                }
                if ($userBest === null) {
                    continue;
                }
                if ($best === null || $userBest < $best) {
                    $second = $best;
                    $best = $userBest;
                    $matchedUserId = (int) $row['id'];
                } elseif ($second === null || $userBest < $second) {
                    $second = $userBest;
                }
            }
            if ($best === null || $best > $threshold) {
                fail('Muka tidak dikenali. Sila imbas semula atau log masuk dengan e-mel dan kata laluan.', 401);
            }
            if ($second !== null && ($second - $best) < 0.05) {
                fail('Muka tidak dapat dikenal pasti dengan pasti. Sila log masuk dengan e-mel berdaftar.', 409);
            }
        }

        $user = user_by_id($matchedUserId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if ($user['status'] !== 'ACTIVE') {
            fail('Akaun anda belum aktif. Sila hubungi urus setia.', 403);
        }
        if ((string) $user['type'] !== 'ADMIN' && !project_live()) {
            fail(project_maintenance_error(), 403);
        }
        log_action('user', (int) $user['id'], 'LOGIN', (int) $user['id']);
        respond(login_payload($user));
    }

    if ($method === 'GET' && $path === '/register/check-mykad') {
        throttle_check('register-mykad-ip:' . client_ip(), 240, 600);
        throttle_hit('register-mykad-ip:' . client_ip(), 600);
        $digits = preg_replace('/\D/', '', (string) ($_GET['mykad'] ?? $_GET['value'] ?? ''));
        if (strlen($digits) !== 12) {
            respond(['valid' => false, 'exists' => false]);
        }
        $stmt = db()->prepare(
            "SELECT id FROM user WHERE REPLACE(REPLACE(mykad, '-', ''), ' ', '') = ? LIMIT 1"
        );
        $stmt->execute([$digits]);
        respond(['valid' => true, 'exists' => (bool) $stmt->fetch()]);
    }

    if ($method === 'POST' && $path === '/register') {
        throttle_check('register-ip:' . client_ip(), 60, 3600);
        throttle_hit('register-ip:' . client_ip(), 3600);
        [$status, $payload] = register_member(body(), true, true);
        if ($status === 201 && is_array($payload['user'] ?? null)) {
            $newUserId = (int) $payload['user']['id'];
            log_action('user', $newUserId, 'ADD', $newUserId);
        }
        respond($payload, $status);
    }

    if ($method === 'POST' && $path === '/register/bulk') {
        $data = body();
        $actorId = (int) ($data['user'] ?? 0);
        if ($actorId <= 0) {
            respond([
                'error' => 'Sesi tamat. Sila log masuk semula.',
                'errors' => ['password' => 'Sesi tamat. Sila log masuk semula.'],
            ], 401);
        }
        if (!auth_is_management()) {
            fail('Hanya pengurusan boleh mendaftar ahli secara pukal.', 403);
        }
        $actorPassword = (string) ($data['password'] ?? '');
        if ($actorPassword === '') {
            respond([
                'error' => 'Masukkan kata laluan anda.',
                'errors' => ['password' => 'Masukkan kata laluan anda.'],
            ], 422);
        }
        $passStmt = db()->prepare('SELECT passw FROM user WHERE id = ? LIMIT 1');
        $passStmt->execute([$actorId]);
        $storedPass = (string) $passStmt->fetchColumn();
        if (!password_verify($actorPassword, $storedPass) && !hash_equals($storedPass, $actorPassword)) {
            respond([
                'error' => 'Kata laluan tidak sah.',
                'errors' => ['password' => 'Kata laluan tidak sah.'],
            ], 422);
        }
        $members = $data['members'] ?? [];
        if (!is_array($members) || $members === []) {
            respond([
                'error' => 'Tambah sekurang-kurangnya seorang ahli.',
                'errors' => ['members' => 'Tambah sekurang-kurangnya seorang ahli.'],
                'created' => [],
            ]);
        }
        if (count($members) > 20) {
            respond([
                'error' => 'Maksimum 20 ahli untuk satu pendaftaran pukal.',
                'errors' => ['members' => 'Maksimum 20 ahli.'],
                'created' => [],
            ]);
        }
        $created = [];
        $rowErrors = [];
        $firstCreatedId = 0;
        foreach (array_values($members) as $index => $row) {
            $payload = is_array($row) ? $row : [];
            $payload['state'] = $data['state'] ?? '';
            $payload['lokaliti'] = $data['lokaliti'] ?? 0;
            $payload['fee'] = $data['fee'] ?? 0;
            [$status, $result] = register_member($payload, false);
            if ($status === 201) {
                if ($firstCreatedId === 0) {
                    $firstCreatedId = (int) ($result['user']['id'] ?? 0);
                }
                $created[] = [
                    'row' => $index,
                    'ref_no' => $result['ref_no'],
                    'name' => $result['user']['name'] ?? (string) ($payload['name'] ?? ''),
                ];
            } else {
                $rowErrors[$index] = $result['errors']
                    ?? ['umum' => (string) ($result['error'] ?? 'Ralat pendaftaran.')];
            }
        }
        if ($firstCreatedId > 0) {
            log_action('user', $firstCreatedId, 'ADD', $actorId);
        }
        respond([
            'created' => $created,
            'errors' => (object) $rowErrors,
        ]);
    }

    if ($method === 'POST' && $path === '/support') {
        throttle_check('support-ip:' . client_ip(), 10, 600);
        throttle_hit('support-ip:' . client_ip(), 600);
        $data = body();
        $name = trim((string) ($data['name'] ?? ''));
        $email = trim((string) ($data['email'] ?? ''));
        $subject = preg_replace('/[\r\n]+/', ' ', trim((string) ($data['subject'] ?? '')));
        $message = trim((string) ($data['message'] ?? ''));

        $errors = [];
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama anda.';
        }
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $errors['email'] = 'Alamat e-mel tidak sah.';
        }
        if (mb_strlen($message) < 10) {
            $errors['message'] = 'Mesej sekurang-kurangnya 10 aksara.';
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat mesej.', 'errors' => $errors], 422);
        }

        $row = db()->query(
            'SELECT smtp_host, smtp_port, smtp_email, smtp_passw, owner_email
             FROM project ORDER BY id LIMIT 1'
        )->fetch();
        $to = trim((string) ($row['owner_email'] ?? ''));
        if ($to === '') {
            $to = 'admin@myamanah.my';
        }

        $bodyText = "Mesej baharu daripada borang Hubungi Kami MYAMANAH.\r\n\r\n"
            . "Nama   : {$name}\r\n"
            . "E-mel  : {$email}\r\n"
            . 'Masa   : ' . date('d/m/Y H:i') . "\r\n\r\n"
            . "Mesej:\r\n{$message}\r\n";

        require_once __DIR__ . '/mailer.php';
        try {
            smtp_send_mail(
                [
                    'host' => (string) ($row['smtp_host'] ?? ''),
                    'port' => (int) ($row['smtp_port'] ?? 0),
                    'user' => (string) ($row['smtp_email'] ?? ''),
                    'pass' => (string) ($row['smtp_passw'] ?? ''),
                ],
                $to,
                $subject !== '' ? 'Hubungi Kami: ' . $subject : 'Hubungi Kami: Mesej daripada laman web',
                $bodyText,
                $email
            );
        } catch (Throwable $mailError) {
            error_log('[myamanah-support] ' . $mailError->getMessage());
            fail('E-mel tidak dapat dihantar buat masa ini. Sila cuba lagi atau hubungi urus setia.', 500);
        }

        respond([
            'message' => 'E-mel anda telah dihantar. Urus setia akan membalas dalam masa 24 jam.',
        ]);
    }

    if ($method === 'GET' && $path === '/confirm') {
        $parsed = confirm_parse(trim((string) ($_GET['token'] ?? '')));
        if ($parsed === null) {
            fail('Pautan pengesahan tidak sah atau telah tamat tempoh.', 410);
        }
        $user = user_by_id($parsed['id']);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        $levels = lokaliti_chain($parsed['cawangan']);
        respond([
            'user' => [
                'id' => (int) $user['id'],
                'name' => (string) $user['name'],
                'ref_no' => (string) $user['ref_no'],
                'email' => (string) $user['email'],
                'status' => (string) $user['status'],
            ],
            'levels' => $levels,
            'secretaries' => setiausaha_rows($levels),
            'project' => project_row(),
        ]);
    }

    if ($method === 'POST' && $path === '/confirm') {
        $data = body();
        $parsed = confirm_parse(trim((string) ($data['token'] ?? '')));
        if ($parsed === null) {
            fail('Pautan pengesahan tidak sah atau telah tamat tempoh.', 410);
        }
        $password = (string) ($data['password'] ?? '');
        if (strlen($password) < 8 || !preg_match('/[A-Za-z]/', $password) || !preg_match('/\d/', $password)) {
            respond([
                'error' => 'Kata laluan terlalu lemah.',
                'errors' => ['password' => 'Sekurang-kurangnya 8 aksara, mengandungi huruf dan nombor.'],
            ], 422);
        }
        $user = user_by_id($parsed['id']);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        db()->prepare('UPDATE user SET passw = ? WHERE id = ?')
            ->execute([password_hash($password, PASSWORD_DEFAULT), $parsed['id']]);
        $idToken = trim((string) ($data['id_token'] ?? ''));
        if ($idToken !== '' && firebase_user_columns_ready()) {
            $fbUser = firebase_lookup_id_token($idToken);
            $fbEmail = strtolower(trim((string) ($fbUser['email'] ?? '')));
            $userEmail = strtolower(trim((string) ($user['email'] ?? '')));
            if ($fbUser !== null && $fbEmail !== '' && $fbEmail === $userEmail) {
                $uid = trim((string) ($fbUser['localId'] ?? ''));
                db()->prepare('UPDATE user SET firebase_uid = ? WHERE firebase_uid = ? AND id <> ?')
                    ->execute(['', $uid, $parsed['id']]);
                db()->prepare('UPDATE user SET firebase_uid = ? WHERE id = ?')
                    ->execute([$uid, $parsed['id']]);
            }
        }
        log_action('user', (int) $parsed['id'], 'EDIT', (int) $parsed['id']);
        respond(['ok' => true, 'status' => (string) $user['status']]);
    }

    if ($method === 'GET' && $path === '/toyyibpay/status') {
        $billCode = trim((string) ($_GET['billcode'] ?? ''));
        if (!preg_match('/^[A-Za-z0-9]{4,32}$/', $billCode)) {
            fail('Kod bil ToyyibPay tidak sah.', 422);
        }
        $row = toyyibpay_fee_row_by_bill($billCode);
        if ($row === null) {
            fail('Rekod bayaran tidak ditemui.', 404);
        }
        if ((string) $row['status'] === 'PAID') {
            respond([
                'bill_code' => $billCode,
                'status' => 'PAID',
                'paid' => true,
                'ref_no' => (string) $row['user_ref_no'],
                'fee_name' => (string) ($row['fee_name'] ?? ''),
                'rm' => (float) $row['rm'],
            ]);
        }
        $config = toyyibpay_config();
        if ($config['secret'] === '') {
            fail('Tetapan ToyyibPay belum lengkap.', 503);
        }
        try {
            $state = toyyibpay_bill_status($config['secret'], $billCode);
        } catch (Throwable $e) {
            error_log('[myamanah-toyyibpay-status] ' . $e->getMessage());
            fail('Status pembayaran tidak dapat disemak. Sila cuba lagi.', 502);
        }
        $updated = toyyibpay_mark_fee($billCode, $state === 'PAID') ?? $row;
        respond([
            'bill_code' => $billCode,
            'status' => (string) $updated['status'],
            'paid' => (string) $updated['status'] === 'PAID',
            'ref_no' => (string) $updated['user_ref_no'],
            'fee_name' => (string) ($updated['fee_name'] ?? ''),
            'rm' => (float) $updated['rm'],
        ]);
    }

    if ($method === 'POST' && $path === '/toyyibpay/callback') {
        $data = $_POST;
        if (!$data) {
            $raw = file_get_contents('php://input');
            if (is_string($raw) && $raw !== '') {
                $decoded = json_decode($raw, true);
                if (is_array($decoded)) {
                    $data = $decoded;
                } else {
                    parse_str($raw, $parsedForm);
                    if (is_array($parsedForm)) {
                        $data = $parsedForm;
                    }
                }
            }
        }
        $billCode = trim((string) ($data['billcode'] ?? ''));
        $status = (string) ($data['status'] ?? '');
        $orderId = (string) ($data['order_id'] ?? '');
        $refno = (string) ($data['refno'] ?? '');
        $hash = strtolower(trim((string) ($data['hash'] ?? '')));
        if ($billCode === '' || $status === '' || $hash === '') {
            fail('Data callback tidak lengkap.', 400);
        }
        $config = toyyibpay_config();
        if ($config['secret'] === '') {
            fail('Tetapan ToyyibPay belum lengkap.', 503);
        }
        $expected = md5($config['secret'] . $status . $orderId . $refno . 'ok');
        if (!hash_equals($expected, $hash)) {
            fail('Hash callback tidak sah.', 403);
        }
        $row = toyyibpay_fee_row_by_bill($billCode);
        if ($row === null) {
            fail('Rekod bayaran tidak ditemui.', 404);
        }
        if ($orderId !== '') {
            $orderMatched = false;
            foreach (toyyibpay_fee_rows_by_bill($billCode) as $billRow) {
                if ((string) $billRow['user_ref_no'] === $orderId) {
                    $orderMatched = true;
                    break;
                }
            }
            if (!$orderMatched) {
                fail('Rujukan pesanan tidak sepadan.', 403);
            }
        }
        $updated = toyyibpay_mark_fee($billCode, $status === '1') ?? $row;
        respond(['ok' => true, 'status' => (string) $updated['status']]);
    }

    if ($method === 'GET' && $path === '/states') {
        respond(['states' => db()->query('SELECT id, code, name FROM state ORDER BY id')->fetchAll()]);
    }

    if ($method === 'GET' && $path === '/fees') {
        respond(['fees' => db()->query('SELECT id, iso, name, rm FROM fees ORDER BY id')->fetchAll()]);
    }

    if ($method === 'GET' && $path === '/activity_types') {
        $rows = [];
        if (activity_type_supported()) {
            $typeCol = activity_type_column('type') ? 'type' : "''";
            $qtyCol = activity_type_column('qty_perwakilan') ? 'qty_perwakilan' : 'NULL AS qty_perwakilan';
            $calmCol = activity_type_column('day_calmdown') ? 'day_calmdown' : 'NULL AS day_calmdown';
            $rows = db()->query(
                "SELECT id, $typeCol AS type, iso, name, $qtyCol, $calmCol FROM activity_type ORDER BY id"
            )->fetchAll();
        }
        respond(['types' => $rows]);
    }

function fee_manage_role(?array $user): bool
{
    if ($user === null) {
        return false;
    }
    if (in_array((string) $user['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
        return true;
    }
    $role = strtoupper((string) ($user['role_name'] ?? ''));
    foreach (['SETIAUSAHA', 'PENGERUSI', 'BENDAHARI'] as $word) {
        if (str_contains($role, $word)) {
            return true;
        }
    }
    return false;
}

function fee_scope_where(?array $user): array
{
    if ($user === null) {
        return [' AND 1 = 0', []];
    }
    $userId = (int) $user['id'];
    if (!fee_manage_role($user)) {
        return [' AND uf.user = ?', [$userId]];
    }
    $override = request_scope_id();
    if ($override > 0) {
        $ids = lokaliti_descendant_ids($override);
        if ($ids === []) {
            return [' AND 1 = 0', []];
        }
        return [
            ' AND l.id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')',
            $ids,
        ];
    }
    if (in_array((string) $user['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
        return ['', []];
    }
    $ids = lokaliti_descendant_ids(current_lokaliti_id($userId));
    if ($ids === []) {
        return [' AND 1 = 0', []];
    }
    return [
        ' AND l.id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')',
        $ids,
    ];
}

function fee_membership_sql(): string
{
    return 'lp.id = COALESCE(
        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = uf.user AND x.status = \'ACTIVE\'),
        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = uf.user)
    )';
}

function finance_fee_trans_ref(PDO $pdo, string $iso, string $date): string
{
    $year = substr($date, 0, 4);
    do {
        $ref = sprintf('%s/%s/%05d', strtoupper($iso), $year, random_int(0, 99999));
        $check = $pdo->prepare('SELECT COUNT(*) FROM finance_trans WHERE trans_no = ?');
        $check->execute([$ref]);
    } while ((int) $check->fetchColumn() > 0);
    return $ref;
}

function finance_fee_account_id(PDO $pdo, int $userId, bool $cash): int
{
    $locStmt = $pdo->prepare(
        "SELECT lokaliti FROM lokaliti_people
          WHERE user = ? AND lokaliti > 0
          ORDER BY (status = 'ACTIVE') DESC, id DESC LIMIT 1"
    );
    $locStmt->execute([$userId]);
    $localityId = (int) ($locStmt->fetchColumn() ?: 0);
    $cashExpr = "(UPPER(COALESCE(a.bank, '')) LIKE 'TUNAI%' OR UPPER(COALESCE(a.acc_no, '')) LIKE 'TUNAI%' OR a.acc_no IS NULL)";
    $order = $cash ? $cashExpr : "NOT ($cashExpr)";
    $guard = 0;
    while ($localityId > 0 && $guard < 12) {
        $stmt = $pdo->prepare(
            "SELECT a.id FROM finance_acc a
              WHERE a.locality = ?
              ORDER BY CASE WHEN $order THEN 0 ELSE 1 END, a.id ASC LIMIT 1"
        );
        $stmt->execute([$localityId]);
        $accId = (int) ($stmt->fetchColumn() ?: 0);
        if ($accId > 0) {
            return $accId;
        }
        $parentStmt = $pdo->prepare('SELECT parent FROM lokaliti WHERE id = ? LIMIT 1');
        $parentStmt->execute([$localityId]);
        $localityId = (int) ($parentStmt->fetchColumn() ?: 0);
        $guard++;
    }
    return (int) ($pdo->query('SELECT id FROM finance_acc ORDER BY id LIMIT 1')->fetchColumn() ?: 0);
}

function finance_fee_record_trans(PDO $pdo, int $feeRowId, int $actorId = 0): void
{
    $stmt = $pdo->prepare(
        'SELECT uf.id, uf.rm, uf.method, uf.user, u.name AS user_name
           FROM user_fees uf
           JOIN user u ON u.id = uf.user
          WHERE uf.id = ? LIMIT 1'
    );
    $stmt->execute([$feeRowId]);
    $row = $stmt->fetch();
    if (!$row) {
        return;
    }
    $userId = (int) ($row['user'] ?? 0);
    $name = trim((string) ($row['user_name'] ?? ''));
    if ($name === '') {
        $name = '-';
    }
    $method = strtoupper(trim((string) ($row['method'] ?? '')));
    $isCash = in_array($method, ['CASH', 'TUNAI'], true);
    $note = $isCash
        ? 'BAYARAN YURAN TUNAI OLEH ' . $name
        : 'BAYARAN ' . ($method !== '' ? $method : 'LAIN') . ' OLEH ' . $name;
    $accId = finance_fee_account_id($pdo, $userId, $isCash);
    if ($accId <= 0) {
        error_log('[myamanah-fee-finance] Tiada akaun kewangan untuk yuran #' . $feeRowId);
        return;
    }
    $date = date('Y-m-d H:i:s');
    $transNo = finance_fee_trans_ref($pdo, 'FEES', $date);
    $regUser = $actorId > 0 ? $actorId : ($userId > 0 ? $userId : 1);
    $pdo->prepare(
        'INSERT INTO finance_trans (ope, type, acc, trans_no, date, rm, note, reg_user) VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
    )->execute([
        'PENDAPATAN',
        1,
        $accId,
        $transNo,
        $date,
        number_format((float) ($row['rm'] ?? 0), 2, '.', ''),
        $note,
        $regUser,
    ]);
    log_action('finance_trans', (int) $pdo->lastInsertId(), 'ADD', $regUser);
}

function fee_select(): string
{
    return 'SELECT uf.id, uf.status, uf.date, uf.rm, uf.pay_ref, uf.method, uf.fees, uf.user,
                   u.name AS user_name, u.ref_no, u.mykad,
                   f.name AS fee_name, f.iso AS fee_iso,
                   l.id AS lokaliti_id, l.name AS lokaliti_name, ' . lokaliti_name2_select('l', 'lokaliti_name2') . ', lt.name AS lokaliti_type
              FROM user_fees uf
              JOIN user u ON u.id = uf.user
              LEFT JOIN fees f ON f.id = uf.fees
              LEFT JOIN lokaliti_people lp ON ' . fee_membership_sql() . '
              LEFT JOIN lokaliti l ON l.id = lp.lokaliti
              LEFT JOIN lokaliti_type lt ON lt.id = l.type';
}

function fee_payload(array $row): array
{
    return [
        'id' => (int) $row['id'],
        'status' => (string) $row['status'],
        'date' => (string) $row['date'],
        'rm' => (float) $row['rm'],
        'pay_ref' => (string) ($row['pay_ref'] ?? ''),
        'method' => (string) ($row['method'] ?? ''),
        'fee_name' => (string) ($row['fee_name'] ?? ''),
        'fee_iso' => (string) ($row['fee_iso'] ?? ''),
        'user' => (int) $row['user'],
        'user_name' => (string) ($row['user_name'] ?? ''),
        'ref_no' => (string) ($row['ref_no'] ?? ''),
        'mykad' => (string) ($row['mykad'] ?? ''),
        'lokaliti' => (int) ($row['lokaliti_id'] ?? 0),
        'lokaliti_name' => (string) ($row['lokaliti_name'] ?? ''),
        'lokaliti_name2' => (string) ($row['lokaliti_name2'] ?? ''),
        'lokaliti_type' => (string) ($row['lokaliti_type'] ?? ''),
    ];
}

function fee_row_scope(?array $user, array $ids): array
{
    [$where, $params] = fee_scope_where($user);
    $sql = 'SELECT uf.id FROM user_fees uf
              JOIN user u ON u.id = uf.user
              LEFT JOIN lokaliti_people lp ON ' . fee_membership_sql() . '
              LEFT JOIN lokaliti l ON l.id = lp.lokaliti
             WHERE uf.id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')' . $where;
    $stmt = db()->prepare($sql);
    $stmt->execute(array_merge($ids, $params));
    return array_map('intval', $stmt->fetchAll(PDO::FETCH_COLUMN));
}

function fee_password_error(int $userId, string $password): ?string
{
    if ($password === '') {
        return 'Masukkan kata laluan anda.';
    }
    $stmt = db()->prepare('SELECT passw FROM user WHERE id = ? LIMIT 1');
    $stmt->execute([$userId]);
    $stored = (string) $stmt->fetchColumn();
    if (!password_verify($password, $stored) && !hash_equals($stored, $password)) {
        return 'Kata laluan tidak sah.';
    }
    return null;
}

function system_reset_password(int $length = 10): string
{
    $chars = 'ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
    $out = '';
    for ($i = 0; $i < $length; $i++) {
        $out .= $chars[random_int(0, strlen($chars) - 1)];
    }
    return $out;
}

function noti_push_ready(): bool
{
    static $ready = null;
    if ($ready === null) {
        try {
            $ready = (bool) db()->query("SHOW TABLES LIKE 'noti_push'")->fetchColumn();
        } catch (Throwable $e) {
            $ready = false;
        }
    }
    return $ready;
}

function lokaliti_type_rank(int $type): ?int
{
    static $cache = [];
    if (!array_key_exists($type, $cache)) {
        $stmt = db()->prepare('SELECT name FROM lokaliti_type WHERE id = ? LIMIT 1');
        $stmt->execute([$type]);
        $name = strtoupper((string) ($stmt->fetchColumn() ?: ''));
        $rank = array_search($name, ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'], true);
        $cache[$type] = $rank === false ? null : (int) $rank;
    }
    return $cache[$type];
}

function lokaliti_parent_errors(int $type, int $parent, int $selfId, array &$errors): void
{
    $levels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];
    $rank = lokaliti_type_rank($type);
    if ($rank === null) {
        return;
    }
    if ($parent <= 0) {
        if ($rank > 0) {
            $errors['parent'] = 'Pilih induk pertubuhan.';
        }
        return;
    }
    if ($selfId > 0 && $parent === $selfId) {
        $errors['parent'] = 'Induk tidak boleh pertubuhan ini sendiri.';
        return;
    }
    $stmt = db()->prepare(
        'SELECT l.id, l.parent, lt.name AS type_name
           FROM lokaliti l
           LEFT JOIN lokaliti_type lt ON lt.id = l.type
          WHERE l.id = ? LIMIT 1'
    );
    $stmt->execute([$parent]);
    $row = $stmt->fetch();
    if (!$row) {
        $errors['parent'] = 'Induk pertubuhan tidak ditemui.';
        return;
    }
    $parentRank = array_search(
        strtoupper((string) ($row['type_name'] ?? '')),
        $levels,
        true
    );
    if ($parentRank === false || $parentRank > $rank) {
        $errors['parent'] = 'Induk mesti pertubuhan peringkat sama atau lebih tinggi.';
        return;
    }
    $cursor = (int) ($row['parent'] ?? 0);
    for ($guard = 0; $guard < 32 && $cursor > 0; $guard++) {
        if ($selfId > 0 && $cursor === $selfId) {
            $errors['parent'] = 'Induk tidak boleh pertubuhan bawahan sendiri.';
            return;
        }
        $up = db()->prepare('SELECT parent FROM lokaliti WHERE id = ? LIMIT 1');
        $up->execute([$cursor]);
        $cursor = (int) ($up->fetchColumn() ?: 0);
    }
}

function lokaliti_finance_parse(array $raw, array &$errors): array
{
    $accounts = [];
    foreach ($raw as $row) {
        if (!is_array($row)) {
            continue;
        }
        $type = strtoupper(trim((string) ($row['type'] ?? '')));
        $rawBank = trim((string) ($row['bank'] ?? ''));
        $bank = strtoupper($rawBank);
        $accNo = trim((string) ($row['acc_no'] ?? ''));
        if ($type === 'TUNAI DI TANGAN' || $type === 'TUNAI') {
            if (!in_array('TUNAI', array_column($accounts, 'type'), true)) {
                $accounts[] = ['type' => 'TUNAI', 'bank' => '', 'acc_no' => 'TUNAI DI TANGAN'];
            }
            continue;
        }
        if ($type !== 'BANK') {
            continue;
        }
        if ($bank === '' && $accNo === '') {
            continue; // bank rows may be left blank
        }
        if ($bank === '' || !preg_match('/^[0-9][0-9\-\s]{5,29}$/', $accNo)) {
            $errors['accounts'] = 'Lengkapkan nama bank dan no. akaun yang sah.';
            continue;
        }
        $canonical = finance_bank_canonical($rawBank);
        if ($canonical === null || strtoupper($canonical) === 'TUNAI DI TANGAN') {
            $errors['accounts'] = 'Pilih bank daripada senarai.';
            continue;
        }
        $bank = $canonical;
        foreach ($accounts as $existing) {
            if ($existing['acc_no'] === $accNo) {
                $errors['accounts'] = 'Nombor akaun bank tidak boleh berulang.';
                continue 2;
            }
        }
        $accounts[] = ['type' => 'BANK', 'bank' => $bank, 'acc_no' => $accNo];
    }
    return $accounts;
}

function finance_bank_rows(bool $includeCash = true): array
{
    $rows = [];
    try {
        $stmt = db()->query('SELECT id, iso, name FROM bank ORDER BY name');
        foreach ($stmt as $row) {
            $iso = (string) $row['iso'];
            $name = (string) $row['name'];
            if (!$includeCash && strtoupper($iso) === 'TUNAI') {
                continue;
            }
            $rows[] = ['id' => (int) $row['id'], 'iso' => $iso, 'name' => $name];
        }
    } catch (Throwable $e) {
        return [];
    }
    return $rows;
}

function finance_bank_canonical(string $input): ?string
{
    $needle = strtoupper(trim($input));
    if ($needle === '') {
        return null;
    }
    $rows = finance_bank_rows();
    if (!$rows) {
        return mb_strlen($needle) >= 2 ? $needle : null;
    }
    foreach ($rows as $row) {
        if (strtoupper($row['name']) === $needle || strtoupper($row['iso']) === $needle) {
            return strtoupper($row['name']);
        }
    }
    return null;
}

function finance_acc_has_type(): bool
{
    static $has = null;
    if ($has === null) {
        $has = false;
        try {
            foreach (db()->query('SHOW COLUMNS FROM finance_acc') as $col) {
                if ((string) $col['Field'] === 'type') {
                    $has = true;
                    break;
                }
            }
        } catch (Throwable $e) {
            $has = false;
        }
    }
    return $has;
}

function lokaliti_finance_insert(int $lokalitiId, array $accounts, int $userId): void
{
    if (!$accounts) {
        return;
    }
    if (!finance_acc_has_type()) {
        $plain = db()->prepare(
            'INSERT INTO finance_acc (locality, acc_no, bank, reg_user) VALUES (?, ?, ?, ?)'
        );
        foreach ($accounts as $account) {
            $plain->execute([$lokalitiId, $account['acc_no'], $account['bank'], $userId]);
        }
        return;
    }
    $insert = db()->prepare(
        'INSERT INTO finance_acc (locality, type, acc_no, bank, reg_user) VALUES (?, ?, ?, ?, ?)'
    );
    foreach ($accounts as $account) {
        $insert->execute([$lokalitiId, $account['type'], $account['acc_no'], $account['bank'], $userId]);
    }
}

function lokaliti_finance_duplicate_errors(array $accounts, array &$errors): void
{
    foreach ($accounts as $account) {
        if ($account['type'] !== 'BANK') {
            continue;
        }
        $dup = db()->prepare('SELECT id FROM finance_acc WHERE acc_no = ? LIMIT 1');
        $dup->execute([$account['acc_no']]);
        if ($dup->fetch()) {
            $errors['accounts'] = 'Nombor akaun ' . $account['acc_no'] . ' telah didaftarkan.';
            return;
        }
    }
}

function lokaliti_payload(int $id): ?array
{
    $iso = lokaliti_iso_select();
    $stmt = db()->prepare(
        "SELECT l.id, l.type, l.parent, l.ros_ref, l.name, " . lokaliti_name2_select('l', 'name2') . ", $iso, l.tel, l.email, l.address,
                lt.name AS type_name, p.name AS parent_name, " . lokaliti_name2_select('p', 'parent_name2') . ",
                COALESCE(agg.holders, 0) AS holders,
                COALESCE(agg.ahli, 0) AS ahli,
                COALESCE(agg.pimpinan, 0) AS pimpinan
           FROM lokaliti l
           LEFT JOIN lokaliti_type lt ON lt.id = l.type
           LEFT JOIN lokaliti p ON p.id = l.parent
           LEFT JOIN (
               SELECT lp.lokaliti,
                      COUNT(*) AS holders,
                      SUM(CASE WHEN LOWER(COALESCE(r.name, '')) LIKE 'ahli%' OR UPPER(COALESCE(r.iso, '')) = 'AHLI' THEN 1 ELSE 0 END) AS ahli,
                      SUM(CASE WHEN LOWER(COALESCE(r.name, '')) LIKE 'ahli%' OR UPPER(COALESCE(r.iso, '')) = 'AHLI' THEN 0 ELSE 1 END) AS pimpinan
                 FROM lokaliti_people lp
                 JOIN (SELECT user, COALESCE(MAX(CASE WHEN status = 'ACTIVE' THEN id END), MAX(id)) AS cur_id
                         FROM lokaliti_people GROUP BY user) cur ON cur.cur_id = lp.id
                 LEFT JOIN role r ON r.id = lp.role
                WHERE lp.lokaliti = ?
                GROUP BY lp.lokaliti
           ) agg ON agg.lokaliti = l.id
          WHERE l.id = ? LIMIT 1"
    );
    $stmt->execute([$id, $id]);
    $row = $stmt->fetch();
    return $row ?: null;
}

function member_membership_sql(): string
{
    return 'lp.id = COALESCE(
        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = u.id AND x.status = \'ACTIVE\'),
        (SELECT MAX(x.id) FROM lokaliti_people x WHERE x.user = u.id)
    )';
}

function fee_member_scope_where(?array $user): array
{
    if ($user === null) {
        return [' AND 1 = 0', []];
    }
    $override = request_scope_id();
    if ($override > 0) {
        $ids = lokaliti_descendant_ids($override);
        if ($ids === []) {
            return [' AND 1 = 0', []];
        }
        return [
            ' AND l.id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')',
            $ids,
        ];
    }
    if (in_array((string) $user['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
        return ['', []];
    }
    if (!fee_manage_role($user)) {
        return [' AND u.id = ?', [(int) $user['id']]];
    }
    $ids = lokaliti_descendant_ids(current_lokaliti_id((int) $user['id']));
    if ($ids === []) {
        return [' AND 1 = 0', []];
    }
    return [
        ' AND l.id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')',
        $ids,
    ];
}

    if ($method === 'GET' && $path === '/user_fees/list') {
        $userId = (int) ($_GET['user'] ?? 0);
        $user = user_by_id($userId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        [$where, $params] = fee_scope_where($user);
        $stmt = db()->prepare(
            fee_select() . ' WHERE 1 = 1' . $where . ' ORDER BY uf.date DESC, uf.id DESC LIMIT 1000'
        );
        $stmt->execute($params);
        $rows = array_map('fee_payload', $stmt->fetchAll());
        respond([
            'fees' => $rows,
            'can_manage' => fee_manage_role($user),
        ]);
    }

    if ($method === 'GET' && $path === '/user_fees/members') {
        $actor = user_by_id((int) ($_GET['user'] ?? 0));
        if ($actor === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if (!fee_manage_role($actor)) {
            fail('Anda tiada kebenaran menambah rekod yuran.', 403);
        }
        [$where, $params] = fee_member_scope_where($actor);
        $stmt = db()->prepare(
            'SELECT u.id, u.name, u.mykad, u.ref_no, l.name AS lokaliti_name, lt.name AS lokaliti_type
               FROM user u
               LEFT JOIN lokaliti_people lp ON ' . member_membership_sql() . '
               LEFT JOIN lokaliti l ON l.id = lp.lokaliti
               LEFT JOIN lokaliti_type lt ON lt.id = l.type
              WHERE 1 = 1' . $where . '
              ORDER BY u.name LIMIT 1000'
        );
        $stmt->execute($params);
        $members = [];
        foreach ($stmt->fetchAll() as $row) {
            $members[] = [
                'id' => (int) $row['id'],
                'name' => (string) $row['name'],
                'mykad' => (string) ($row['mykad'] ?? ''),
                'ref_no' => (string) ($row['ref_no'] ?? ''),
                'lokaliti_name' => (string) ($row['lokaliti_name'] ?? ''),
                'lokaliti_type' => (string) ($row['lokaliti_type'] ?? ''),
            ];
        }
        respond(['members' => $members]);
    }

    if ($method === 'POST' && $path === '/user_fees/create') {
        $data = body();
        $actor = user_by_id((int) ($data['user'] ?? 0));
        if ($actor === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if (!fee_manage_role($actor)) {
            fail('Anda tiada kebenaran menambah rekod yuran.', 403);
        }
        $memberId = (int) ($data['member'] ?? 0);
        $feeId = (int) ($data['fees'] ?? 0);
        $methodValue = strtoupper(trim((string) ($data['method'] ?? '')));
        $payRef = trim((string) ($data['pay_ref'] ?? ''));
        $errors = [];
        $feeRow = null;
        if ($feeId <= 0) {
            $errors['fees'] = 'Pilih jenis yuran.';
        } else {
            $feeStmt = db()->prepare('SELECT id, rm FROM fees WHERE id = ? LIMIT 1');
            $feeStmt->execute([$feeId]);
            $feeRow = $feeStmt->fetch() ?: null;
            if ($feeRow === null) {
                $errors['fees'] = 'Jenis yuran tidak ditemui.';
            }
        }
        if ($memberId <= 0) {
            $errors['member'] = 'Pilih ahli.';
        } else {
            [$where, $params] = fee_member_scope_where($actor);
            $memberStmt = db()->prepare(
                'SELECT u.id FROM user u
                   LEFT JOIN lokaliti_people lp ON ' . member_membership_sql() . '
                   LEFT JOIN lokaliti l ON l.id = lp.lokaliti
                  WHERE u.id = ?' . $where . ' LIMIT 1'
            );
            $memberStmt->execute(array_merge([$memberId], $params));
            if ($memberStmt->fetchColumn() === false) {
                $errors['member'] = 'Ahli tidak sah atau di luar skop anda.';
            }
        }
        if (!in_array($methodValue, FEE_PAY_METHODS, true)) {
            $errors['method'] = 'Pilih kaedah bayaran yang sah.';
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat yuran.', 'errors' => $errors], 422);
        }
        $amount = number_format((float) $feeRow['rm'], 2, '.', '');
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare(
                "INSERT INTO user_fees (status, user, fees, date, rm, pay_ref, method)
                 VALUES ('PAID', ?, ?, NOW(), ?, ?, ?)"
            )->execute([$memberId, $feeId, $amount, $payRef === '' ? null : $payRef, $methodValue]);
            $newId = (int) $pdo->lastInsertId();
            finance_fee_record_trans($pdo, $newId, (int) $actor['id']);
            activate_pending_memberships($pdo, [$memberId]);
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('user_fees', $newId, 'ADD', (int) $actor['id']);
        $stmt = db()->prepare(fee_select() . ' WHERE uf.id = ? LIMIT 1');
        $stmt->execute([$newId]);
        respond(['ok' => true, 'fee' => fee_payload($stmt->fetch())], 201);
    }

    if ($method === 'POST' && $path === '/user_fees/pay') {
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        $user = user_by_id($userId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if (!fee_manage_role($user)) {
            fail('Anda tiada kebenaran merekod bayaran yuran.', 403);
        }
        $ids = [];
        foreach ((array) ($data['ids'] ?? []) as $id) {
            if ((int) $id > 0) {
                $ids[] = (int) $id;
            }
        }
        $ids = array_values(array_unique($ids));
        if ($ids === []) {
            fail('Sila pilih sekurang-kurangnya satu rekod yuran.', 422);
        }
        $methodValue = strtoupper(trim((string) ($data['method'] ?? '')));
        $payRef = trim((string) ($data['pay_ref'] ?? ''));
        $errors = [];
        if (!in_array($methodValue, FEE_PAY_METHODS, true)) {
            $errors['method'] = 'Pilih kaedah bayaran yang sah.';
        }
        $passError = fee_password_error($userId, (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat bayaran.', 'errors' => $errors], 422);
        }
        $allowed = fee_row_scope($user, $ids);
        if (count($allowed) !== count($ids)) {
            fail('Anda tiada kebenaran untuk sebahagian rekod yang dipilih.', 403);
        }
        $pdo = db();
        $placeholders = implode(',', array_fill(0, count($ids), '?'));
        if ($methodValue === 'FPX') {
            if ($payRef !== '' && !preg_match('/^[A-Za-z0-9]{4,32}$/', $payRef)) {
                respond([
                    'error' => 'Sila semak maklumat bayaran.',
                    'errors' => ['pay_ref' => 'No. rujukan bayaran ToyyibPay tidak sah.'],
                ], 422);
            }
            $billCode = $payRef;
            if ($billCode === '') {
                $config = toyyibpay_config();
                if ($config['secret'] === '' || $config['category'] === '') {
                    fail('Gerbang pembayaran ToyyibPay belum dikonfigurasi. Sila hubungi urus setia.', 503);
                }
                $rowStmt = $pdo->prepare(
                    "SELECT uf.id, uf.rm, f.name AS fee_name,
                            u.name AS user_name, u.email, u.tel, u.ref_no
                       FROM user_fees uf
                       JOIN user u ON u.id = uf.user
                       LEFT JOIN fees f ON f.id = uf.fees
                      WHERE uf.id IN ($placeholders)
                      ORDER BY uf.id"
                );
                $rowStmt->execute($ids);
                $feeRows = $rowStmt->fetchAll();
                if ($feeRows === []) {
                    fail('Rekod yuran tidak ditemui.', 404);
                }
                $total = 0.0;
                $feeNames = [];
                foreach ($feeRows as $feeRow) {
                    $total += (float) ($feeRow['rm'] ?? 0);
                    $feeName = trim((string) ($feeRow['fee_name'] ?? ''));
                    if ($feeName !== '' && !in_array($feeName, $feeNames, true)) {
                        $feeNames[] = $feeName;
                    }
                }
                $first = $feeRows[0];
                $refNo = trim((string) ($first['ref_no'] ?? ''));
                $billName = toyyibpay_clean_text('Yuran ' . $refNo, 30);
                $billDesc = toyyibpay_clean_text('Yuran ' . implode(', ', $feeNames), 100);
                $telDigits = preg_replace('/\D/', '', (string) ($first['tel'] ?? ''));
                if (str_starts_with($telDigits, '60')) {
                    $telDigits = substr($telDigits, 2);
                }
                if (str_starts_with($telDigits, '0')) {
                    $telDigits = substr($telDigits, 1);
                }
                $base = toyyibpay_request_base_url();
                try {
                    $billCode = toyyibpay_create_bill(
                        $config,
                        $billName === '' ? 'Yuran Keahlian' : $billName,
                        $billDesc === '' ? 'Pembayaran yuran keahlian' : $billDesc,
                        $total,
                        $refNo,
                        trim((string) ($first['user_name'] ?? '')),
                        trim((string) ($first['email'] ?? '')),
                        '0' . $telDigits,
                        $base . '/bayaran',
                        $base . '/api/v1/toyyibpay/callback'
                    );
                } catch (Throwable $e) {
                    error_log('[myamanah-toyyibpay-pay] ' . $e->getMessage());
                    fail('Gagal memulakan pembayaran ToyyibPay. Sila cuba lagi.', 502);
                }
            }
            $stmt = $pdo->prepare(
                "UPDATE user_fees
                    SET status = CASE WHEN status = 'PAID' THEN status ELSE 'WAITING' END,
                        method = 'FPX', pay_ref = ?
                  WHERE id IN ($placeholders)"
            );
            $stmt->execute(array_merge([$billCode], $ids));
            log_action('user_fees', $ids[0], 'EDIT', $userId);
            respond([
                'ok' => true,
                'paid' => 0,
                'bill_code' => $billCode,
                'payment_url' => 'https://toyyibpay.com/' . rawurlencode($billCode),
            ]);
        }
        $pdo->beginTransaction();
        try {
            $memberStmt = $pdo->prepare(
                "SELECT DISTINCT user FROM user_fees WHERE id IN ($placeholders)"
            );
            $memberStmt->execute($ids);
            $memberIds = array_map('intval', $memberStmt->fetchAll(PDO::FETCH_COLUMN) ?: []);
            $newPaidStmt = $pdo->prepare(
                "SELECT id FROM user_fees WHERE id IN ($placeholders) AND status <> 'PAID'"
            );
            $newPaidStmt->execute($ids);
            $newPaidIds = array_map('intval', $newPaidStmt->fetchAll(PDO::FETCH_COLUMN) ?: []);
            $stmt = $pdo->prepare(
                "UPDATE user_fees SET status = 'PAID', method = ?, pay_ref = ?
                  WHERE id IN ($placeholders)"
            );
            $stmt->execute(array_merge([$methodValue, $payRef === '' ? null : $payRef], $ids));
            foreach ($newPaidIds as $feeId) {
                finance_fee_record_trans($pdo, $feeId, $userId);
            }
            activate_pending_memberships($pdo, $memberIds);
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('user_fees', $ids[0], 'EDIT', $userId);
        respond(['ok' => true, 'paid' => count($ids)]);
    }

    if ($method === 'POST' && $path === '/user_fees/pay-online') {
        $actor = auth_user();
        if ($actor === null) {
            fail('Sesi log masuk diperlukan.', 401);
        }
        $data = body();
        $feeId = (int) ($data['fee'] ?? $data['id'] ?? 0);
        if ($feeId <= 0) {
            fail('Rekod yuran tidak sah.', 422);
        }
        $stmt = db()->prepare(
            'SELECT uf.id, uf.user, uf.status, uf.rm, uf.pay_ref, uf.fees,
                    f.name AS fee_name, u.name AS user_name, u.email, u.tel, u.ref_no
               FROM user_fees uf
               JOIN user u ON u.id = uf.user
               LEFT JOIN fees f ON f.id = uf.fees
              WHERE uf.id = ? LIMIT 1'
        );
        $stmt->execute([$feeId]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Rekod yuran tidak ditemui.', 404);
        }
        if ((int) $row['user'] !== (int) $actor['id']) {
            fail('Anda hanya boleh membayar rekod yuran anda sendiri.', 403);
        }
        if ((string) $row['status'] !== 'WAITING') {
            fail('Hanya rekod yuran Menunggu boleh dibayar secara online.', 422);
        }
        $billCode = trim((string) ($row['pay_ref'] ?? ''));
        if ($billCode !== '' && !preg_match('/^[A-Za-z0-9]{4,32}$/', $billCode)) {
            $billCode = '';
        }
        if ($billCode === '') {
            $config = toyyibpay_config();
            if ($config['secret'] === '' || $config['category'] === '') {
                fail('Gerbang pembayaran ToyyibPay belum dikonfigurasi. Sila hubungi urus setia.', 503);
            }
            $total = round((float) ($row['rm'] ?? 0), 2);
            if ($total < 1) {
                fail('Jumlah yuran tidak mencukupi untuk pembayaran ToyyibPay.', 422);
            }
            $refNo = trim((string) ($row['ref_no'] ?? ''));
            $feeName = trim((string) ($row['fee_name'] ?? ''));
            $billName = toyyibpay_clean_text('Yuran ' . $refNo, 30);
            $billDesc = toyyibpay_clean_text('Yuran ' . $feeName . ' ' . $refNo, 100);
            $telDigits = preg_replace('/\D/', '', (string) ($row['tel'] ?? ''));
            if (str_starts_with($telDigits, '60')) {
                $telDigits = substr($telDigits, 2);
            }
            if (str_starts_with($telDigits, '0')) {
                $telDigits = substr($telDigits, 1);
            }
            $base = toyyibpay_request_base_url();
            try {
                $billCode = toyyibpay_create_bill(
                    $config,
                    $billName === '' ? 'Yuran Keahlian' : $billName,
                    $billDesc === '' ? 'Pembayaran yuran keahlian' : $billDesc,
                    $total,
                    $refNo,
                    trim((string) ($row['user_name'] ?? '')),
                    trim((string) ($row['email'] ?? '')),
                    '0' . $telDigits,
                    $base . '/bayaran',
                    $base . '/api/v1/toyyibpay/callback'
                );
            } catch (Throwable $e) {
                error_log('[myamanah-toyyibpay-pay-online] ' . $e->getMessage());
                fail('Gagal memulakan pembayaran ToyyibPay. Sila cuba lagi.', 502);
            }
        }
        db()->prepare(
            "UPDATE user_fees SET status = 'WAITING', method = 'FPX', pay_ref = ?
              WHERE id = ? AND user = ?"
        )->execute([$billCode, $feeId, (int) $actor['id']]);
        log_action('user_fees', $feeId, 'EDIT', (int) $actor['id']);
        respond([
            'ok' => true,
            'paid' => 0,
            'bill_code' => $billCode,
            'payment_url' => 'https://toyyibpay.com/' . rawurlencode($billCode),
        ]);
    }

    if ($method === 'POST' && $path === '/user_fees/delete') {
        $data = body();
        $userId = (int) ($data['user'] ?? 0);
        $user = user_by_id($userId);
        if ($user === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if (!fee_manage_role($user)) {
            fail('Anda tiada kebenaran memadam rekod yuran.', 403);
        }
        $ids = [];
        foreach ((array) ($data['ids'] ?? []) as $id) {
            if ((int) $id > 0) {
                $ids[] = (int) $id;
            }
        }
        $ids = array_values(array_unique($ids));
        if ($ids === []) {
            fail('Sila pilih sekurang-kurangnya satu rekod yuran.', 422);
        }
        $passError = fee_password_error($userId, (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Sila semak kata laluan anda.', 'errors' => ['password' => $passError]], 422);
        }
        $allowed = fee_row_scope($user, $ids);
        if (count($allowed) !== count($ids)) {
            fail('Anda tiada kebenaran untuk sebahagian rekod yang dipilih.', 403);
        }
        $stmt = db()->prepare(
            'DELETE FROM user_fees WHERE id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')'
        );
        $stmt->execute($ids);
        log_action('user_fees', $ids[0], 'DELETE', $userId);
        respond(['ok' => true, 'deleted' => count($ids)]);
    }

    if ($method === 'GET' && $path === '/user_fees') {
        $target = auth_target_user((int) ($_GET['user'] ?? 0));
        $userId = (int) $target['id'];
        $stmt = db()->prepare(
            'SELECT uf.id, uf.status, uf.date, uf.rm, uf.pay_ref, uf.method,
                    f.name AS fee_name, f.iso AS fee_iso
               FROM user_fees uf
               LEFT JOIN fees f ON f.id = uf.fees
              WHERE uf.user = ?
              ORDER BY uf.date DESC, uf.id DESC'
        );
        $stmt->execute([$userId]);
        $rows = [];
        foreach ($stmt->fetchAll() as $row) {
            $rows[] = [
                'id' => (int) $row['id'],
                'status' => (string) $row['status'],
                'date' => (string) $row['date'],
                'rm' => (float) $row['rm'],
                'pay_ref' => (string) ($row['pay_ref'] ?? ''),
                'method' => (string) ($row['method'] ?? ''),
                'fee_name' => (string) ($row['fee_name'] ?? ''),
                'fee_iso' => (string) ($row['fee_iso'] ?? ''),
            ];
        }
        respond(['fees' => $rows]);
    }

    if ($method === 'GET' && $path === '/project/logo') {
        $kind = (string) ($_GET['kind'] ?? '');
        $field = $kind === 'owner' ? 'owner_logo' : 'logo';
        $logo = basename(trim((string) (project_row()[$field] ?? '')));
        $ext = strtolower(pathinfo($logo, PATHINFO_EXTENSION));
        $mimes = ['png' => 'image/png', 'jpg' => 'image/jpeg', 'jpeg' => 'image/jpeg', 'webp' => 'image/webp'];
        if ($logo === '' || !isset($mimes[$ext])) {
            fail('Logo tidak ditemui.', 404);
        }
        foreach ([__DIR__ . '/uploads/project/' . $logo, __DIR__ . '/uploads/' . $logo] as $filePath) {
            if (is_file($filePath)) {
                header('Content-Type: ' . $mimes[$ext]);
                header('Cache-Control: public, max-age=86400');
                header('Content-Length: ' . filesize($filePath));
                readfile($filePath);
                exit;
            }
        }
        fail('Logo tidak ditemui.', 404);
    }

    if ($method === 'POST' && $path === '/project/logo') {
        $data = body();
        $actor = (int) (auth_user()['id'] ?? 0);
        if ($actor <= 0) {
            fail('Sesi log masuk diperlukan.', 401);
        }
        $kind = (string) ($data['kind'] ?? '') === 'owner' ? 'owner' : 'project';
        if ($kind === 'owner' && !auth_is_management()) {
            fail('Anda tiada kebenaran mengemas kini logo organisasi.', 403);
        }
        if ($kind === 'project' && !auth_is_admin()) {
            fail('Hanya pentadbir boleh mengemas kini logo sistem.', 403);
        }
        $raw = trim((string) ($data['data'] ?? ''));
        $mime = '';
        if (preg_match('#^data:(image/(?:jpeg|png|webp));base64,#', $raw, $match)) {
            $mime = $match[1];
            $raw = substr($raw, strlen($match[0]));
        }
        $bytes = base64_decode($raw, true);
        if ($bytes === false || strlen($bytes) < 500 || strlen($bytes) > 3 * 1024 * 1024) {
            fail('Imej logo tidak sah (maksimum 3MB).', 422);
        }
        $valid = [
            'image/jpeg' => ['jpg', "\xFF\xD8\xFF"],
            'image/png' => ['png', "\x89PNG"],
            'image/webp' => ['webp', 'RIFF'],
        ];
        if (!isset($valid[$mime]) || !str_starts_with($bytes, $valid[$mime][1])) {
            fail('Format logo mesti JPG, PNG atau WEBP.', 422);
        }
        if ($mime === 'image/webp' && substr($bytes, 8, 4) !== 'WEBP') {
            fail('Format logo mesti JPG, PNG atau WEBP.', 422);
        }
        $dir = __DIR__ . '/uploads/project';
        if (!is_dir($dir) && !mkdir($dir, 0775, true) && !is_dir($dir)) {
            fail('Penyimpanan logo tidak tersedia.', 500);
        }
        $field = $kind === 'owner' ? 'owner_logo' : 'logo';
        $file = $kind . '_logo_' . bin2hex(random_bytes(6)) . '.' . $valid[$mime][0];
        if (file_put_contents($dir . '/' . $file, $bytes) === false) {
            fail('Logo gagal disimpan.', 500);
        }
        $projectId = (int) db()->query('SELECT id FROM project ORDER BY id LIMIT 1')->fetchColumn();
        $old = basename((string) (project_row()[$field] ?? ''));
        db()->prepare('UPDATE project SET `' . $field . '` = ? WHERE id = ?')->execute([$file, $projectId]);
        project_cache_clear();
        if ($old !== '' && $old !== $file && is_file($dir . '/' . $old)) {
            @unlink($dir . '/' . $old);
        }
        log_action('project', $projectId, 'EDIT', $actor);
        respond(['logo' => $file, 'kind' => $kind]);
    }

    if ($method === 'GET' && $path === '/project') {
        respond(['project' => project_row()]);
    }

    if ($method === 'GET' && $path === '/system/settings') {
        system_admin_user((int) ($_GET['user'] ?? 0));
        respond(['settings' => system_settings_payload()]);
    }

    if ($method === 'POST' && $path === '/system/live') {
        $data = body();
        $actor = system_admin_user((int) ($data['user'] ?? 0));
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Kata laluan tidak sah.', 'errors' => ['password' => $passError]], 422);
        }
        $live = strtoupper(trim((string) ($data['live'] ?? ''))) === 'NO' ? 'NO' : 'YES';
        $projectId = (int) db()->query('SELECT id FROM project ORDER BY id LIMIT 1')->fetchColumn();
        if ($projectId <= 0) {
            fail('Rekod projek tidak ditemui.', 404);
        }
        db()->prepare('UPDATE project SET `_live` = ? WHERE id = ?')->execute([$live, $projectId]);
        project_cache_clear();
        if ($live === 'NO') {
            foreach (glob(myid_store_dir() . DIRECTORY_SEPARATOR . 'auth-*.json') ?: [] as $file) {
                $meta = json_decode((string) @file_get_contents($file), true);
                $sessionUser = is_array($meta) ? user_by_id((int) ($meta['user'] ?? 0)) : null;
                if ($sessionUser === null || (string) $sessionUser['type'] !== 'ADMIN') {
                    @unlink($file);
                }
            }
        }
        log_action('project', $projectId, 'EDIT', (int) $actor['id']);
        respond(['settings' => system_settings_payload()]);
    }

    if ($method === 'POST' && $path === '/system/basic') {
        $data = body();
        $actor = system_admin_user((int) ($data['user'] ?? 0));
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        $errors = [];
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        $iso = trim((string) ($data['iso'] ?? ''));
        $name = trim((string) ($data['name'] ?? ''));
        $version = trim((string) ($data['version'] ?? ''));
        $fields = [];
        foreach (['smtp_host', 'smtp_port', 'smtp_email', 'ftp_host', 'ftp_port', 'ftp_encryption', 'ftp_username', 'db_host', 'db_name', 'db_user'] as $key) {
            $fields[$key] = trim((string) ($data[$key] ?? ''));
        }
        foreach (['iso' => $iso, 'name' => $name, 'version' => $version] as $key => $value) {
            if ($value === '') {
                $errors[$key] = 'Medan ini diperlukan.';
            } elseif (mb_strlen($value) > 50) {
                $errors[$key] = 'Maksimum 50 aksara.';
            }
        }
        foreach ($fields as $key => $value) {
            if (mb_strlen($value) > 50) {
                $errors[$key] = 'Maksimum 50 aksara.';
            }
        }
        if ($fields['smtp_email'] !== '' && !filter_var($fields['smtp_email'], FILTER_VALIDATE_EMAIL)) {
            $errors['smtp_email'] = 'Format e-mel tidak sah.';
        }
        foreach (['smtp_port', 'ftp_port'] as $key) {
            if ($fields[$key] !== '' && !preg_match('/^[0-9]{1,5}$/', $fields[$key])) {
                $errors[$key] = 'Nombor port tidak sah.';
            }
        }
        foreach (['smtp_passw', 'ftp_passw', 'db_passw'] as $key) {
            if (mb_strlen(trim((string) ($data[$key] ?? ''))) > 50) {
                $errors[$key] = 'Maksimum 50 aksara.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak tetapan asas.', 'errors' => $errors], 422);
        }
        $sets = ['iso = ?', 'name = ?', 'version = ?'];
        $params = [$iso, $name, $version];
        foreach ($fields as $key => $value) {
            $sets[] = $key . ' = ?';
            $params[] = $value;
        }
        foreach (['smtp_passw', 'ftp_passw', 'db_passw'] as $key) {
            $value = trim((string) ($data[$key] ?? ''));
            if ($value !== '') {
                $sets[] = $key . ' = ?';
                $params[] = $value;
            }
        }
        $projectId = (int) db()->query('SELECT id FROM project ORDER BY id LIMIT 1')->fetchColumn();
        if ($projectId <= 0) {
            fail('Rekod projek tidak ditemui.', 404);
        }
        $params[] = $projectId;
        db()->prepare('UPDATE project SET ' . implode(', ', $sets) . ' WHERE id = ?')->execute($params);
        project_cache_clear();
        log_action('project', $projectId, 'EDIT', (int) $actor['id']);
        respond(['settings' => system_settings_payload()]);
    }

    if ($method === 'POST' && $path === '/system/firebase') {
        $data = body();
        $actor = system_admin_user((int) ($data['user'] ?? 0));
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        $errors = [];
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        if (!firebase_project_columns_ready()) {
            fail('Jalankan migrasi firebase_migration.sql pada pangkalan data terlebih dahulu.', 503);
        }
        $fields = [];
        foreach ([
            'firebase_project_id', 'firebase_api_key', 'firebase_auth_domain',
            'firebase_app_id', 'firebase_sender_id', 'firebase_measurement_id',
            'sqlconnect_service_id', 'sqlconnect_location', 'sqlconnect_instance_id',
            'sqlconnect_database',
        ] as $key) {
            $fields[$key] = trim((string) ($data[$key] ?? ''));
            if (mb_strlen($fields[$key]) > 255) {
                $errors[$key] = 'Maksimum 255 aksara.';
            }
        }
        if ($fields['firebase_api_key'] !== '' && mb_strlen($fields['firebase_api_key']) > 255) {
            $errors['firebase_api_key'] = 'Maksimum 255 aksara.';
        }
        $vapidKey = trim((string) ($data['firebase_vapid_key'] ?? ''));
        if (array_key_exists('firebase_vapid_key', $data) && mb_strlen($vapidKey) > 255) {
            $errors['firebase_vapid_key'] = 'Maksimum 255 aksara.';
        }
        $row = db()->query('SELECT firebase_service_account FROM project ORDER BY id LIMIT 1')->fetch();
        $existingRaw = trim((string) ($row['firebase_service_account'] ?? ''));
        $sa = json_decode($existingRaw, true);
        if (!is_array($sa)) {
            $sa = [];
        }
        $existingVapid = firebase_vapid_key_from_raw($existingRaw);
        $serviceAccount = trim((string) ($data['firebase_service_account'] ?? ''));
        if ($serviceAccount !== '') {
            $decoded = json_decode($serviceAccount, true);
            if (!is_array($decoded)
                || trim((string) ($decoded['client_email'] ?? '')) === ''
                || trim((string) ($decoded['private_key'] ?? '')) === '') {
                $errors['firebase_service_account'] = 'JSON service account mesti mengandungi client_email dan private_key.';
            } elseif (strlen($serviceAccount) > 16000) {
                $errors['firebase_service_account'] = 'Saiz service account terlalu besar.';
            } elseif (is_array($decoded)) {
                $sa = $decoded;
                if (!isset($sa['vapid_key']) && $existingVapid !== '') {
                    $sa['vapid_key'] = $existingVapid;
                }
            }
        }
        if (array_key_exists('firebase_vapid_key', $data)) {
            if ($vapidKey === '') {
                unset($sa['vapid_key']);
            } else {
                $sa['vapid_key'] = $vapidKey;
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak tetapan Firebase.', 'errors' => $errors], 422);
        }
        $sets = [];
        $params = [];
        foreach ($fields as $key => $value) {
            $sets[] = $key . ' = ?';
            $params[] = $value;
        }
        if ($serviceAccount !== '' || array_key_exists('firebase_vapid_key', $data)) {
            $merged = $sa === [] ? '' : (string) json_encode($sa, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
            $sets[] = 'firebase_service_account = ?';
            $params[] = $merged;
        }
        $projectId = (int) db()->query('SELECT id FROM project ORDER BY id LIMIT 1')->fetchColumn();
        if ($projectId <= 0) {
            fail('Rekod projek tidak ditemui.', 404);
        }
        $params[] = $projectId;
        db()->prepare('UPDATE project SET ' . implode(', ', $sets) . ' WHERE id = ?')->execute($params);
        project_cache_clear();
        log_action('project', $projectId, 'EDIT', (int) $actor['id']);
        respond(['settings' => system_settings_payload()]);
    }

    if ($method === 'POST' && $path === '/system/apis') {
        $data = body();
        $actor = system_admin_user((int) ($data['user'] ?? 0));
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        $errors = [];
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        $ivoterUrl = trim((string) ($data['ivoter_api_url'] ?? ''));
        $sisUrl = trim((string) ($data['sisAhliV1_api_url'] ?? ''));
        $ivoterKey = trim((string) ($data['ivoter_api_key'] ?? ''));
        $sisKey = trim((string) ($data['sisAhliV1_api_key'] ?? ''));
        foreach (['ivoter_api_url' => $ivoterUrl, 'sisAhliV1_api_url' => $sisUrl] as $key => $value) {
            if (mb_strlen($value) > 255) {
                $errors[$key] = 'Maksimum 255 aksara.';
            } elseif ($value !== '' && !preg_match('#^https?://#i', $value)) {
                $errors[$key] = 'URL mesti bermula dengan http:// atau https://.';
            }
        }
        foreach (['ivoter_api_key' => $ivoterKey, 'sisAhliV1_api_key' => $sisKey] as $key => $value) {
            if (mb_strlen($value) > 255) {
                $errors[$key] = 'Maksimum 255 aksara.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak tetapan API.', 'errors' => $errors], 422);
        }
        $sets = ['ivoter_api_url = ?', 'sisAhliV1_api_url = ?'];
        $params = [$ivoterUrl, $sisUrl];
        if ($ivoterKey !== '') {
            $sets[] = 'ivoter_api_key = ?';
            $params[] = $ivoterKey;
        }
        if ($sisKey !== '') {
            $sets[] = 'sisAhliV1_api_key = ?';
            $params[] = $sisKey;
        }
        $projectId = (int) db()->query('SELECT id FROM project ORDER BY id LIMIT 1')->fetchColumn();
        if ($projectId <= 0) {
            fail('Rekod projek tidak ditemui.', 404);
        }
        $params[] = $projectId;
        db()->prepare('UPDATE project SET ' . implode(', ', $sets) . ' WHERE id = ?')->execute($params);
        project_cache_clear();
        log_action('project', $projectId, 'EDIT', (int) $actor['id']);
        respond(['settings' => system_settings_payload()]);
    }

    if ($method === 'POST' && $path === '/project/owner') {
        $data = body();
        $actor = (int) (auth_user()['id'] ?? 0);
        if ($actor <= 0) {
            fail('Sesi log masuk diperlukan.', 401);
        }
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengemas kini maklumat organisasi.', 403);
        }
        $errors = [];
        $ownerName = mb_substr(trim((string) ($data['owner_name'] ?? '')), 0, 50);
        $ownerRefNo = mb_substr(trim((string) ($data['owner_ref_no'] ?? '')), 0, 50);
        $ownerTel = mb_substr(trim((string) ($data['owner_tel'] ?? '')), 0, 50);
        $ownerEmail = mb_substr(trim((string) ($data['owner_email'] ?? '')), 0, 50);
        $ownerWeb = mb_substr(trim((string) ($data['owner_web'] ?? '')), 0, 50);
        $ownerAddress = trim((string) ($data['owner_address'] ?? ''));
        if ($ownerName === '') {
            $errors['owner_name'] = 'Masukkan nama organisasi.';
        }
        if ($ownerTel === '') {
            $errors['owner_tel'] = 'Masukkan no. telefon.';
        }
        if ($ownerEmail === '' || !filter_var($ownerEmail, FILTER_VALIDATE_EMAIL)) {
            $errors['owner_email'] = 'Masukkan alamat e-mel yang sah.';
        }
        if ($ownerAddress === '') {
            $errors['owner_address'] = 'Masukkan alamat berdaftar.';
        }
        $passError = fee_password_error($actor, (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat organisasi.', 'errors' => $errors], 422);
        }
        $projectId = db()->query('SELECT id FROM project ORDER BY id LIMIT 1')->fetchColumn();
        if ($projectId === false) {
            fail('Rekod projek tidak ditemui.', 404);
        }
        db()->prepare(
            'UPDATE project
                SET owner_name = ?, owner_ref_no = ?, owner_tel = ?,
                    owner_email = ?, owner_web = ?, owner_address = ?
              WHERE id = ?'
        )->execute([$ownerName, $ownerRefNo, $ownerTel, $ownerEmail, $ownerWeb, $ownerAddress, (int) $projectId]);
        project_cache_clear();
        log_action('project', (int) $projectId, 'EDIT', $actor);
        respond(['project' => project_row()]);
    }

    if ($method === 'GET' && $path === '/stats') {
        $scopeId = request_scope_id();
        respond($scopeId > 0 ? stats_scoped($scopeId) : stats());
    }

    if ($method === 'GET' && $path === '/complaints') {
        $where = [];
        $params = [];
        $q = trim((string) ($_GET['q'] ?? ''));
        if ($q !== '') {
            $where[] = '(a.ref_no LIKE ? OR a.note LIKE ? OR u.name LIKE ?)';
            $like = '%' . $q . '%';
            array_push($params, $like, $like, $like);
        }
        $status = strtoupper(trim((string) ($_GET['status'] ?? '')));
        if (in_array($status, ['NEW', 'ON PROGRESS', 'COMPLETED', 'HOLD'], true)) {
            $where[] = 'a.status = ?';
            $params[] = $status;
        }
        $type = strtoupper(trim((string) ($_GET['type'] ?? '')));
        if (in_array($type, ['TERBUKA', 'SYSTEM', 'DISPLIN', 'ORGANISASI'], true)) {
            $where[] = 'a.type = ?';
            $params[] = $type;
        }
        $user = (int) ($_GET['user'] ?? 0);
        if (!auth_is_management()) {
            $selfId = (int) (auth_user()['id'] ?? 0);
            if ($user > 0 && $user !== $selfId) {
                fail('Anda tiada kebenaran mengakses aduan pengguna lain.', 403);
            }
            $user = $selfId;
        }
        if ($user > 0) {
            $where[] = 'a.user = ?';
            $params[] = $user;
        }
        $lokaliti = (int) ($_GET['lokaliti'] ?? 0);
        if ($lokaliti > 0) {
            $where[] = "a.user IN (SELECT lp.user FROM lokaliti_people lp WHERE lp.lokaliti = ? AND lp.status = 'ACTIVE')";
            $params[] = $lokaliti;
        }
        $scopeId = request_scope_id();
        if ($scopeId > 0) {
            $scopeIds = lokaliti_descendant_ids($scopeId);
            if ($scopeIds === []) {
                $where[] = '1 = 0';
            } else {
                $where[] = "a.user IN (SELECT lp4.user FROM lokaliti_people lp4
                                      WHERE lp4.status = 'ACTIVE' AND lp4.lokaliti IN ("
                    . implode(',', array_fill(0, count($scopeIds), '?')) . '))';
                array_push($params, ...$scopeIds);
            }
        }
        $limit = (int) ($_GET['limit'] ?? 200);
        $limit = max(1, min($limit, 500));

        $sql = "SELECT a.id, a.ref_no, a.type, a.status, a.urgency, a.pic,
                       DATE_FORMAT(a.date, '%Y-%m-%d %H:%i:%s') AS date, a.note,
                       u.name AS complainant, p.name AS officer,
                       (SELECT att.file FROM attachment att
                        WHERE att.table_name = 'aduan' AND att.table_id = a.id
                        ORDER BY att.id DESC LIMIT 1) AS attach
                FROM aduan a
                LEFT JOIN user u ON u.id = a.user
                LEFT JOIN user p ON p.id = a.pic";
        if ($where) {
            $sql .= ' WHERE ' . implode(' AND ', $where);
        }
        $sql .= ' ORDER BY a.date DESC, a.id DESC LIMIT ' . $limit;

        $stmt = db()->prepare($sql);
        $stmt->execute($params);
        respond(['complaints' => $stmt->fetchAll()]);
    }

    if ($method === 'GET' && $path === '/complaint') {
        $id = (int) ($_GET['id'] ?? 0);
        if ($id <= 0) {
            fail('Aduan tidak sah.', 400);
        }
        $stmt = db()->prepare(
            "SELECT a.id, a.ref_no, a.type, a.status, a.urgency, a.pic,
                    DATE_FORMAT(a.date, '%Y-%m-%d %H:%i:%s') AS date, a.note,
                    u.name AS complainant, p.name AS officer,
                    (SELECT att.file FROM attachment att
                     WHERE att.table_name = 'aduan' AND att.table_id = a.id
                     ORDER BY att.id DESC LIMIT 1) AS attach
             FROM aduan a
             LEFT JOIN user u ON u.id = a.user
             LEFT JOIN user p ON p.id = a.pic
             WHERE a.id = ? LIMIT 1"
        );
        $stmt->execute([$id]);
        $complaint = $stmt->fetch();
        if (!$complaint) {
            fail('Aduan tidak ditemui.', 404);
        }
        if (!auth_is_management()) {
            $ownerStmt = db()->prepare('SELECT user FROM aduan WHERE id = ? LIMIT 1');
            $ownerStmt->execute([$id]);
            $ownerId = (int) ($ownerStmt->fetchColumn() ?: 0);
            if ($ownerId !== (int) (auth_user()['id'] ?? 0)) {
                fail('Anda tiada kebenaran mengakses aduan ini.', 403);
            }
        }
        $stmt = db()->prepare(
            "SELECT r.id, DATE_FORMAT(r.date, '%Y-%m-%d %H:%i:%s') AS date, r.note,
                    u.name AS user
             FROM aduan_reply r
             LEFT JOIN user u ON u.id = r.user
             WHERE r.aduan = ?
             ORDER BY r.date ASC, r.id ASC"
        );
        $stmt->execute([$id]);
        respond(['complaint' => $complaint, 'replies' => $stmt->fetchAll()]);
    }

    if ($method === 'GET' && $path === '/notifications') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses senarai notifikasi.', 403);
        }
        $type = strtoupper(trim((string) ($_GET['type'] ?? '')));
        $limit = max(1, min((int) ($_GET['limit'] ?? 200), 500));
        $where = [];
        $params = [];
        if (in_array($type, ['ANN', 'SYSTEM', 'TINDAKAN', 'PENA PIMPINAN'], true)) {
            $where[] = 'n.type = ?';
            $params[] = $type;
        }
        $sql = "SELECT n.id, n.ref_no, n.type, n.title, n.note,
                       DATE_FORMAT(n.reg_date, '%Y-%m-%d %H:%i:%s') AS date,
                       u.name AS sender,
                       (SELECT COUNT(*) FROM noti_send s WHERE s.noti = n.id) AS recipients,
                       (SELECT COUNT(*) FROM noti_send s WHERE s.noti = n.id AND s._read IS NOT NULL) AS read_count
                FROM noti n
                LEFT JOIN user u ON u.id = n.reg_user";
        if ($where) {
            $sql .= ' WHERE ' . implode(' AND ', $where);
        }
        $sql .= ' ORDER BY n.reg_date DESC, n.id DESC LIMIT ' . $limit;
        $stmt = db()->prepare($sql);
        $stmt->execute($params);
        respond(['notifications' => $stmt->fetchAll()]);
    }

    if ($method === 'GET' && $path === '/notification') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses notifikasi ini.', 403);
        }
        $id = (int) ($_GET['id'] ?? 0);
        if ($id <= 0) {
            fail('Notifikasi tidak sah.', 400);
        }
        $stmt = db()->prepare(
            "SELECT n.id, n.ref_no, n.type, n.title, n.note,
                    DATE_FORMAT(n.reg_date, '%Y-%m-%d %H:%i:%s') AS date, n.reg_user,
                    u.name AS sender
             FROM noti n
             LEFT JOIN user u ON u.id = n.reg_user
             WHERE n.id = ? LIMIT 1"
        );
        $stmt->execute([$id]);
        $notification = $stmt->fetch();
        if (!$notification) {
            fail('Notifikasi tidak ditemui.', 404);
        }
        $stmt = db()->prepare(
            "SELECT s.id, s.user, u.name, u.email,
                    DATE_FORMAT(s._sent, '%Y-%m-%d %H:%i:%s') AS sent,
                    DATE_FORMAT(s._read, '%Y-%m-%d %H:%i:%s') AS read_at
             FROM noti_send s
             LEFT JOIN user u ON u.id = s.user
             WHERE s.noti = ?
             ORDER BY s.id ASC"
        );
        $stmt->execute([$id]);
        respond(['notification' => $notification, 'sends' => $stmt->fetchAll()]);
    }

    if ($method === 'GET' && $path === '/notifications/mine') {
        $user = (int) ($_GET['user'] ?? 0);
        if ($user <= 0) {
            fail('Pengguna tidak sah.', 400);
        }
        $stmt = db()->prepare(
            "SELECT n.id, n.ref_no, n.type, n.title, n.note,
                    DATE_FORMAT(n.reg_date, '%Y-%m-%d %H:%i:%s') AS date,
                    DATE_FORMAT(s._sent, '%Y-%m-%d %H:%i:%s') AS sent,
                    DATE_FORMAT(s._read, '%Y-%m-%d %H:%i:%s') AS read_at
             FROM noti_send s
             JOIN noti n ON n.id = s.noti
             WHERE s.user = ?
             ORDER BY n.reg_date DESC, n.id DESC
             LIMIT 50"
        );
        $stmt->execute([$user]);
        respond(['notifications' => $stmt->fetchAll()]);
    }

    if ($method === 'POST' && $path === '/notification/read') {
        $data = body();
        $user = (int) ($data['user'] ?? 0);
        $id = (int) ($data['id'] ?? 0);
        if ($user <= 0 || user_by_id($user) === null) {
            fail('Pengguna tidak sah.', 400);
        }
        if ($id <= 0) {
            fail('Notifikasi tidak sah.', 400);
        }
        db()->prepare('UPDATE noti_send SET _read = NOW() WHERE noti = ? AND user = ? AND _read IS NULL')
            ->execute([$id, $user]);
        log_action('noti_send', $id, 'EDIT', $user);
        respond(['ok' => true]);
    }

    if ($method === 'GET' && $path === '/push/pending') {
        $user = (int) ($_GET['user'] ?? 0);
        if ($user <= 0 || user_by_id($user) === null) {
            fail('Pengguna tidak sah.', 400);
        }
        if (!noti_push_ready()) {
            respond(['pushes' => []]);
        }
        $stmt = db()->prepare(
            "SELECT id, noti, title, body, DATE_FORMAT(_queued, '%Y-%m-%d %H:%i:%s') AS date
             FROM noti_push
             WHERE user = ? AND _delivered IS NULL
             ORDER BY id ASC LIMIT 50"
        );
        $stmt->execute([$user]);
        $pushes = $stmt->fetchAll();
        if ($pushes) {
            $ids = array_map(static fn($row) => (int) $row['id'], $pushes);
            $in = implode(',', array_fill(0, count($ids), '?'));
            db()->prepare("UPDATE noti_push SET _delivered = NOW() WHERE id IN ({$in})")->execute($ids);
        }
        respond(['pushes' => $pushes]);
    }

    if ($method === 'POST' && $path === '/complaint/save') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $title = trim((string) ($data['title'] ?? ''));
        $description = trim((string) ($data['description'] ?? ''));
        $type = strtoupper(trim((string) ($data['type'] ?? 'TERBUKA')));
        $urgency = strtoupper(trim((string) ($data['urgency'] ?? 'NORMAL')));
        $errors = [];
        if (mb_strlen($title) < 3) {
            $errors['title'] = 'Masukkan tajuk aduan sekurang-kurangnya 3 aksara.';
        }
        if (mb_strlen($description) < 3) {
            $errors['description'] = 'Masukkan butiran aduan sekurang-kurangnya 3 aksara.';
        }
        if (!in_array($type, ['TERBUKA', 'SYSTEM', 'DISPLIN', 'ORGANISASI'], true)) {
            $type = 'TERBUKA';
        }
        if (!in_array($urgency, ['NORMAL', 'URGENT', 'EMERGENCY', ''], true)) {
            $urgency = 'NORMAL';
        }
        $attachName = trim((string) ($data['attachment_name'] ?? ''));
        $attachData = (string) ($data['attachment_data'] ?? '');
        $attachFile = '';
        $attachBytes = '';
        if ($attachName !== '' || $attachData !== '') {
            $safeName = basename(str_replace(["\r", "\n", '"', '\\'], '', $attachName));
            $attachBytes = base64_decode((string) preg_replace('/^data:[^;]+;base64,/', '', $attachData), true);
            if ($safeName === '' || $attachBytes === false || $attachBytes === '') {
                $errors['attachment'] = 'Lampiran tidak sah.';
            } elseif (strlen($attachBytes) > 8 * 1024 * 1024) {
                $errors['attachment'] = 'Saiz lampiran melebihi 8MB.';
            } else {
                $ext = strtolower(pathinfo($safeName, PATHINFO_EXTENSION));
                if (!preg_match('/^[a-z0-9]{1,8}$/', $ext)) {
                    $ext = 'bin';
                }
                $attachFile = 'adu_' . bin2hex(random_bytes(6)) . '.' . $ext;
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat aduan.', 'errors' => $errors], 422);
        }
        do {
            $ref = sprintf('ADUAN/%s/%05d', date('Y'), random_int(0, 99999));
            $check = db()->prepare('SELECT COUNT(*) FROM aduan WHERE ref_no = ?');
            $check->execute([$ref]);
        } while ((int) $check->fetchColumn() > 0);
        db()->prepare(
            "INSERT INTO aduan (status, urgency, type, ref_no, user, pic, date, note) VALUES ('NEW', ?, ?, ?, ?, 0, NOW(), ?)"
        )->execute([
            $urgency,
            $type,
            $ref,
            (int) $actor['id'],
            $title . "\n\n" . $description,
        ]);
        $newId = (int) db()->lastInsertId();
        log_action('aduan', $newId, 'ADD', (int) $actor['id']);
        if ($attachFile !== '') {
            $dir = __DIR__ . '/uploads/aduan';
            if (!is_dir($dir) && !mkdir($dir, 0775, true) && !is_dir($dir)) {
                fail('Penyimpanan lampiran tidak tersedia.', 500);
            }
            if (file_put_contents($dir . '/' . $attachFile, $attachBytes) === false) {
                fail('Lampiran gagal disimpan.', 500);
            }
            db()->prepare(
                "INSERT INTO attachment (table_name, table_id, user, file) VALUES ('aduan', ?, ?, ?)"
            )->execute([$newId, (int) $actor['id'], $attachFile]);
        }
        respond(['ok' => true, 'id' => $newId, 'ref' => $ref]);
    }

    if ($method === 'POST' && $path === '/complaint/update') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        if ($id <= 0) {
            fail('Aduan tidak sah.', 400);
        }
        $check = db()->prepare('SELECT id FROM aduan WHERE id = ?');
        $check->execute([$id]);
        if ($check->fetch() === false) {
            fail('Aduan tidak ditemui.', 404);
        }
        $type = strtoupper(trim((string) ($data['type'] ?? '')));
        $urgency = strtoupper(trim((string) ($data['urgency'] ?? '')));
        $status = strtoupper(trim((string) ($data['status'] ?? '')));
        $pic = (int) ($data['pic'] ?? 0);
        $errors = [];
        if (!in_array($type, ['TERBUKA', 'SYSTEM', 'DISPLIN', 'ORGANISASI'], true)) {
            $errors['type'] = 'Kategori tidak sah.';
        }
        if (!in_array($urgency, ['NORMAL', 'URGENT', 'EMERGENCY', ''], true)) {
            $errors['urgency'] = 'Keutamaan tidak sah.';
        }
        if (!in_array($status, ['NEW', 'ON PROGRESS', 'COMPLETED', 'HOLD'], true)) {
            $errors['status'] = 'Status tidak sah.';
        }
        if ($pic > 0 && user_by_id($pic) === null) {
            $errors['pic'] = 'Pegawai tidak ditemui.';
        } elseif ($pic < 0) {
            $errors['pic'] = 'Pegawai tidak sah.';
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat aduan.', 'errors' => $errors], 422);
        }
        db()->prepare('UPDATE aduan SET type = ?, urgency = ?, status = ?, pic = ? WHERE id = ?')
            ->execute([$type, $urgency, $status, $pic, $id]);
        log_action('aduan', $id, 'EDIT', (int) $actor['id']);
        respond(['ok' => true]);
    }

    if ($method === 'POST' && $path === '/complaint/reply') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        $note = trim((string) ($data['note'] ?? ''));
        if ($id <= 0) {
            fail('Aduan tidak sah.', 400);
        }
        if (mb_strlen($note) < 3) {
            respond([
                'error' => 'Sila semak tindakan.',
                'errors' => ['note' => 'Masukkan catatan tindakan sekurang-kurangnya 3 aksara.'],
            ], 422);
        }
        $check = db()->prepare('SELECT id FROM aduan WHERE id = ?');
        $check->execute([$id]);
        if ($check->fetch() === false) {
            fail('Aduan tidak ditemui.', 404);
        }
        db()->prepare('INSERT INTO aduan_reply (aduan, user, note) VALUES (?, ?, ?)')
            ->execute([$id, (int) $actor['id'], $note]);
        $replyId = (int) db()->lastInsertId();
        log_action('aduan_reply', $replyId, 'ADD', (int) $actor['id']);
        respond(['ok' => true, 'id' => $replyId]);
    }

    if ($method === 'GET' && $path === '/users') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses senarai pengguna.', 403);
        }
        $baseWhere = [];
        $baseParams = [];
        $q = trim((string) ($_GET['q'] ?? ''));
        if ($q !== '') {
            $baseWhere[] = '(u.name LIKE ? OR u.mykad LIKE ?)';
            $like = '%' . $q . '%';
            array_push($baseParams, $like, $like);
        }
        $type = (string) ($_GET['type'] ?? '');
        if (in_array($type, ['ADMIN', 'AHLI', 'MANAGER', 'STAFF'], true)) {
            $baseWhere[] = 'u.type = ?';
            $baseParams[] = $type;
        }
        if ((string) ($_GET['team'] ?? '') === '1') {
            $baseWhere[] = "u.type IN ('ADMIN', 'MANAGER', 'STAFF')";
        }
        if ((string) ($_GET['free'] ?? '') === '1') {
            $baseWhere[] = "NOT EXISTS (SELECT 1 FROM lokaliti_people lp3
                          JOIN role r3 ON r3.id = lp3.role
                         WHERE lp3.user = u.id AND r3.name <> 'AHLI' AND "
                . membership_current_sql('lp3') . ')';
        }
        $scopeId = request_scope_id();
        if ($scopeId > 0) {
            $scopeIds = lokaliti_descendant_ids($scopeId);
            if ($scopeIds === []) {
                $baseWhere[] = '1 = 0';
            } else {
                $baseWhere[] = "u.id IN (SELECT lp4.user FROM lokaliti_people lp4
                                     WHERE lp4.status IN ('ACTIVE', 'WAITING') AND lp4.lokaliti IN ("
                    . implode(',', array_fill(0, count($scopeIds), '?')) . '))';
                array_push($baseParams, ...$scopeIds);
            }
        }
        $where = $baseWhere;
        $params = $baseParams;
        $status = (string) ($_GET['status'] ?? '');
        if ($status === 'TRANSFER') {
            $where[] = "EXISTS (SELECT 1 FROM lokaliti_people lpt
                          WHERE lpt.user = u.id
                            AND lpt.date_apply_transfer IS NOT NULL
                            AND lpt.date_apply_transfer <> '0000-00-00 00:00:00')";
        } elseif ($status === 'BERHENTI') {
            $where[] = "EXISTS (SELECT 1 FROM lokaliti_people lpb
                          WHERE lpb.user = u.id
                            AND lpb.date_apply_berhenti IS NOT NULL
                            AND lpb.date_apply_berhenti <> '0000-00-00 00:00:00')";
        } elseif (in_array($status, ['ACTIVE', 'WAITING', 'HOLD'], true)) {
            $where[] = 'u.status = ?';
            $params[] = $status;
        } elseif ($status === 'INACTIVE') {
            $where[] = "u.status = ''";
        }
        $perPage = (int) ($_GET['per_page'] ?? 0);
        $page = max(1, (int) ($_GET['page'] ?? 1));
        if ($perPage > 0) {
            $perPage = max(1, min($perPage, 500));
            $limitSql = ' LIMIT ' . $perPage . ' OFFSET ' . (($page - 1) * $perPage);
        } else {
            $limit = (int) ($_GET['limit'] ?? 200);
            $limit = max(1, min($limit, 500));
            $limitSql = ' LIMIT ' . $limit;
        }

        $sql = 'SELECT u.*,
                       (SELECT l.name FROM lokaliti_people lp2
                          JOIN lokaliti l ON l.id = lp2.lokaliti
                          JOIN lokaliti_type lt2 ON lt2.id = l.type
                         WHERE lp2.user = u.id AND lp2.status = \'ACTIVE\' AND lt2.name = \'KAWASAN\'
                         ORDER BY lp2.id DESC LIMIT 1) AS kawasan_name,
                       (SELECT lt2.name FROM lokaliti_people lp2
                          JOIN lokaliti l ON l.id = lp2.lokaliti
                          JOIN lokaliti_type lt2 ON lt2.id = l.type
                         WHERE lp2.user = u.id AND lp2.status = \'ACTIVE\' AND lt2.name = \'KAWASAN\'
                         ORDER BY lp2.id DESC LIMIT 1) AS kawasan_type,
                       (SELECT COALESCE(f.name, \'\') FROM user_fees uf
                          LEFT JOIN fees f ON f.id = uf.fees
                         WHERE uf.user = u.id
                         ORDER BY uf.date DESC, uf.id DESC LIMIT 1) AS fee_name,
                       (SELECT uf.rm FROM user_fees uf
                         WHERE uf.user = u.id
                         ORDER BY uf.date DESC, uf.id DESC LIMIT 1) AS fee_rm,
                       (SELECT uf.date FROM user_fees uf
                         WHERE uf.user = u.id
                         ORDER BY uf.date DESC, uf.id DESC LIMIT 1) AS fee_date,
                       (SELECT l.name FROM lokaliti_people lpw
                          JOIN lokaliti l ON l.id = lpw.lokaliti
                         WHERE lpw.user = u.id
                           AND lpw.date_apply_transfer IS NOT NULL
                           AND lpw.date_apply_transfer <> \'0000-00-00 00:00:00\'
                         ORDER BY lpw.id DESC LIMIT 1) AS transfer_name,
                       (SELECT lt.name FROM lokaliti_people lpw
                          JOIN lokaliti l ON l.id = lpw.lokaliti
                          LEFT JOIN lokaliti_type lt ON lt.id = l.type
                         WHERE lpw.user = u.id
                           AND lpw.date_apply_transfer IS NOT NULL
                           AND lpw.date_apply_transfer <> \'0000-00-00 00:00:00\'
                         ORDER BY lpw.id DESC LIMIT 1) AS transfer_type,
                       (SELECT DATE_FORMAT(lpw.date_apply_transfer, \'%Y-%m-%d\') FROM lokaliti_people lpw
                         WHERE lpw.user = u.id
                           AND lpw.date_apply_transfer IS NOT NULL
                           AND lpw.date_apply_transfer <> \'0000-00-00 00:00:00\'
                         ORDER BY lpw.id DESC LIMIT 1) AS transfer_date,
                       (SELECT lpw.excuse_transfer FROM lokaliti_people lpw
                         WHERE lpw.user = u.id
                           AND lpw.date_apply_transfer IS NOT NULL
                           AND lpw.date_apply_transfer <> \'0000-00-00 00:00:00\'
                         ORDER BY lpw.id DESC LIMIT 1) AS transfer_excuse,
                       (SELECT DATE_FORMAT(lpb.date_apply_berhenti, \'%Y-%m-%d\') FROM lokaliti_people lpb
                         WHERE lpb.user = u.id
                           AND lpb.date_apply_berhenti IS NOT NULL
                           AND lpb.date_apply_berhenti <> \'0000-00-00 00:00:00\'
                         ORDER BY lpb.id DESC LIMIT 1) AS berhenti_date,
                       (SELECT lpb.excuse_berhenti FROM lokaliti_people lpb
                         WHERE lpb.user = u.id
                           AND lpb.date_apply_berhenti IS NOT NULL
                           AND lpb.date_apply_berhenti <> \'0000-00-00 00:00:00\'
                         ORDER BY lpb.id DESC LIMIT 1) AS berhenti_excuse
                  FROM (' . user_select() . ') u';
        if ($where) {
            $sql .= ' WHERE ' . implode(' AND ', $where);
        }
        $sql .= ' ORDER BY u.name' . $limitSql;

        $stmt = db()->prepare($sql);
        $stmt->execute($params);
        $response = ['users' => $stmt->fetchAll()];
        if ($perPage > 0) {
            $baseSql = 'SELECT u.status, COUNT(*) AS c FROM user u';
            if ($baseWhere) {
                $baseSql .= ' WHERE ' . implode(' AND ', $baseWhere);
            }
            $baseSql .= ' GROUP BY u.status';
            $cStmt = db()->prepare($baseSql);
            $cStmt->execute($baseParams);
            $counts = ['ALL' => 0, 'ACTIVE' => 0, 'WAITING' => 0, 'HOLD' => 0, 'INACTIVE' => 0, 'TRANSFER' => 0, 'BERHENTI' => 0];
            foreach ($cStmt->fetchAll() as $row) {
                $c = (int) $row['c'];
                $st = trim((string) $row['status']);
                $counts['ALL'] += $c;
                $key = $st === '' ? 'INACTIVE' : $st;
                $counts[$key] = ($counts[$key] ?? 0) + $c;
            }
            $pendingCounts = [
                'TRANSFER' => 'date_apply_transfer',
                'BERHENTI' => 'date_apply_berhenti',
            ];
            foreach ($pendingCounts as $key => $col) {
                $pendingSql = 'SELECT COUNT(*) FROM (' . user_select() . ') u';
                $pendingWhere = $baseWhere;
                $pendingWhere[] = "EXISTS (SELECT 1 FROM lokaliti_people lpp
                                      WHERE lpp.user = u.id
                                        AND lpp.$col IS NOT NULL
                                        AND lpp.$col <> '0000-00-00 00:00:00')";
                $pendingSql .= ' WHERE ' . implode(' AND ', $pendingWhere);
                $pStmt = db()->prepare($pendingSql);
                $pStmt->execute($baseParams);
                $counts[$key] = (int) $pStmt->fetchColumn();
            }
            $countSql = 'SELECT COUNT(*) FROM user u';
            if ($where) {
                $countSql .= ' WHERE ' . implode(' AND ', $where);
            }
            $tStmt = db()->prepare($countSql);
            $tStmt->execute($params);
            $response['total'] = (int) $tStmt->fetchColumn();
            $response['counts'] = $counts;
        }
        respond($response);
    }

    if ($method === 'GET' && count($segments) === 2 && $segments[0] === 'users' && ctype_digit($segments[1])) {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses rekod pengguna ini.', 403);
        }
        $user = user_by_id((int) $segments[1]);
        if ($user === null) {
            fail('Ahli tidak ditemui.', 404);
        }
        respond(['user' => $user]);
    }

    if ($method === 'POST' && $path === '/users/create') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $name = mb_strtoupper(trim((string) ($data['name'] ?? '')), 'UTF-8');
        $email = strtolower(trim((string) ($data['email'] ?? '')));
        $telRaw = trim((string) ($data['tel'] ?? ''));
        $type = strtoupper(trim((string) ($data['type'] ?? '')));
        $password = (string) ($data['password'] ?? '');

        $errors = [];
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama penuh pengguna.';
        } elseif (mb_strlen($name) > 50) {
            $errors['name'] = 'Nama pengguna terlalu panjang.';
        }
        if (!filter_var($email, FILTER_VALIDATE_EMAIL) || mb_strlen($email) > 50) {
            $errors['email'] = 'Masukkan alamat e-mel yang sah.';
        }
        $telDigits = preg_replace('/\D/', '', $telRaw);
        if (str_starts_with($telDigits, '60')) {
            $telDigits = substr($telDigits, 2);
        }
        if (str_starts_with($telDigits, '0')) {
            $telDigits = substr($telDigits, 1);
        }
        if (strlen($telDigits) < 9 || strlen($telDigits) > 10) {
            $errors['tel'] = 'Masukkan nombor telefon yang sah tanpa -.';
        }
        if (!in_array($type, ACTIVITY_MANAGEMENT_TYPES, true)) {
            $errors['type'] = 'Pilih peranan pengguna.';
        }
        if (strlen($password) < 6) {
            $errors['password'] = 'Kata laluan sekurang-kurangnya 6 aksara.';
        }
        if (!isset($errors['email'])) {
            $dup = db()->prepare('SELECT id FROM user WHERE LOWER(email) = ? LIMIT 1');
            $dup->execute([$email]);
            if ($dup->fetch()) {
                respond([
                    'error' => 'E-mel ini telah didaftarkan.',
                    'errors' => ['email' => 'E-mel ini telah didaftarkan.'],
                ], 409);
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat pengguna.', 'errors' => $errors], 422);
        }

        $stateId = (int) ($actor['state_id'] ?? 0);
        $stateStmt = db()->prepare('SELECT code FROM state WHERE id = ? LIMIT 1');
        $stateStmt->execute([$stateId]);
        $stateCode = (string) $stateStmt->fetchColumn();
        if ($stateCode === '') {
            $firstState = db()->query('SELECT id, code FROM state ORDER BY id LIMIT 1')->fetch();
            $stateId = (int) ($firstState['id'] ?? 0);
            $stateCode = (string) ($firstState['code'] ?? '01');
        }

        $pdo = db();
        $pdo->beginTransaction();
        try {
            $lock = $pdo->prepare('SELECT ref_no FROM user WHERE ref_no LIKE ? FOR UPDATE');
            $lock->execute([$stateCode . '%']);
            $next = 1;
            foreach ($lock->fetchAll() as $row) {
                $suffix = substr((string) $row['ref_no'], strlen($stateCode));
                if ($suffix !== '' && ctype_digit($suffix)) {
                    $next = max($next, ((int) $suffix) + 1);
                }
            }
            $refNo = $stateCode . str_pad((string) $next, 8, '0', STR_PAD_LEFT);
            $insert = $pdo->prepare(
                "INSERT INTO user (status, ref_no, type, mykad, email, tel, passw, name, address, state, avatar, date_approve, approver)
                 VALUES ('ACTIVE', ?, ?, '000000000000', ?, ?, ?, ?, 'Ibu Pejabat MYAMANAH', ?, 'user_avatar.webp', NOW(), ?)"
            );
            $insert->execute([
                $refNo,
                $type,
                $email,
                '+60' . $telDigits,
                password_hash($password, PASSWORD_DEFAULT),
                $name,
                $stateId,
                (int) $actor['id'],
            ]);
            $newId = (int) $pdo->lastInsertId();
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('user', $newId, 'ADD', (int) $actor['id']);
        respond(['user' => user_by_id($newId)], 201);
    }

    if ($method === 'POST' && $path === '/users/reset-password') {
        $data = body();
        $actor = system_admin_user((int) ($data['user'] ?? 0));
        $target = user_by_id((int) ($data['target'] ?? 0));
        if ($target === null) {
            fail('Pengguna tidak ditemui.', 404);
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Kata laluan tidak sah.', 'errors' => ['password' => $passError]], 422);
        }

        $targetId = (int) $target['id'];
        $targetName = (string) ($target['name'] ?? '');
        $to = trim((string) ($target['email'] ?? ''));
        $newPassword = system_reset_password();

        $pdo = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare('UPDATE user SET passw = ? WHERE id = ?')
                ->execute([password_hash($newPassword, PASSWORD_DEFAULT), $targetId]);
            $title = 'Kata Laluan Ditetapkan Semula';
            $note = 'Kata laluan akaun anda telah ditetapkan semula oleh pentadbir sistem pada '
                . date('d/m/Y H:i')
                . '. Kata laluan baharu telah dihantar ke e-mel berdaftar anda. Sila log masuk dan tukar kata laluan anda selepas itu.';
            $refNo = 'NOTI/' . date('Ymd') . '/' . str_pad((string) random_int(0, 99999), 5, '0', STR_PAD_LEFT);
            $pdo->prepare('INSERT INTO noti (ref_no, type, title, note, reg_user) VALUES (?, ?, ?, ?, ?)')
                ->execute([$refNo, 'SYSTEM', $title, $note, (int) $actor['id']]);
            $notiId = (int) $pdo->lastInsertId();
            $pdo->prepare('INSERT INTO noti_send (noti, user) VALUES (?, ?)')
                ->execute([$notiId, $targetId]);
            if (noti_push_ready()) {
                $pdo->prepare('INSERT INTO noti_push (user, noti, title, body) VALUES (?, ?, ?, ?)')
                    ->execute([
                        $targetId,
                        $notiId,
                        $title,
                        'Kata laluan akaun anda telah ditetapkan semula. Sila semak e-mel berdaftar untuk kata laluan baharu.',
                    ]);
            }
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }

        $emailSent = false;
        if ($to !== '' && filter_var($to, FILTER_VALIDATE_EMAIL)) {
            $row = db()->query(
                'SELECT smtp_host, smtp_port, smtp_email, smtp_passw, owner_email
                 FROM project ORDER BY id LIMIT 1'
            )->fetch();
            $safe = static fn(string $v): string => htmlspecialchars($v, ENT_QUOTES, 'UTF-8');
            $mailBody = "Salam sejahtera, {$targetName}.\r\n\r\n"
                . "Kata laluan akaun MYAMANAH anda telah ditetapkan semula oleh pentadbir sistem.\r\n\r\n"
                . "E-mel log masuk  : {$to}\r\n"
                . "Kata laluan baharu: {$newPassword}\r\n\r\n"
                . "Sila log masuk dan tukar kata laluan anda selepas ini. "
                . "Jika anda tidak meminta penetapan semula ini, sila hubungi pentadbir sistem dengan segera.\r\n\r\n"
                . "MYAMANAH";
            $mailHtml = '<div style="background:#f6f7fa;padding:28px 12px;font-family:Arial,Helvetica,sans-serif;color:#0d1526;">'
                . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:600px;margin:0 auto;background:#ffffff;border-radius:16px;overflow:hidden;border:1px solid #e9ecf2;">'
                . '<tr><td style="background:#f7921f;padding:22px 28px;color:#ffffff;">'
                . '<div style="font-size:12px;letter-spacing:2px;text-transform:uppercase;opacity:.9;">Tetapan Semula Kata Laluan</div>'
                . '<div style="font-size:24px;font-weight:700;margin-top:4px;">MYAMANAH</div>'
                . '</td></tr>'
                . '<tr><td style="padding:28px;">'
                . '<p style="margin:0 0 12px;font-size:15px;">Salam sejahtera, <strong>' . $safe($targetName) . '</strong>.</p>'
                . '<p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#344054;">Kata laluan akaun anda telah ditetapkan semula oleh pentadbir sistem. '
                . 'Gunakan maklumat di bawah untuk log masuk.</p>'
                . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#fff9f2;border:1px solid #ffe3c2;border-radius:12px;font-size:13px;">'
                . '<tr><td style="padding:14px 16px;color:#667085;">E-mel log masuk</td><td style="padding:14px 16px;font-weight:700;">' . $safe($to) . '</td></tr>'
                . '<tr><td style="padding:0 16px 14px;color:#667085;">Kata laluan baharu</td><td style="padding:0 16px 14px;font-weight:700;letter-spacing:1px;">' . $safe($newPassword) . '</td></tr>'
                . '</table>'
                . '<p style="margin:18px 0 0;font-size:12px;line-height:1.6;color:#667085;">Sila log masuk dan tukar kata laluan anda selepas ini. '
                . 'Jika anda tidak meminta penetapan semula ini, sila hubungi pentadbir sistem dengan segera.</p>'
                . '</td></tr>'
                . '<tr><td style="background:#f6f7fa;padding:16px 28px;font-size:11px;color:#98a2b3;">E-mel ini dijana secara automatik oleh MYAMANAH.</td></tr>'
                . '</table></div>';
            require_once __DIR__ . '/mailer.php';
            try {
                smtp_send_mail(
                    [
                        'host' => (string) ($row['smtp_host'] ?? ''),
                        'port' => (int) ($row['smtp_port'] ?? 0),
                        'user' => (string) ($row['smtp_email'] ?? ''),
                        'pass' => (string) ($row['smtp_passw'] ?? ''),
                    ],
                    $to,
                    'Kata Laluan MYAMANAH Ditetapkan Semula',
                    $mailBody,
                    (string) ($row['owner_email'] ?? ''),
                    $mailHtml
                );
                $emailSent = true;
            } catch (Throwable $mailError) {
                error_log('[myamanah-reset-mail] ' . $mailError->getMessage());
            }
        }

        log_action('user', $targetId, 'EDIT', (int) $actor['id']);
        respond([
            'ok' => true,
            'email' => $to,
            'email_sent' => $emailSent,
            'password' => $emailSent ? '' : $newPassword,
        ]);
    }

    if ($method === 'POST' && $path === '/users/status') {
        $data = body();
        $actor = user_by_id((int) ($data['user'] ?? 0));
        if ($actor === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if (!in_array((string) $actor['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
            fail('Anda tiada kebenaran mengesahkan keahlian.', 403);
        }
        $action = strtoupper(trim((string) ($data['action'] ?? '')));
        if (!in_array($action, ['APPROVE', 'DECLINE'], true)) {
            fail('Tindakan tidak sah.', 422);
        }
        $ids = [];
        foreach ((array) ($data['ids'] ?? []) as $id) {
            if ((int) $id > 0) {
                $ids[] = (int) $id;
            }
        }
        $ids = array_values(array_unique($ids));
        if (!$ids) {
            fail('Pilih sekurang-kurangnya seorang ahli.', 422);
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Kata laluan tidak sah.', 'errors' => ['password' => $passError]], 422);
        }
        $newStatus = $action === 'APPROVE' ? 'ACTIVE' : 'HOLD';
        $placeholders = implode(',', array_fill(0, count($ids), '?'));
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $stmt = $pdo->prepare(
                "UPDATE user SET status = ?, date_approve = NOW(), approver = ? WHERE id IN ($placeholders)"
            );
            $stmt->execute(array_merge([$newStatus, (int) $actor['id']], $ids));
            $lpStmt = $pdo->prepare(
                "UPDATE lokaliti_people SET status = ?
                  WHERE user IN ($placeholders)
                    AND status = 'WAITING'
                    AND (date_apply_transfer IS NULL OR date_apply_transfer = '0000-00-00 00:00:00')
                    AND (date_apply_berhenti IS NULL OR date_apply_berhenti = '0000-00-00 00:00:00')"
            );
            $lpStmt->execute(array_merge([$newStatus === 'ACTIVE' ? 'ACTIVE' : 'DECLINE'], $ids));
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('user', $ids[0], 'EDIT', (int) $actor['id']);
        respond(['ok' => true, 'updated' => $stmt->rowCount(), 'status' => $newStatus]);
    }

    if ($method === 'POST' && $path === '/users/apply') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $memberId = (int) ($data['id'] ?? 0);
        if ($memberId <= 0 || user_by_id($memberId) === null) {
            fail('Ahli tidak ditemui.', 404);
        }
        $type = strtoupper(trim((string) ($data['type'] ?? '')));
        if (!in_array($type, ['TRANSFER', 'BERHENTI'], true)) {
            fail('Jenis permohonan tidak sah.', 422);
        }
        $excuse = trim((string) ($data['excuse'] ?? ''));
        $errors = [];
        if ($excuse === '') {
            $errors['excuse'] = $type === 'TRANSFER'
                ? 'Masukkan alasan pertukaran.'
                : 'Masukkan alasan berhenti keahlian.';
        } elseif (mb_strlen($excuse) > 500) {
            $errors['excuse'] = 'Alasan terlalu panjang (maksimum 500 aksara).';
        }
        $pdo = db();
        $activeStmt = $pdo->prepare(
            "SELECT lokaliti, role FROM lokaliti_people WHERE user = ? AND status = 'ACTIVE' ORDER BY id DESC"
        );
        $activeStmt->execute([$memberId]);
        $activeRows = $activeStmt->fetchAll();
        if ($type === 'TRANSFER') {
            $targetId = (int) ($data['lokaliti'] ?? 0);
            if ($targetId <= 0) {
                $errors['lokaliti'] = 'Pilih pertubuhan baharu.';
            } else {
                $lokalitiStmt = $pdo->prepare('SELECT id FROM lokaliti WHERE id = ? LIMIT 1');
                $lokalitiStmt->execute([$targetId]);
                if (!$lokalitiStmt->fetchColumn()) {
                    $errors['lokaliti'] = 'Pertubuhan tidak ditemui.';
                }
            }
            if ($targetId > 0) {
                foreach ($activeRows as $row) {
                    if ((int) $row['lokaliti'] === $targetId) {
                        $errors['lokaliti'] = 'Ahli sudah menjadi ahli pertubuhan ini.';
                        break;
                    }
                }
            }
            if ($errors) {
                respond(['error' => 'Sila semak maklumat permohonan.', 'errors' => $errors], 422);
            }
            $roleId = (int) ($activeRows[0]['role'] ?? 0);
            if ($roleId <= 0) {
                $roleStmt = $pdo->prepare('SELECT role FROM lokaliti_people WHERE user = ? ORDER BY id DESC LIMIT 1');
                $roleStmt->execute([$memberId]);
                $roleId = (int) ($roleStmt->fetchColumn() ?: 0);
            }
            if ($roleId <= 0) {
                $roleId = (int) ($pdo->query("SELECT id FROM role WHERE iso = 'AHLI' LIMIT 1")->fetchColumn() ?: 0);
            }
            $pendingStmt = $pdo->prepare(
                "SELECT id FROM lokaliti_people
                  WHERE user = ? AND status = 'WAITING'
                    AND date_apply_transfer IS NOT NULL
                    AND date_apply_transfer <> '0000-00-00 00:00:00'
                  ORDER BY id DESC LIMIT 1"
            );
            $pendingStmt->execute([$memberId]);
            $pendingId = (int) ($pendingStmt->fetchColumn() ?: 0);
            if ($pendingId > 0) {
                $pdo->prepare(
                    'UPDATE lokaliti_people
                        SET lokaliti = ?, role = ?, excuse_transfer = ?, date_apply_transfer = NOW()
                      WHERE id = ?'
                )->execute([$targetId, $roleId, $excuse, $pendingId]);
                $rowId = $pendingId;
                $action = 'EDIT';
            } else {
                $pdo->prepare(
                    "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_transfer, excuse_berhenti, date_apply_transfer)
                     VALUES ('WAITING', ?, ?, ?, ?, '', NOW())"
                )->execute([$targetId, $memberId, $roleId, $excuse]);
                $rowId = (int) $pdo->lastInsertId();
                $action = 'ADD';
            }
            log_action('lokaliti_people', $rowId, $action, (int) $actor['id']);
            respond(['ok' => true, 'id' => $rowId]);
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat permohonan.', 'errors' => $errors], 422);
        }
        $lokalitiId = (int) ($activeRows[0]['lokaliti'] ?? 0);
        $roleId = (int) ($activeRows[0]['role'] ?? 0);
        if ($lokalitiId <= 0 || $roleId <= 0) {
            $latestStmt = $pdo->prepare(
                'SELECT lokaliti, role FROM lokaliti_people WHERE user = ? ORDER BY id DESC LIMIT 1'
            );
            $latestStmt->execute([$memberId]);
            $latest = $latestStmt->fetch();
            $lokalitiId = $lokalitiId > 0 ? $lokalitiId : (int) ($latest['lokaliti'] ?? 0);
            $roleId = $roleId > 0 ? $roleId : (int) ($latest['role'] ?? 0);
        }
        if ($lokalitiId <= 0) {
            fail('Ahli tiada rekod pertubuhan.', 422);
        }
        if ($roleId <= 0) {
            $roleId = (int) ($pdo->query("SELECT id FROM role WHERE iso = 'AHLI' LIMIT 1")->fetchColumn() ?: 0);
        }
        $pendingStmt = $pdo->prepare(
            "SELECT id FROM lokaliti_people
              WHERE user = ? AND status = 'WAITING'
                AND date_apply_berhenti IS NOT NULL
                AND date_apply_berhenti <> '0000-00-00 00:00:00'
              ORDER BY id DESC LIMIT 1"
        );
        $pendingStmt->execute([$memberId]);
        $pendingId = (int) ($pendingStmt->fetchColumn() ?: 0);
        if ($pendingId > 0) {
            $pdo->prepare(
                'UPDATE lokaliti_people
                    SET excuse_berhenti = ?, date_apply_berhenti = NOW()
                  WHERE id = ?'
            )->execute([$excuse, $pendingId]);
            $rowId = $pendingId;
            $action = 'EDIT';
        } else {
            $pdo->prepare(
                "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_berhenti, date_apply_berhenti)
                 VALUES ('WAITING', ?, ?, ?, ?, NOW())"
            )->execute([$lokalitiId, $memberId, $roleId, $excuse]);
            $rowId = (int) $pdo->lastInsertId();
            $action = 'ADD';
        }
        log_action('lokaliti_people', $rowId, $action, (int) $actor['id']);
        respond(['ok' => true, 'id' => $rowId]);
    }

    if ($method === 'POST' && $path === '/users/application') {
        $data = body();
        $actor = user_by_id((int) ($data['user'] ?? 0));
        if ($actor === null) {
            fail('Akaun tidak ditemui.', 404);
        }
        if (!in_array((string) $actor['type'], ACTIVITY_MANAGEMENT_TYPES, true)) {
            fail('Anda tiada kebenaran mengesahkan permohonan.', 403);
        }
        $type = strtoupper(trim((string) ($data['type'] ?? '')));
        if (!in_array($type, ['TRANSFER', 'BERHENTI'], true)) {
            fail('Jenis permohonan tidak sah.', 422);
        }
        $action = strtoupper(trim((string) ($data['action'] ?? '')));
        if (!in_array($action, ['APPROVE', 'DECLINE'], true)) {
            fail('Tindakan tidak sah.', 422);
        }
        $ids = [];
        foreach ((array) ($data['ids'] ?? []) as $id) {
            if ((int) $id > 0) {
                $ids[] = (int) $id;
            }
        }
        $ids = array_values(array_unique($ids));
        if (!$ids) {
            fail('Pilih sekurang-kurangnya seorang ahli.', 422);
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Kata laluan tidak sah.', 'errors' => ['password' => $passError]], 422);
        }
        $pdo = db();
        $updated = 0;
        $pdo->beginTransaction();
        try {
            if ($type === 'TRANSFER') {
                $rowStatus = $action === 'APPROVE' ? 'ACTIVE' : 'DECLINE';
                $stmt = $pdo->prepare(
                    "UPDATE lokaliti_people
                        SET status = ?, date_approve_transfer = NOW()
                      WHERE user = ? AND status = 'WAITING'
                        AND date_apply_transfer IS NOT NULL
                        AND date_apply_transfer <> '0000-00-00 00:00:00'"
                );
                foreach ($ids as $id) {
                    $stmt->execute([$rowStatus, $id]);
                    $updated += $stmt->rowCount();
                }
            } elseif ($action === 'APPROVE') {
                $stmt = $pdo->prepare(
                    "UPDATE lokaliti_people
                        SET status = '', date_approve_berhenti = NOW()
                      WHERE user = ? AND status = 'WAITING'
                        AND date_apply_berhenti IS NOT NULL
                        AND date_apply_berhenti <> '0000-00-00 00:00:00'"
                );
                $endStmt = $pdo->prepare("UPDATE lokaliti_people SET status = '' WHERE user = ? AND status = 'ACTIVE'");
                $userStmt = $pdo->prepare("UPDATE user SET status = '' WHERE id = ?");
                foreach ($ids as $id) {
                    $stmt->execute([$id]);
                    $updated += $stmt->rowCount();
                    $endStmt->execute([$id]);
                    $userStmt->execute([$id]);
                }
            } else {
                $stmt = $pdo->prepare(
                    "UPDATE lokaliti_people
                        SET status = 'DECLINE', date_approve_berhenti = NOW()
                      WHERE user = ? AND status = 'WAITING'
                        AND date_apply_berhenti IS NOT NULL
                        AND date_apply_berhenti <> '0000-00-00 00:00:00'"
                );
                foreach ($ids as $id) {
                    $stmt->execute([$id]);
                    $updated += $stmt->rowCount();
                }
            }
            $pdo->commit();
        } catch (Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
        log_action('lokaliti_people', $ids[0], 'EDIT', (int) $actor['id']);
        respond(['ok' => true, 'updated' => $updated]);
    }

    if ($method === 'POST' && $path === '/users/update') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        if ($id <= 0 || user_by_id($id) === null) {
            fail('Ahli tidak ditemui.', 404);
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Sila semak kata laluan anda.', 'errors' => ['password' => $passError]], 422);
        }
        $name = mb_strtoupper(trim((string) ($data['name'] ?? '')), 'UTF-8');
        $email = strtolower(trim((string) ($data['email'] ?? '')));
        $telRaw = trim((string) ($data['tel'] ?? ''));
        $address = trim((string) ($data['address'] ?? ''));
        $mykadRaw = trim((string) ($data['mykad'] ?? ''));
        $stateId = (int) ($data['state'] ?? 0);
        $errors = [];
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama penuh.';
        }
        if (!filter_var($email, FILTER_VALIDATE_EMAIL) || !preg_match('/@gmail\.com$/', $email)) {
            $errors['email'] = 'Guna alamat e-mel @gmail.com sahaja.';
        }
        $telDigits = preg_replace('/\D/', '', $telRaw);
        if (str_starts_with($telDigits, '60')) {
            $telDigits = substr($telDigits, 2);
        }
        if (str_starts_with($telDigits, '0')) {
            $telDigits = substr($telDigits, 1);
        }
        if (strlen($telDigits) < 9 || strlen($telDigits) > 10) {
            $errors['tel'] = 'Masukkan nombor telefon yang sah tanpa -.';
        }
        if ($address !== '' && mb_strlen($address) < 5) {
            $errors['address'] = 'Masukkan alamat.';
        }
        $mykadDigits = preg_replace('/\D/', '', $mykadRaw);
        if (strlen($mykadDigits) !== 12) {
            $errors['mykad'] = 'Masukkan 12 digit MyKad tanpa -.';
        }
        $stateRow = null;
        if ($stateId > 0) {
            $stateStmt = db()->prepare('SELECT id, code, name FROM state WHERE id = ? LIMIT 1');
            $stateStmt->execute([$stateId]);
            $stateRow = $stateStmt->fetch();
        }
        if (!$stateRow) {
            $errors['state'] = 'Pilih negeri yang sah.';
        }
        if (!$errors) {
            $dup = db()->prepare('SELECT id FROM user WHERE LOWER(email) = LOWER(?) AND id <> ? LIMIT 1');
            $dup->execute([$email, $id]);
            if ($dup->fetch()) {
                $errors['email'] = 'E-mel ini telah digunakan oleh akaun lain.';
            }
            $dupIc = db()->prepare(
                "SELECT id FROM user WHERE REPLACE(REPLACE(mykad, '-', ''), ' ', '') = ? AND id <> ? LIMIT 1"
            );
            $dupIc->execute([$mykadDigits, $id]);
            if ($dupIc->fetch()) {
                $errors['mykad'] = 'MyKad ini telah digunakan oleh akaun lain.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat ahli.', 'errors' => $errors], 422);
        }
        $existing = user_by_id($id);
        $mykad = (string) ($existing['mykad'] ?? '');
        if (preg_replace('/\D/', '', $mykad) !== $mykadDigits) {
            $mykad = $mykadDigits;
        }
        db()->prepare('UPDATE user SET name = ?, email = ?, tel = ?, mykad = ?, state = ?, address = ? WHERE id = ?')
            ->execute([$name, $email, '+60' . $telDigits, $mykad, (int) $stateRow['id'], $address, $id]);
        log_action('user', $id, 'EDIT', (int) $actor['id']);
        respond(['user' => user_by_id($id)]);
    }

    if ($method === 'POST' && $path === '/users/email') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        $target = $id > 0 ? user_by_id($id) : null;
        if ($target === null) {
            fail('Ahli tidak ditemui.', 404);
        }
        $subject = preg_replace('/[\r\n]+/', ' ', trim((string) ($data['subject'] ?? '')));
        $message = trim((string) ($data['message'] ?? ''));
        $attachmentName = trim((string) ($data['attachment_name'] ?? ''));
        $attachmentMime = trim((string) ($data['attachment_mime'] ?? ''));
        $attachmentData = (string) ($data['attachment_data'] ?? '');
        $errors = [];
        if (mb_strlen($subject) < 3) {
            $errors['subject'] = 'Masukkan tajuk e-mel.';
        }
        if (mb_strlen($message) < 10) {
            $errors['message'] = 'Mesej sekurang-kurangnya 10 aksara.';
        }
        $attachment = null;
        if ($attachmentName !== '' || $attachmentData !== '') {
            $safeName = basename(str_replace(["\r", "\n", '"', '\\'], '', $attachmentName));
            $bytes = base64_decode((string) preg_replace('/^data:[^;]+;base64,/', '', $attachmentData), true);
            if ($safeName === '' || $bytes === false || $bytes === '') {
                $errors['attachment'] = 'Lampiran tidak sah.';
            } elseif (strlen($bytes) > 8 * 1024 * 1024) {
                $errors['attachment'] = 'Saiz lampiran melebihi 8MB.';
            } else {
                if (!preg_match('#^[a-z0-9.+-]+/[a-z0-9.+-]+$#i', $attachmentMime)) {
                    $attachmentMime = 'application/octet-stream';
                }
                $attachment = ['name' => $safeName, 'mime' => $attachmentMime, 'data' => $bytes];
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak e-mel anda.', 'errors' => $errors], 422);
        }
        $to = trim((string) ($target['email'] ?? ''));
        if (!filter_var($to, FILTER_VALIDATE_EMAIL)) {
            fail('Ahli tiada alamat e-mel yang sah.', 422);
        }
        $row = db()->query(
            'SELECT smtp_host, smtp_port, smtp_email, smtp_passw
             FROM project ORDER BY id LIMIT 1'
        )->fetch();
        $bodyText = "E-mel daripada urus setia MYAMANAH.\r\n\r\n"
            . 'Kepada : ' . (string) ($target['name'] ?? '') . "\r\n"
            . 'Masa   : ' . date('d/m/Y H:i') . "\r\n\r\n"
            . "{$message}\r\n\r\n"
            . 'Dihantar oleh: ' . (string) ($actor['name'] ?? '') . "\r\n";
        require_once __DIR__ . '/mailer.php';
        try {
            smtp_send_mail(
                [
                    'host' => (string) ($row['smtp_host'] ?? ''),
                    'port' => (int) ($row['smtp_port'] ?? 0),
                    'user' => (string) ($row['smtp_email'] ?? ''),
                    'pass' => (string) ($row['smtp_passw'] ?? ''),
                ],
                $to,
                $subject,
                $bodyText,
                (string) ($actor['email'] ?? ''),
                '',
                $attachment === null ? [] : [$attachment]
            );
        } catch (Throwable $mailError) {
            error_log('[myamanah-user-email] ' . $mailError->getMessage());
            fail('E-mel tidak dapat dihantar buat masa ini. Sila cuba lagi.', 500);
        }
        respond(['message' => 'E-mel telah dihantar kepada ' . $to . '.']);
    }

    if ($method === 'POST' && $path === '/users/avatar') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        if ($id <= 0 || user_by_id($id) === null) {
            fail('Ahli tidak ditemui.', 404);
        }
        $raw = trim((string) ($data['data'] ?? ''));
        $mime = '';
        if (preg_match('#^data:(image/(?:jpeg|png|webp));base64,#', $raw, $match)) {
            $mime = $match[1];
            $raw = substr($raw, strlen($match[0]));
        }
        $bytes = base64_decode($raw, true);
        if ($bytes === false || strlen($bytes) < 500 || strlen($bytes) > 3 * 1024 * 1024) {
            fail('Imej avatar tidak sah (maksimum 3MB).', 422);
        }
        $valid = [
            'image/jpeg' => ['jpg', "\xFF\xD8\xFF"],
            'image/png' => ['png', "\x89PNG"],
            'image/webp' => ['webp', 'RIFF'],
        ];
        if (!isset($valid[$mime]) || !str_starts_with($bytes, $valid[$mime][1])) {
            fail('Format imej mesti JPG, PNG atau WEBP.', 422);
        }
        if ($mime === 'image/webp' && substr($bytes, 8, 4) !== 'WEBP') {
            fail('Format imej mesti JPG, PNG atau WEBP.', 422);
        }
        $dir = __DIR__ . '/uploads/avatar';
        if (!is_dir($dir) && !mkdir($dir, 0775, true) && !is_dir($dir)) {
            fail('Penyimpanan avatar tidak tersedia.', 500);
        }
        $file = 'ava_' . bin2hex(random_bytes(6)) . '.' . $valid[$mime][0];
        if (file_put_contents($dir . '/' . $file, $bytes) === false) {
            fail('Avatar gagal disimpan.', 500);
        }
        db()->prepare('UPDATE user SET avatar = ? WHERE id = ?')->execute([$file, $id]);
        log_action('user', $id, 'EDIT', (int) $actor['id']);
        respond(['avatar' => $file]);
    }

    if ($method === 'POST' && $path === '/users/delete') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        if ($id <= 0 || user_by_id($id) === null) {
            fail('Ahli tidak ditemui.', 404);
        }
        if ($id === (int) $actor['id']) {
            fail('Anda tidak boleh memadam akaun sendiri.', 422);
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Sila semak kata laluan anda.', 'errors' => ['password' => $passError]], 422);
        }
        $fees = db()->prepare('SELECT COUNT(*) FROM user_fees WHERE user = ?');
        $fees->execute([$id]);
        if ((int) $fees->fetchColumn() > 0) {
            fail('Ahli ini mempunyai rekod yuran. Padam rekod yuran terlebih dahulu.', 422);
        }
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare('DELETE FROM lokaliti_people WHERE user = ?')->execute([$id]);
            $pdo->prepare('DELETE FROM user WHERE id = ?')->execute([$id]);
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            fail('Gagal memadam ahli. Sila cuba lagi.', 500);
        }
        log_action('user', $id, 'DELETE', (int) $actor['id']);
        respond(['ok' => true, 'deleted' => 1]);
    }

    if ($method === 'GET' && $path === '/check-mykad') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran menyemak MyKad.', 403);
        }
        $digits = preg_replace('/\D/', '', (string) ($_GET['value'] ?? ''));
        if (strlen($digits) !== 12) {
            respond(['valid' => false, 'exists' => false]);
        }
        $stmt = db()->prepare(
            "SELECT id FROM user WHERE REPLACE(REPLACE(mykad, '-', ''), ' ', '') = ? LIMIT 1"
        );
        $stmt->execute([$digits]);
        respond(['valid' => true, 'exists' => (bool) $stmt->fetch()]);
    }

    if ($method === 'GET' && $path === '/lokaliti') {
        $iso = lokaliti_iso_select();
        $aggSql = "SELECT lp.lokaliti,
                          COUNT(*) AS holders,
                          SUM(CASE WHEN LOWER(COALESCE(r.name, '')) LIKE 'ahli%' OR UPPER(COALESCE(r.iso, '')) = 'AHLI' THEN 1 ELSE 0 END) AS ahli,
                          SUM(CASE WHEN LOWER(COALESCE(r.name, '')) LIKE 'ahli%' OR UPPER(COALESCE(r.iso, '')) = 'AHLI' THEN 0 ELSE 1 END) AS pimpinan
                     FROM lokaliti_people lp
                     JOIN (SELECT user, COALESCE(MAX(CASE WHEN status = 'ACTIVE' THEN id END), MAX(id)) AS cur_id
                             FROM lokaliti_people GROUP BY user) cur ON cur.cur_id = lp.id
                     LEFT JOIN role r ON r.id = lp.role
                    GROUP BY lp.lokaliti";
        $rows = db()->query(
            "SELECT l.id, l.type, l.parent, l.ros_ref, l.name, " . lokaliti_name2_select('l', 'name2') . ", $iso, l.tel, l.email, l.address,
                    lt.name AS type_name, p.name AS parent_name, " . lokaliti_name2_select('p', 'parent_name2') . ",
                    COALESCE(agg.holders, 0) AS holders,
                    COALESCE(agg.ahli, 0) AS ahli,
                    COALESCE(agg.pimpinan, 0) AS pimpinan
             FROM lokaliti l
             LEFT JOIN lokaliti_type lt ON lt.id = l.type
             LEFT JOIN lokaliti p ON p.id = l.parent
             LEFT JOIN ($aggSql) agg ON agg.lokaliti = l.id
             ORDER BY l.type, l.id"
        )->fetchAll();
        $scopeUser = (int) ($_GET['user'] ?? 0);
        $auth = auth_user();
        if ($auth !== null && !auth_is_management()) {
            $scopeUser = (int) $auth['id'];
        }
        $scope = request_scope_id() > 0
            ? activity_scope_ids(null)
            : ($scopeUser > 0 ? activity_scope_ids(user_by_id($scopeUser)) : null);
        if ($scope !== null) {
            $rows = array_values(array_filter(
                $rows,
                static fn(array $row): bool => in_array((int) $row['id'], $scope, true)
            ));
        }
        respond(['lokaliti' => $rows]);
    }

    if ($method === 'GET' && $path === '/lokaliti_types') {
        respond(['types' => db()->query('SELECT id, name FROM lokaliti_type ORDER BY id')->fetchAll()]);
    }

    if ($method === 'POST' && $path === '/lokaliti/create') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $name = mb_strtoupper(trim((string) ($data['name'] ?? '')), 'UTF-8');
        $name2 = mb_strtoupper(trim((string) ($data['name2'] ?? '')), 'UTF-8');
        $type = (int) ($data['type'] ?? 0);
        $parent = (int) ($data['parent'] ?? 0);
        $rosRef = mb_strtoupper(trim((string) ($data['ros_ref'] ?? '')), 'UTF-8');
        $tel = trim((string) ($data['tel'] ?? ''));
        $email = strtolower(trim((string) ($data['email'] ?? '')));
        $address = trim((string) ($data['address'] ?? ''));
        $errors = [];
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        if (mb_strlen($rosRef) > 50) {
            $errors['ros_ref'] = 'No. rujukan ROS terlalu panjang.';
        }
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama pertubuhan.';
        }
        if (mb_strlen($name2) > 50) {
            $errors['name2'] = 'Nama pendek terlalu panjang.';
        }
        $typeStmt = db()->prepare('SELECT id FROM lokaliti_type WHERE id = ? LIMIT 1');
        $typeStmt->execute([$type]);
        if (!$typeStmt->fetch()) {
            $errors['type'] = 'Pilih jenis pertubuhan.';
        }
        if ($parent > 0) {
            $parentStmt = db()->prepare('SELECT id FROM lokaliti WHERE id = ? LIMIT 1');
            $parentStmt->execute([$parent]);
            if (!$parentStmt->fetch()) {
                $errors['parent'] = 'Induk pertubuhan tidak ditemui.';
            }
        } else {
            $parent = 0;
        }
        if (!$errors) {
            lokaliti_parent_errors($type, $parent, 0, $errors);
        }
        if (mb_strlen($name) >= 3) {
            $dup = db()->prepare('SELECT id FROM lokaliti WHERE LOWER(name) = LOWER(?) LIMIT 1');
            $dup->execute([$name]);
            if ($dup->fetch()) {
                $errors['name'] = 'Nama pertubuhan ini telah wujud.';
            }
        }
        if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $errors['email'] = 'Format e-mel tidak sah.';
        }
        if ($tel !== '' && !preg_match('/^[0-9+\-\s]{7,20}$/', $tel)) {
            $errors['tel'] = 'Format nombor telefon tidak sah.';
        }
        if (mb_strlen($address) > 255) {
            $errors['address'] = 'Alamat terlalu panjang.';
        }
        $picks = [];
        $rawPimpinan = $data['pimpinan'] ?? [];
        if (is_array($rawPimpinan)) {
            foreach ($rawPimpinan as $pick) {
                if (!is_array($pick)) continue;
                $person = (int) ($pick['user'] ?? 0);
                $role = (int) ($pick['role'] ?? 0);
                if ($person <= 0 || $role <= 0) {
                    $errors['pimpinan'] = 'Pilihan pimpinan tidak lengkap.';
                    break;
                }
                foreach ($picks as $existing) {
                    if ($existing['user'] === $person) {
                        $errors['pimpinan'] = 'Ahli yang sama dipilih lebih daripada sekali.';
                        break 2;
                    }
                }
                $personStmt = db()->prepare(
                    'SELECT u.id FROM user u WHERE u.id = ? AND u.type = \'AHLI\' LIMIT 1'
                );
                $personStmt->execute([$person]);
                if (!$personStmt->fetch()) {
                    $errors['pimpinan'] = 'Pilih ahli (AHLI) sebagai setiausaha.';
                    break;
                }
                $busyStmt = db()->prepare(
                    'SELECT COUNT(*) FROM lokaliti_people lp
                     JOIN role r ON r.id = lp.role
                     WHERE lp.user = ? AND r.name <> \'AHLI\' AND ' . membership_current_sql('lp')
                );
                $busyStmt->execute([$person]);
                if ((int) $busyStmt->fetchColumn() > 0) {
                    $errors['pimpinan'] = 'Ahli ini sudah memegang jawatan di pertubuhan lain.';
                    break;
                }
                $roleStmt = db()->prepare('SELECT id, name, qty_vacant, lokaliti_type FROM role WHERE id = ? LIMIT 1');
                $roleStmt->execute([$role]);
                $roleRow = $roleStmt->fetch();
                if (!$roleRow
                    || strtoupper((string) $roleRow['name']) === 'AHLI'
                    || ($type > 0 && (int) $roleRow['lokaliti_type'] !== $type)) {
                    $errors['pimpinan'] = 'Pilih jawatan pimpinan yang sah.';
                    break;
                }
                $picks[] = [
                    'user' => $person,
                    'role' => $role,
                    'name' => (string) $roleRow['name'],
                    'qty' => (int) $roleRow['qty_vacant'],
                ];
            }
            if (!isset($errors['pimpinan']) && $picks) {
                $filled = role_filled();
                $perRole = [];
                foreach ($picks as $pick) {
                    $perRole[$pick['role']] = ($perRole[$pick['role']] ?? 0) + 1;
                }
                foreach ($picks as $pick) {
                    $used = ($filled[$pick['role']] ?? 0) + $perRole[$pick['role']];
                    if ($used > $pick['qty']) {
                        $errors['pimpinan'] = 'Jawatan ' . $pick['name'] . ' tiada kekosongan lagi.';
                        break;
                    }
                }
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat pertubuhan.', 'errors' => $errors], 422);
        }
        $accounts = lokaliti_finance_parse(
            is_array($data['accounts'] ?? null) ? $data['accounts'] : [],
            $errors
        );
        $accounts = array_values(array_filter(
            $accounts,
            static fn(array $account): bool => $account['type'] !== 'TUNAI'
        ));
        lokaliti_finance_duplicate_errors($accounts, $errors);
        if ($errors) {
            respond(['error' => 'Sila semak maklumat pertubuhan.', 'errors' => $errors], 422);
        }
        $pdo = db();
        $pdo->beginTransaction();
        try {
            if (lokaliti_has_name2()) {
                $pdo->prepare(
                    'INSERT INTO lokaliti (type, parent, ros_ref, name, `2name`, tel, email, address) VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
                )->execute([$type, $parent, $rosRef, $name, $name2, $tel, $email, $address]);
            } else {
                $pdo->prepare(
                    'INSERT INTO lokaliti (type, parent, ros_ref, name, tel, email, address) VALUES (?, ?, ?, ?, ?, ?, ?)'
                )->execute([$type, $parent, $rosRef, $name, $tel, $email, $address]);
            }
            $lokalitiId = (int) $pdo->lastInsertId();
            if (finance_acc_has_type()) {
                $pdo->prepare(
                    "INSERT INTO finance_acc (locality, type, acc_no, bank, reg_user)
                     VALUES (?, 'TUNAI', 'TUNAI DI TANGAN', ?, ?)"
                )->execute([
                    $lokalitiId,
                    mb_substr('TUNAI ' . strtoupper($name), 0, 50),
                    (int) $actor['id'],
                ]);
            } else {
                $pdo->prepare(
                    "INSERT INTO finance_acc (locality, acc_no, bank, reg_user)
                     VALUES (?, 'TUNAI DI TANGAN', ?, ?)"
                )->execute([
                    $lokalitiId,
                    mb_substr('TUNAI ' . strtoupper($name), 0, 50),
                    (int) $actor['id'],
                ]);
            }
            lokaliti_finance_insert($lokalitiId, $accounts, (int) $actor['id']);
            if ($picks) {
                $insert = $pdo->prepare(
                    "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_transfer, date_apply_transfer)
                     VALUES ('ACTIVE', ?, ?, ?, '', NOW())"
                );
                foreach ($picks as $pick) {
                    $insert->execute([$lokalitiId, $pick['user'], $pick['role']]);
                }
            }
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('lokaliti', $lokalitiId, 'ADD', (int) $actor['id']);
        respond(['lokaliti' => lokaliti_payload($lokalitiId)]);
    }

    if ($method === 'POST' && $path === '/lokaliti/update') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        $name = mb_strtoupper(trim((string) ($data['name'] ?? '')), 'UTF-8');
        $type = (int) ($data['type'] ?? 0);
        $parent = (int) ($data['parent'] ?? 0);
        $name2 = mb_strtoupper(trim((string) ($data['name2'] ?? '')), 'UTF-8');
        $tel = trim((string) ($data['tel'] ?? ''));
        $email = strtolower(trim((string) ($data['email'] ?? '')));
        $address = trim((string) ($data['address'] ?? ''));
        if ($id <= 0 || lokaliti_payload($id) === null) {
            fail('Pertubuhan tidak ditemui.', 404);
        }
        $errors = [];
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        if (mb_strlen($name) < 3) {
            $errors['name'] = 'Masukkan nama pertubuhan (minimum 3 aksara).';
        } elseif (mb_strlen($name) > 150) {
            $errors['name'] = 'Nama pertubuhan terlalu panjang.';
        } else {
            $dup = db()->prepare('SELECT id FROM lokaliti WHERE LOWER(name) = LOWER(?) AND id <> ? LIMIT 1');
            $dup->execute([$name, $id]);
            if ($dup->fetch()) {
                $errors['name'] = 'Nama pertubuhan ini telah wujud.';
            }
        }
        if (mb_strlen($name2) > 50) {
            $errors['name2'] = 'Nama pendek terlalu panjang.';
        }
        $typeStmt = db()->prepare('SELECT id FROM lokaliti_type WHERE id = ? LIMIT 1');
        $typeStmt->execute([$type]);
        if (!$typeStmt->fetch()) {
            $errors['type'] = 'Pilih jenis pertubuhan.';
        } else {
            lokaliti_parent_errors($type, $parent, $id, $errors);
            if (lokaliti_type_rank($type) === 0) {
                $parent = 0;
            }
        }
        if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $errors['email'] = 'Format e-mel tidak sah.';
        }
        if ($tel !== '' && !preg_match('/^[0-9+\-\s]{7,20}$/', $tel)) {
            $errors['tel'] = 'Format nombor telefon tidak sah.';
        }
        if (mb_strlen($address) > 255) {
            $errors['address'] = 'Alamat terlalu panjang.';
        }
        $accounts = lokaliti_finance_parse(
            is_array($data['accounts'] ?? null) ? $data['accounts'] : [],
            $errors
        );
        $cashStmt = db()->prepare(
            finance_acc_has_type()
                ? "SELECT COUNT(*) FROM finance_acc
                    WHERE locality = ? AND type IN ('TUNAI', 'TUNAI DI TANGAN')"
                : "SELECT COUNT(*) FROM finance_acc
                    WHERE locality = ? AND acc_no LIKE 'TUNAI%'"
        );
        $cashStmt->execute([$id]);
        $existingCash = (int) $cashStmt->fetchColumn();
        $hasCash = $existingCash > 0
            || in_array('TUNAI', array_column($accounts, 'type'), true);
        if (!$hasCash && !isset($errors['accounts'])) {
            $errors['accounts'] = 'Daftarkan sekurang-kurangnya satu akaun Tunai di Tangan.';
        }
        if ($existingCash > 0) {
            $accounts = array_values(array_filter(
                $accounts,
                static fn(array $account): bool => $account['type'] !== 'TUNAI'
            ));
        }
        lokaliti_finance_duplicate_errors($accounts, $errors);
        $picks = [];
        $rawPimpinan = $data['pimpinan'] ?? [];
        if (is_array($rawPimpinan)) {
            foreach ($rawPimpinan as $pick) {
                if (!is_array($pick)) continue;
                $person = (int) ($pick['user'] ?? 0);
                $role = (int) ($pick['role'] ?? 0);
                if ($person <= 0 || $role <= 0) {
                    $errors['pimpinan'] = 'Pilihan pimpinan tidak lengkap.';
                    break;
                }
                foreach ($picks as $existing) {
                    if ($existing['user'] === $person) {
                        $errors['pimpinan'] = 'Ahli yang sama dipilih lebih daripada sekali.';
                        break 2;
                    }
                }
                $personStmt = db()->prepare(
                    'SELECT u.id FROM user u
                     JOIN lokaliti_people lp ON lp.user = u.id
                     JOIN role r ON r.id = lp.role
                     WHERE u.id = ? AND r.name = \'AHLI\' AND ' . membership_current_sql('lp') . '
                     LIMIT 1'
                );
                $personStmt->execute([$person]);
                if (!$personStmt->fetch()) {
                    $errors['pimpinan'] = 'Pilih ahli berdaftar (AHLI) sebagai pimpinan.';
                    break;
                }
                $memberStmt = db()->prepare(
                    'SELECT COUNT(*) FROM lokaliti_people lp
                     WHERE lp.lokaliti = ? AND lp.user = ? AND ' . membership_current_sql('lp')
                );
                $memberStmt->execute([$id, $person]);
                if ((int) $memberStmt->fetchColumn() > 0) {
                    $errors['pimpinan'] = 'Ahli ini sudah memegang jawatan di pertubuhan ini.';
                    break;
                }
                $roleStmt = db()->prepare('SELECT id, name, qty_vacant FROM role WHERE id = ? LIMIT 1');
                $roleStmt->execute([$role]);
                $roleRow = $roleStmt->fetch();
                if (!$roleRow || strtoupper((string) $roleRow['name']) === 'AHLI') {
                    $errors['pimpinan'] = 'Pilih jawatan pimpinan yang sah.';
                    break;
                }
                $picks[] = [
                    'user' => $person,
                    'role' => $role,
                    'name' => (string) $roleRow['name'],
                    'qty' => (int) $roleRow['qty_vacant'],
                ];
            }
            if (!isset($errors['pimpinan']) && $picks) {
                $filled = role_filled();
                $perRole = [];
                foreach ($picks as $pick) {
                    $perRole[$pick['role']] = ($perRole[$pick['role']] ?? 0) + 1;
                }
                foreach ($picks as $pick) {
                    $used = ($filled[$pick['role']] ?? 0) + $perRole[$pick['role']];
                    if ($used > $pick['qty']) {
                        $errors['pimpinan'] = 'Jawatan ' . $pick['name'] . ' tiada kekosongan lagi.';
                        break;
                    }
                }
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat pertubuhan.', 'errors' => $errors], 422);
        }
        $pdo = db();
        $pdo->beginTransaction();
        try {
            if (lokaliti_has_name2()) {
                $pdo->prepare(
                    'UPDATE lokaliti SET type = ?, parent = ?, name = ?, `2name` = ?, tel = ?, email = ?, address = ? WHERE id = ?'
                )->execute([$type, $parent, $name, $name2, $tel, $email, $address, $id]);
            } else {
                $pdo->prepare(
                    'UPDATE lokaliti SET type = ?, parent = ?, name = ?, tel = ?, email = ?, address = ? WHERE id = ?'
                )->execute([$type, $parent, $name, $tel, $email, $address, $id]);
            }
            lokaliti_finance_insert($id, $accounts, (int) $actor['id']);
            if ($picks) {
                $insert = $pdo->prepare(
                    "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_transfer, date_apply_transfer)
                     VALUES ('ACTIVE', ?, ?, ?, '', NOW())"
                );
                foreach ($picks as $pick) {
                    $insert->execute([$id, $pick['user'], $pick['role']]);
                }
            }
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('lokaliti', $id, 'EDIT', (int) $actor['id']);
        respond(['ok' => true, 'lokaliti' => lokaliti_payload($id)]);
    }

    if ($method === 'POST' && $path === '/lokaliti/pimpinan/update') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $lokalitiId = (int) ($data['lokaliti'] ?? 0);
        $person = (int) ($data['person'] ?? 0);
        $newUser = (int) ($data['new_user'] ?? $person);
        $role = (int) ($data['role'] ?? 0);
        $lokRow = $lokalitiId > 0 ? lokaliti_payload($lokalitiId) : null;
        if ($lokRow === null) {
            fail('Pertubuhan tidak ditemui.', 404);
        }
        $errors = [];
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            $errors['password'] = $passError;
        }
        $personStmt = db()->prepare(
            'SELECT lp.id, lp.role, lp.user FROM lokaliti_people lp
             WHERE lp.lokaliti = ? AND lp.user = ? AND ' . membership_current_sql('lp') . '
             LIMIT 1'
        );
        $personStmt->execute([$lokalitiId, $person]);
        $current = $personStmt->fetch();
        if (!$current) {
            fail('Pimpinan tidak ditemui pada pertubuhan ini.', 404);
        }
        $oldRole = (int) $current['role'];
        if ($newUser <= 0) {
            $newUser = $person;
        }
        if ($newUser !== $person) {
            $ahliStmt = db()->prepare(
                'SELECT u.id FROM user u
                 JOIN lokaliti_people lp ON lp.user = u.id
                 JOIN role r ON r.id = lp.role
                 WHERE u.id = ? AND r.name = \'AHLI\' AND ' . membership_current_sql('lp') . '
                 LIMIT 1'
            );
            $ahliStmt->execute([$newUser]);
            if (!$ahliStmt->fetch()) {
                $errors['pimpinan'] = 'Pilih ahli berdaftar (AHLI) sebagai pimpinan.';
            } else {
                $memberStmt = db()->prepare(
                    'SELECT COUNT(*) FROM lokaliti_people lp
                     WHERE lp.lokaliti = ? AND lp.user = ? AND ' . membership_current_sql('lp')
                );
                $memberStmt->execute([$lokalitiId, $newUser]);
                if ((int) $memberStmt->fetchColumn() > 0) {
                    $errors['pimpinan'] = 'Ahli ini sudah memegang jawatan di pertubuhan ini.';
                }
            }
        }
        $roleStmt = db()->prepare('SELECT id, name, qty_vacant, lokaliti_type FROM role WHERE id = ? LIMIT 1');
        $roleStmt->execute([$role]);
        $roleRow = $roleStmt->fetch();
        if (!$roleRow || strtoupper((string) $roleRow['name']) === 'AHLI') {
            $errors['pimpinan'] = 'Pilih jawatan pimpinan yang sah.';
        } elseif (
            $roleRow['lokaliti_type'] !== null
            && (int) $roleRow['lokaliti_type'] > 0
            && (int) $roleRow['lokaliti_type'] !== (int) ($lokRow['type'] ?? 0)
        ) {
            $errors['pimpinan'] = 'Pilih jawatan pimpinan yang sah.';
        } elseif ($role !== $oldRole && !isset($errors['pimpinan'])) {
            $filled = role_filled();
            if (($filled[$role] ?? 0) + 1 > (int) $roleRow['qty_vacant']) {
                $errors['pimpinan'] = 'Jawatan ' . $roleRow['name'] . ' tiada kekosongan lagi.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat pimpinan.', 'errors' => $errors], 422);
        }
        $oldId = (int) $current['id'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            if ($newUser === $person) {
                $pdo->prepare('UPDATE lokaliti_people SET role = ? WHERE id = ?')->execute([$role, $oldId]);
            } else {
                $pdo->prepare('DELETE FROM lokaliti_people WHERE id = ?')->execute([$oldId]);
                $pdo->prepare(
                    "INSERT INTO lokaliti_people (status, lokaliti, user, role, excuse_transfer, date_apply_transfer)
                     VALUES ('ACTIVE', ?, ?, ?, '', NOW())"
                )->execute([$lokalitiId, $newUser, $role]);
            }
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        log_action('lokaliti_people', $oldId, 'EDIT', (int) $actor['id']);
        respond(['ok' => true]);
    }

    if ($method === 'POST' && $path === '/lokaliti/delete') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $id = (int) ($data['id'] ?? 0);
        if ($id <= 0 || lokaliti_payload($id) === null) {
            fail('Pertubuhan tidak ditemui.', 404);
        }
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond(['error' => 'Sila semak kata laluan anda.', 'errors' => ['password' => $passError]], 422);
        }
        $children = db()->prepare('SELECT COUNT(*) FROM lokaliti WHERE parent = ?');
        $children->execute([$id]);
        if ((int) $children->fetchColumn() > 0) {
            fail('Pertubuhan ini masih mempunyai pertubuhan bawahan. Hapus atau pindahkan bawahan terlebih dahulu.', 422);
        }
        $people = db()->prepare('SELECT COUNT(*) FROM lokaliti_people WHERE lokaliti = ?');
        $people->execute([$id]);
        if ((int) $people->fetchColumn() > 0) {
            fail('Pertubuhan ini masih mempunyai pimpinan atau ahli berdaftar.', 422);
        }
        $activity = db()->prepare('SELECT COUNT(*) FROM activity WHERE locality = ?');
        $activity->execute([$id]);
        if ((int) $activity->fetchColumn() > 0) {
            fail('Pertubuhan ini mempunyai rekod aktiviti atau mesyuarat.', 422);
        }
        db()->prepare('DELETE FROM lokaliti WHERE id = ?')->execute([$id]);
        log_action('lokaliti', $id, 'DELETE', (int) $actor['id']);
        respond(['ok' => true, 'deleted' => 1]);
    }

    if ($method === 'GET' && count($segments) === 2 && $segments[0] === 'lokaliti' && ctype_digit($segments[1])) {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses rekod pertubuhan ini.', 403);
        }
        $iso = lokaliti_iso_select();
        $stmt = db()->prepare(
            "SELECT l.id, l.type, l.parent, l.ros_ref, l.name, $iso, l.tel, l.email, l.address,
                    lt.name AS type_name, p.name AS parent_name,
                    COALESCE(agg.holders, 0) AS holders,
                    COALESCE(agg.ahli, 0) AS ahli,
                    COALESCE(agg.pimpinan, 0) AS pimpinan
             FROM lokaliti l
             LEFT JOIN lokaliti_type lt ON lt.id = l.type
             LEFT JOIN lokaliti p ON p.id = l.parent
             LEFT JOIN (
                 SELECT lp.lokaliti,
                        COUNT(*) AS holders,
                        SUM(CASE WHEN LOWER(COALESCE(r.name, '')) LIKE 'ahli%' OR UPPER(COALESCE(r.iso, '')) = 'AHLI' THEN 1 ELSE 0 END) AS ahli,
                        SUM(CASE WHEN LOWER(COALESCE(r.name, '')) LIKE 'ahli%' OR UPPER(COALESCE(r.iso, '')) = 'AHLI' THEN 0 ELSE 1 END) AS pimpinan
                   FROM lokaliti_people lp
                   JOIN (SELECT user, COALESCE(MAX(CASE WHEN status = 'ACTIVE' THEN id END), MAX(id)) AS cur_id
                           FROM lokaliti_people GROUP BY user) cur ON cur.cur_id = lp.id
                   LEFT JOIN role r ON r.id = lp.role
                  WHERE lp.lokaliti = ?
                  GROUP BY lp.lokaliti
             ) agg ON agg.lokaliti = l.id
             WHERE l.id = ?"
        );
        $stmt->execute([(int) $segments[1], (int) $segments[1]]);
        $row = $stmt->fetch();
        if (!$row) {
            fail('Pertubuhan tidak ditemui.', 404);
        }
        $children = db()->prepare('SELECT id, name, ros_ref FROM lokaliti WHERE parent = ? ORDER BY id');
        $children->execute([(int) $segments[1]]);
        $people = db()->prepare(
            'SELECT lp.user, lp.role,
                    COALESCE(NULLIF(lp.date_approve_transfer, \'0000-00-00 00:00:00\'), NULLIF(lp.date_apply_transfer, \'0000-00-00 00:00:00\')) AS date_start,
                    lp.status, u.name, u.tel, u.email, r.name AS role_name
             FROM role r
             STRAIGHT_JOIN lokaliti_people lp ON lp.role = r.id
             JOIN user u ON u.id = lp.user
             WHERE lp.lokaliti = ? AND ' . membership_current_sql('lp') . '
               AND NOT (LOWER(COALESCE(r.name, \'\')) LIKE \'ahli%\' OR UPPER(COALESCE(r.iso, \'\')) = \'AHLI\')
             ORDER BY lp.id'
        );
        $people->execute([(int) $segments[1]]);
        respond([
            'lokaliti' => $row,
            'children' => $children->fetchAll(),
            'people' => $people->fetchAll(),
        ]);
    }

    if ($method === 'GET' && $path === '/roles') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses senarai jawatan.', 403);
        }
        $filled = role_filled();
        $rows = db()->query(
            'SELECT r.id, r.iso, r.name, r.lokaliti_type, r.qty_vacant, lt.name AS type_name
             FROM role r
             LEFT JOIN lokaliti_type lt ON lt.id = r.lokaliti_type
             ORDER BY r.id'
        )->fetchAll();
        foreach ($rows as &$row) {
            $used = $filled[(int) $row['id']] ?? 0;
            $row['filled'] = $used;
            $row['vacant'] = max((int) $row['qty_vacant'] - $used, 0);
        }
        unset($row);
        respond(['roles' => $rows]);
    }

    function finance_trans_ref(string $iso, string $date): string
    {
        $year = substr($date, 0, 4);
        do {
            $ref = sprintf('%s/%s/%05d', strtoupper($iso), $year, random_int(0, 99999));
            $check = db()->prepare('SELECT COUNT(*) FROM finance_trans WHERE trans_no = ?');
            $check->execute([$ref]);
        } while ((int) $check->fetchColumn() > 0);
        return $ref;
    }

    if ($method === 'GET' && $path === '/banks') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses senarai bank.', 403);
        }
        respond(['banks' => finance_bank_rows(true)]);
    }

    if ($method === 'GET' && $path === '/finance_types') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses jenis kewangan.', 403);
        }
        $rows = db()->query('SELECT id, ope, iso, name FROM finance_type ORDER BY ope, id')->fetchAll();
        respond(['types' => $rows]);
    }

    if ($method === 'GET' && $path === '/finance_accs') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses akaun kewangan.', 403);
        }
        $locality = (int) ($_GET['locality'] ?? 0);
        $scopeId = request_scope_id();
        $where = [];
        $params = [];
        if ($locality > 0) {
            $where[] = 'a.locality = ?';
            $params[] = $locality;
        }
        if ($scopeId > 0) {
            $scopeIds = lokaliti_descendant_ids($scopeId);
            if ($scopeIds === []) {
                respond(['accs' => []]);
            }
            $where[] = 'a.locality IN (' . implode(',', array_fill(0, count($scopeIds), '?')) . ')';
            array_push($params, ...$scopeIds);
        }
        $typeCol = finance_acc_has_type()
            ? 'a.type'
            : "CASE WHEN a.acc_no = 'TUNAI DI TANGAN' OR UPPER(COALESCE(a.bank, '')) LIKE 'TUNAI%' OR a.acc_no IS NULL THEN 'TUNAI' ELSE 'BANK' END AS type";
        $stmt = db()->prepare(
            "SELECT a.id, a.locality, $typeCol, a.bank, a.acc_no,
                    COALESCE(SUM(CASE WHEN t.ope = 'PENDAPATAN' THEN t.rm ELSE -t.rm END), 0) AS balance
             FROM finance_acc a
             LEFT JOIN finance_trans t ON t.acc = a.id
             " . ($where ? 'WHERE ' . implode(' AND ', $where) : '') . "
             GROUP BY a.id
             ORDER BY a.id"
        );
        $stmt->execute($params);
        $rows = $stmt->fetchAll();
        foreach ($rows as &$row) {
            $row['balance'] = round((float) $row['balance'], 2);
        }
        unset($row);
        respond(['accs' => $rows]);
    }

    if ($method === 'POST' && $path === '/finance_acc/save') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $bank = finance_bank_canonical((string) ($data['bank'] ?? ''));
        $accNo = trim((string) ($data['acc_no'] ?? ''));
        $errors = [];
        if ($bank === null || strtoupper($bank) === 'TUNAI DI TANGAN') {
            $errors['bank'] = 'Pilih bank daripada senarai.';
        }
        if (!preg_match('/^[0-9][0-9\-\s]{5,29}$/', $accNo)) {
            $errors['acc_no'] = 'Masukkan nombor akaun yang sah.';
        } else {
            $dup = db()->prepare('SELECT id FROM finance_acc WHERE acc_no = ? LIMIT 1');
            $dup->execute([$accNo]);
            if ($dup->fetch()) {
                $errors['acc_no'] = 'Nombor akaun ini telah didaftarkan.';
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat akaun bank.', 'errors' => $errors], 422);
        }
        $localityId = request_scope_id() ?: current_lokaliti_id((int) $actor['id']);
        if (finance_acc_has_type()) {
            db()->prepare(
                "INSERT INTO finance_acc (locality, type, acc_no, bank, reg_user) VALUES (?, 'BANK', ?, ?, ?)"
            )->execute([
                $localityId,
                $accNo,
                strtoupper($bank),
                (int) $actor['id'],
            ]);
        } else {
            db()->prepare('INSERT INTO finance_acc (locality, acc_no, bank, reg_user) VALUES (?, ?, ?, ?)')
                ->execute([
                    $localityId,
                    $accNo,
                    strtoupper($bank),
                    (int) $actor['id'],
                ]);
        }
        $accId = (int) db()->lastInsertId();
        log_action('finance_acc', $accId, 'ADD', (int) $actor['id']);
        respond(['ok' => true, 'id' => $accId]);
    }

    if ($method === 'GET' && $path === '/finance_trans') {
        if (!auth_is_management()) {
            fail('Anda tiada kebenaran mengakses transaksi kewangan.', 403);
        }
        $start = trim((string) ($_GET['start'] ?? ''));
        $end = trim((string) ($_GET['end'] ?? ''));
        $type = (int) ($_GET['type'] ?? 0);
        $acc = (int) ($_GET['acc'] ?? 0);
        $where = ['1 = 1'];
        $params = [];
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $start)) {
            $where[] = 'DATE(t.date) >= ?';
            $params[] = $start;
        }
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $end)) {
            $where[] = 'DATE(t.date) <= ?';
            $params[] = $end;
        }
        if ($type > 0) {
            $where[] = 't.type = ?';
            $params[] = $type;
        }
        if ($acc > 0) {
            $where[] = 't.acc = ?';
            $params[] = $acc;
        }
        $scopeId = request_scope_id();
        $scopeIds = $scopeId > 0 ? lokaliti_descendant_ids($scopeId) : [];
        if ($scopeId > 0) {
            if ($scopeIds === []) {
                $where[] = '1 = 0';
            } else {
                $where[] = 't.acc IN (SELECT fa.id FROM finance_acc fa WHERE fa.locality IN ('
                    . implode(',', array_fill(0, count($scopeIds), '?')) . '))';
                array_push($params, ...$scopeIds);
            }
        }
        $stmt = db()->prepare(
            "SELECT t.id, t.ope, t.type, t.acc, t.trans_no, DATE_FORMAT(t.date, '%Y-%m-%d') AS date, t.rm AS amount, t.note,
                    a.bank, a.acc_no,
                    ft.name AS type_name, ft.iso AS type_iso,
                    (SELECT att.file FROM attachment att
                     WHERE att.table_name = 'finance_trans' AND att.table_id = t.id
                     ORDER BY att.id DESC LIMIT 1) AS attach
             FROM finance_trans t
             LEFT JOIN finance_acc a ON a.id = t.acc
             LEFT JOIN finance_type ft ON ft.id = t.type
             WHERE " . implode(' AND ', $where) . "
             ORDER BY t.date DESC, t.id DESC"
        );
        $stmt->execute($params);
        $rows = $stmt->fetchAll();
        $income = 0.0;
        $expense = 0.0;
        foreach ($rows as &$row) {
            $row['amount'] = (float) $row['amount'];
            if ((string) $row['ope'] === 'PERBELANJAAN') {
                $expense += $row['amount'];
            } else {
                $income += $row['amount'];
            }
        }
        unset($row);
        if ($scopeId > 0) {
            if ($scopeIds === []) {
                $bankTotal = 0.0;
            } else {
                $bankStmt = db()->prepare(
                    "SELECT COALESCE(SUM(CASE WHEN ope = 'PENDAPATAN' THEN rm ELSE -rm END), 0) FROM finance_trans
                      WHERE acc IN (SELECT id FROM finance_acc WHERE locality IN ("
                    . implode(',', array_fill(0, count($scopeIds), '?')) . '))'
                );
                $bankStmt->execute($scopeIds);
                $bankTotal = (float) $bankStmt->fetchColumn();
            }
        } else {
            $bankTotal = (float) db()->query(
                "SELECT COALESCE(SUM(CASE WHEN ope = 'PENDAPATAN' THEN rm ELSE -rm END), 0) FROM finance_trans"
            )->fetchColumn();
        }
        $opening = 0.0;
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $start)) {
            $openingWhere = ['DATE(t.date) < ?'];
            $openingParams = [$start];
            if ($type > 0) {
                $openingWhere[] = 't.type = ?';
                $openingParams[] = $type;
            }
            if ($acc > 0) {
                $openingWhere[] = 't.acc = ?';
                $openingParams[] = $acc;
            }
            if ($scopeId > 0) {
                if ($scopeIds === []) {
                    $openingWhere[] = '1 = 0';
                } else {
                    $openingWhere[] = 't.acc IN (SELECT fa.id FROM finance_acc fa WHERE fa.locality IN ('
                        . implode(',', array_fill(0, count($scopeIds), '?')) . '))';
                    array_push($openingParams, ...$scopeIds);
                }
            }
            $openingStmt = db()->prepare(
                "SELECT COALESCE(SUM(CASE WHEN t.ope = 'PERBELANJAAN' THEN -t.rm ELSE t.rm END), 0)
                 FROM finance_trans t WHERE " . implode(' AND ', $openingWhere)
            );
            $openingStmt->execute($openingParams);
            $opening = (float) $openingStmt->fetchColumn();
        }
        respond([
            'trans' => $rows,
            'summary' => [
                'count' => count($rows),
                'income' => round($income, 2),
                'expense' => round($expense, 2),
                'opening_balance' => round($opening, 2),
                'bank_total' => round($bankTotal, 2),
            ],
        ]);
    }

    if ($method === 'POST' && $path === '/finance_trans/save') {
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $date = trim((string) ($data['date'] ?? ''));
        $acc = (int) ($data['acc'] ?? 0);
        $type = (int) ($data['type'] ?? 0);
        $amountRaw = trim((string) ($data['amount'] ?? '0'));
        $note = trim((string) ($data['note'] ?? ''));
        $errors = [];
        $parsedDate = DateTime::createFromFormat('Y-m-d', $date);
        if ($parsedDate === false || $parsedDate->format('Y-m-d') !== $date) {
            $errors['date'] = 'Pilih tarikh transaksi.';
        }
        $accStmt = db()->prepare('SELECT id FROM finance_acc WHERE id = ? LIMIT 1');
        $accStmt->execute([$acc]);
        if (!$accStmt->fetch()) {
            $errors['acc'] = 'Pilih akaun bank.';
        }
        $typeStmt = db()->prepare('SELECT id, iso, ope FROM finance_type WHERE id = ? LIMIT 1');
        $typeStmt->execute([$type]);
        $typeRow = $typeStmt->fetch();
        if (!$typeRow) {
            $errors['type'] = 'Pilih jenis transaksi.';
        }
        if (mb_strlen($note) < 3) {
            $errors['note'] = 'Masukkan keterangan transaksi.';
        }
        if (!is_numeric($amountRaw) || (float) $amountRaw <= 0) {
            $errors['amount'] = 'Masukkan jumlah yang sah.';
        }
        $attachName = trim((string) ($data['attachment_name'] ?? ''));
        $attachData = (string) ($data['attachment_data'] ?? '');
        $attachFile = '';
        $attachBytes = '';
        if ($attachName !== '' || $attachData !== '') {
            $safeName = basename(str_replace(["\r", "\n", '"', '\\'], '', $attachName));
            $attachBytes = base64_decode((string) preg_replace('/^data:[^;]+;base64,/', '', $attachData), true);
            if ($safeName === '' || $attachBytes === false || $attachBytes === '') {
                $errors['attachment'] = 'Lampiran tidak sah.';
            } elseif (strlen($attachBytes) > 8 * 1024 * 1024) {
                $errors['attachment'] = 'Saiz lampiran melebihi 8MB.';
            } else {
                $ext = strtolower(pathinfo($safeName, PATHINFO_EXTENSION));
                if (!preg_match('/^[a-z0-9]{1,8}$/', $ext)) {
                    $ext = 'bin';
                }
                $attachFile = 'fin_' . bin2hex(random_bytes(6)) . '.' . $ext;
            }
        }
        if ($errors) {
            respond(['error' => 'Sila semak maklumat transaksi.', 'errors' => $errors], 422);
        }
        $ope = (string) $typeRow['ope'] === 'INCOME' ? 'PENDAPATAN' : 'PERBELANJAAN';
        db()->prepare(
            'INSERT INTO finance_trans (ope, type, acc, trans_no, date, rm, note, reg_user) VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
        )->execute([
            $ope,
            $type,
            $acc,
            finance_trans_ref((string) $typeRow['iso'], $date),
            $date . ' 00:00:00',
            number_format((float) $amountRaw, 2, '.', ''),
            $note,
            (int) $actor['id'],
        ]);
        $id = (int) db()->lastInsertId();
        log_action('finance_trans', $id, 'ADD', (int) $actor['id']);
        if ($attachFile !== '') {
            $dir = __DIR__ . '/uploads/finance';
            if (!is_dir($dir) && !mkdir($dir, 0775, true) && !is_dir($dir)) {
                fail('Penyimpanan lampiran tidak tersedia.', 500);
            }
            if (file_put_contents($dir . '/' . $attachFile, $attachBytes) === false) {
                fail('Lampiran gagal disimpan.', 500);
            }
            db()->prepare(
                "INSERT INTO attachment (table_name, table_id, user, file) VALUES ('finance_trans', ?, ?, ?)"
            )->execute([$id, (int) $actor['id'], $attachFile]);
        }
        respond(['ok' => true, 'id' => $id]);
    }

    if ($method === 'GET' && $path === '/backup/download') {
        system_admin_user((int) (auth_user()['id'] ?? 0));
        @set_time_limit(600);
        $pdo = db();
        $tables = $pdo->query("SHOW FULL TABLES WHERE Table_type = 'BASE TABLE'")->fetchAll(PDO::FETCH_COLUMN, 0);
        $quote = static function (?string $value): string {
            if ($value === null) {
                return 'NULL';
            }
            return "'" . strtr($value, [
                '\\' => '\\\\',
                "\0" => '\\0',
                "\n" => '\\n',
                "\r" => '\\r',
                "\x1a" => '\\Z',
                "'" => "\\'",
            ]) . "'";
        };
        $lines = [
            '-- MYAMANAH BACKUP',
            '-- Generated: ' . date('Y-m-d H:i:s'),
            'SET NAMES utf8mb4;',
            'SET FOREIGN_KEY_CHECKS=0;',
        ];
        foreach ($tables as $table) {
            $table = (string) $table;
            $create = $pdo->query('SHOW CREATE TABLE `' . str_replace('`', '``', $table) . '`')->fetch(PDO::FETCH_ASSOC);
            $ddl = (string) ($create['Create Table'] ?? '');
            if ($ddl === '') {
                continue;
            }
            $ddl = str_replace(["\r", "\n", "\t"], ' ', $ddl);
            $lines[] = 'DROP TABLE IF EXISTS `' . $table . '`;';
            $lines[] = $ddl . ';';
            $rows = $pdo->query('SELECT * FROM `' . str_replace('`', '``', $table) . '`');
            $cols = null;
            while ($row = $rows->fetch(PDO::FETCH_ASSOC)) {
                if ($cols === null) {
                    $cols = array_keys($row);
                }
                $values = [];
                foreach ($cols as $col) {
                    $values[] = $quote($row[$col] === null ? null : (string) $row[$col]);
                }
                $lines[] = 'INSERT INTO `' . $table . '` (`' . implode('`, `', $cols) . '`) VALUES (' . implode(', ', $values) . ');';
            }
        }
        $lines[] = 'SET FOREIGN_KEY_CHECKS=1;';
        $sql = implode("\n", $lines) . "\n";
        header('Content-Type: application/sql; charset=utf-8');
        header('Content-Disposition: attachment; filename="myamanah_backup_' . date('Ymd_His') . '.sql"');
        header('Content-Length: ' . strlen($sql));
        echo $sql;
        exit;
    }

    if ($method === 'POST' && $path === '/backup/restore') {
        @set_time_limit(600);
        $data = body();
        $actor = activity_management_user((int) ($data['user'] ?? 0));
        $passError = fee_password_error((int) $actor['id'], (string) ($data['password'] ?? ''));
        if ($passError !== null) {
            respond([
                'error' => 'Kata laluan tidak sah.',
                'errors' => ['password' => $passError],
            ], 422);
        }
        $raw = (string) ($data['data'] ?? '');
        $bytes = base64_decode((string) preg_replace('/^data:[^;]+;base64,/', '', $raw), true);
        if ($bytes === false || trim($bytes) === '') {
            fail('Fail sandaran tidak sah.', 422);
        }
        if (strlen($bytes) > 40 * 1024 * 1024) {
            fail('Saiz fail sandaran melebihi 40MB.', 422);
        }
        if (!str_starts_with(ltrim($bytes), '-- MYAMANAH BACKUP')) {
            fail('Fail ini bukan sandaran MYAMANAH yang sah.', 422);
        }
        $pdo = db();
        $statements = 0;
        $pdo->exec('SET FOREIGN_KEY_CHECKS=0');
        try {
            foreach (preg_split('/\r\n|\r|\n/', $bytes) as $line) {
                $line = trim($line);
                if ($line === '' || str_starts_with($line, '--') || !str_ends_with($line, ';')) {
                    continue;
                }
                $pdo->exec($line);
                $statements++;
            }
        } catch (Throwable $e) {
            try {
                $pdo->exec('SET FOREIGN_KEY_CHECKS=1');
            } catch (Throwable $_ignored) {
            }
            error_log('MYAMANAH restore failed: ' . $e->getMessage());
            fail('Pemulihan sandaran gagal. Fail mungkin tidak lengkap.', 500);
        }
        $pdo->exec('SET FOREIGN_KEY_CHECKS=1');
        log_action('backup', 0, 'EDIT', (int) $actor['id']);
        respond(['restored' => true, 'statements' => $statements]);
    }

    fail('Laluan API tidak ditemui.', 404);
} catch (Throwable $e) {
    error_log('[myamanah-api] ' . $e->getMessage());
    fail('Ralat pelayan. Sila cuba lagi.', 500);
}