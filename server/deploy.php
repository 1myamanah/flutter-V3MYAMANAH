<?php
require __DIR__ . '/db.php';

$opts = getopt('', ['list', 'upload', 'db-check', 'base:']);
$row = db()->query(
    'SELECT ftp_host, ftp_port, ftp_username, ftp_passw,
            db_host, db_name, db_user, db_passw
     FROM project ORDER BY id LIMIT 1'
)->fetch();
if (!$row) {
    fwrite(STDERR, "Tiada konfigurasi FTP dalam table project.\n");
    exit(1);
}

$host = trim((string) $row['ftp_host']);
$port = (int) trim((string) $row['ftp_port']);
$user = trim((string) $row['ftp_username']);
$pass = (string) $row['ftp_passw'];
if ($host === '' || $user === '' || $pass === '') {
    fwrite(STDERR, "Konfigurasi FTP tidak lengkap.\n");
    exit(1);
}

function out(string $line): void
{
    echo $line, "\n";
}

function connect(): FTP\Connection
{
    global $host, $port, $user, $pass;
    $conn = @ftp_connect($host, $port ?: 21, 15);
    if (!$conn) {
        fwrite(STDERR, "Tidak dapat menyambung ke FTP {$host}:{$port}.\n");
        exit(1);
    }
    ftp_set_option($conn, FTP_TIMEOUT_SEC, 30);
    if (!@ftp_login($conn, $user, $pass)) {
        fwrite(STDERR, "Log masuk FTP gagal.\n");
        exit(1);
    }
    ftp_pasv($conn, true);
    out("FTP bersambung: {$host}:{$port} sebagai {$user}.");
    return $conn;
}

function detectBase(FTP\Connection $conn, ?string $forced): string
{
    if ($forced !== null) {
        return '/' . trim($forced, '/');
    }
    $list = @ftp_nlist($conn, '/');
    if ($list === false) {
        $list = @ftp_nlist($conn, '.');
    }
    $names = array_map(static fn(string $path): string => basename($path), $list ?: []);
    if (in_array('public_html', $names, true)) {
        return '/public_html';
    }
    return '/';
}

function ensureDir(FTP\Connection $conn, string $dir): void
{
    $path = '';
    foreach (explode('/', trim($dir, '/')) as $segment) {
        if ($segment === '') {
            continue;
        }
        $path .= '/' . $segment;
        if (!@ftp_chdir($conn, $path) && !@ftp_mkdir($conn, $path)) {
            throw new RuntimeException("Gagal menyediakan direktori {$path}.");
        }
    }
}

$conn = connect();
$base = detectBase($conn, $opts['base'] ?? null);
out("Direktori sasaran: {$base}");

if (isset($opts['db-check'])) {
    $dbHost = trim((string) $row['db_host']);
    $dbName = trim((string) $row['db_name']);
    $dbUser = trim((string) $row['db_user']);
    try {
        $pdo = new PDO(
            "mysql:host={$dbHost};dbname={$dbName};charset=utf8mb4",
            $dbUser,
            (string) $row['db_passw'],
            [PDO::ATTR_TIMEOUT => 5, PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]
        );
        $count = (int) $pdo->query('SELECT COUNT(*) FROM user')->fetchColumn();
        $col = $pdo->query("SHOW COLUMNS FROM user LIKE 'passw'")->fetch(PDO::FETCH_ASSOC);
        out("DB live: sambungan berjaya, {$count} pengguna, passw " . ($col['Type'] ?? '?') . '.');
    } catch (Throwable $e) {
        out('DB live: sambungan gagal — ' . $e->getMessage());
    }
}

if (isset($opts['list'])) {
    $entries = @ftp_nlist($conn, $base);
    out('Kandungan ' . $base . ':');
    foreach (($entries ?: []) as $entry) {
        out('  ' . basename($entry));
    }
}

if (isset($opts['upload'])) {
    $root = dirname(__DIR__);
    $liveConfig = __DIR__ . '/config.live.php';
    if (!is_file($liveConfig)) {
        fwrite(STDERR, "config.live.php belum dijana; jalankan make_live_config.php dahulu.\n");
        exit(1);
    }

    $files = [];
    $webRoot = $root . DIRECTORY_SEPARATOR . 'build' . DIRECTORY_SEPARATOR . 'web';
    $it = new RecursiveIteratorIterator(
        new RecursiveDirectoryIterator($webRoot, FilesystemIterator::SKIP_DOTS)
    );
    foreach ($it as $file) {
        if (!$file->isFile()) {
            continue;
        }
        $relative = str_replace('\\', '/', substr($file->getPathname(), strlen($webRoot) + 1));
        if ($relative === 'index.html') {
            continue;
        }
        $files[$relative] = $file->getPathname();
    }
    foreach (['api.php', 'db.php', 'mailer.php', 'config.php', 'config.live.php', 'confirm_secret.php', 'mydigitalid_config.php', 'google_config.php', '.htaccess'] as $name) {
        $files[$name] = __DIR__ . DIRECTORY_SEPARATOR . $name;
    }
    $files['index.html'] = $webRoot . DIRECTORY_SEPARATOR . 'index.html';

    if (@ftp_size($conn, $base . '/.htaccess') >= 0) {
        $backup = sys_get_temp_dir() . '/myamanah-htaccess-' . date('YmdHis') . '.bak';
        if (@ftp_get($conn, $backup, $base . '/.htaccess', FTP_BINARY)) {
            out("Sandaran .htaccess sedia ada: {$backup}");
        }
    }

    $done = 0;
    $totalBytes = 0;
    foreach ($files as $relative => $local) {
        $remote = rtrim($base, '/') . '/' . ltrim($relative, '/');
        ensureDir($conn, dirname($remote));
        if (!@ftp_put($conn, $remote, $local, FTP_BINARY)) {
            fwrite(STDERR, "GAGAL memuat naik {$relative}.\n");
            exit(1);
        }
        $size = (int) filesize($local);
        $totalBytes += $size;
        $done++;
        out(sprintf('  muat naik %s (%.1f KB)', $relative, $size / 1024));
    }
    out(sprintf('Selesai: %d fail, %.1f KB dimuat naik ke %s.', $done, $totalBytes / 1024, $base));
}

ftp_close($conn);