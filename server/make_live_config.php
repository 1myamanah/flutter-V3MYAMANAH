<?php
require __DIR__ . '/db.php';

$row = db()->query(
    'SELECT db_host, db_name, db_user, db_passw FROM project ORDER BY id LIMIT 1'
)->fetch();
if (!$row) {
    fwrite(STDERR, "Tiada baris project untuk konfigurasi DB live.\n");
    exit(1);
}

$host = trim((string) $row['db_host']);
$name = trim((string) $row['db_name']);
$user = trim((string) $row['db_user']);
$pass = (string) $row['db_passw'];
if ($host === '' || $name === '' || $user === '') {
    fwrite(STDERR, "Konfigurasi DB live tidak lengkap.\n");
    exit(1);
}

$export = static fn(string $value): string => var_export($value, true);
$content = "<?php\nreturn [\n    'db' => [\n"
    . "        'host' => " . $export($host) . ",\n"
    . "        'port' => getenv('MYAMANAH_DB_PORT') ?: '3306',\n"
    . "        'name' => " . $export($name) . ",\n"
    . "        'user' => " . $export($user) . ",\n"
    . "        'pass' => " . $export($pass) . ",\n"
    . "        'charset' => 'utf8mb4',\n"
    . "    ],\n];\n";

file_put_contents(__DIR__ . '/config.live.php', $content);
printf("config.live.php dijana (%s / %s / %s).\n", $host, $name, $user);