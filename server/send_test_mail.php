<?php
require __DIR__ . '/db.php';

$opts = getopt('', ['to:', 'subject:', 'body:']);
$to = $opts['to'] ?? 'gymie1980@gmail.com';
$subject = $opts['subject'] ?? 'test hai';
$body = $opts['body'] ?? "Test hai.\r\n\r\nIni e-mel ujian daripada sistem MYAMANAH.\r\n";

$row = db()->query(
    'SELECT smtp_host, smtp_port, smtp_email, smtp_passw FROM project ORDER BY id LIMIT 1'
)->fetch();
if (!$row) {
    fwrite(STDERR, "Tiada konfigurasi SMTP dalam table project.\n");
    exit(1);
}

$host = trim((string) $row['smtp_host']);
$port = (int) $row['smtp_port'];
$user = trim((string) $row['smtp_email']);
$pass = (string) $row['smtp_passw'];

if ($host === '' || $port <= 0 || $user === '' || $pass === '') {
    fwrite(STDERR, "Konfigurasi SMTP tidak lengkap.\n");
    exit(1);
}

function out(string $line): void
{
    echo $line, "\n";
}

function smtp_open(string $host, int $port)
{
    if ($port === 465) {
        $remote = 'ssl://' . $host . ':' . $port;
        $ctx = stream_context_create(['ssl' => [
            'verify_peer' => true,
            'verify_peer_name' => true,
            'SNI_enabled' => true,
        ]]);
        $errno = 0;
        $errstr = '';
        $fp = @stream_socket_client($remote, $errno, $errstr, 20, STREAM_CLIENT_CONNECT, $ctx);
        if (!$fp) {
            $probeCtx = stream_context_create(['ssl' => [
                'verify_peer' => false,
                'verify_peer_name' => false,
                'capture_peer_cert' => true,
            ]]);
            $probe = @stream_socket_client($remote, $e2, $m2, 20, STREAM_CLIENT_CONNECT, $probeCtx);
            if ($probe) {
                $params = stream_context_get_params($probe);
                $cert = $params['options']['ssl']['peer_certificate'] ?? null;
                $cn = null;
                if ($cert) {
                    $parsed = openssl_x509_parse($cert);
                    $cn = $parsed['subject']['CN'] ?? null;
                }
                fclose($probe);
                if ($cn) {
                    out("Sijil pelayan dikenali sebagai {$cn}; menyambung dengan pengesahan sijil.");
                    $ctx2 = stream_context_create(['ssl' => [
                        'verify_peer' => true,
                        'verify_peer_name' => true,
                        'peer_name' => $cn,
                    ]]);
                    $fp = @stream_socket_client($remote, $errno, $errstr, 20, STREAM_CLIENT_CONNECT, $ctx2);
                }
            }
        }
        if (!$fp) {
            throw new RuntimeException("Sambungan TLS ke {$host}:{$port} gagal ({$errno}: {$errstr}).");
        }
    } else {
        $fp = @stream_socket_client('tcp://' . $host . ':' . $port, $errno, $errstr, 20);
        if (!$fp) {
            throw new RuntimeException("Sambungan TCP ke {$host}:{$port} gagal ({$errno}: {$errstr}).");
        }
    }
    stream_set_timeout($fp, 20);
    return $fp;
}

function smtp_reply($fp): array
{
    $lines = [];
    while (!feof($fp)) {
        $line = fgets($fp, 1024);
        if ($line === false) {
            break;
        }
        $lines[] = rtrim($line, "\r\n");
        if (preg_match('/^\d{3} /', $line)) {
            break;
        }
    }
    if (!$lines) {
        throw new RuntimeException('Tiada respons daripada pelayan SMTP.');
    }
    $last = $lines[count($lines) - 1];
    return [(int) substr($last, 0, 3), $lines];
}

function smtp_expect($fp, string $step, array $ok): array
{
    [$code, $lines] = smtp_reply($fp);
    foreach ($lines as $line) {
        out("  < {$line}");
    }
    if (!in_array($code, $ok, true)) {
        throw new RuntimeException("{$step} gagal (kod {$code}).");
    }
    return [$code, $lines];
}

function smtp_send($fp, string $cmd, string $log): void
{
    out("  > {$log}");
    fwrite($fp, $cmd . "\r\n");
}

try {
    out("SMTP {$host}:{$port} · daripada {$user} · kepada {$to}");
    $fp = smtp_open($host, $port);
    smtp_expect($fp, 'Salam pembuka', [220]);

    smtp_send($fp, 'EHLO myamanah.local', 'EHLO');
    [$code, $lines] = smtp_expect($fp, 'EHLO', [250]);
    $caps = strtoupper(implode("\n", $lines));

    if ($port !== 465 && str_contains($caps, 'STARTTLS')) {
        smtp_send($fp, 'STARTTLS', 'STARTTLS');
        smtp_expect($fp, 'STARTTLS', [220]);
        if (!stream_socket_enable_crypto($fp, true, STREAM_CRYPTO_METHOD_TLS_CLIENT)) {
            throw new RuntimeException('Pertukaran TLS (STARTTLS) gagal.');
        }
        smtp_send($fp, 'EHLO myamanah.local', 'EHLO');
        smtp_expect($fp, 'EHLO selepas STARTTLS', [250]);
    }

    $authed = false;
    if (str_contains($caps, 'AUTH')) {
        smtp_send($fp, 'AUTH LOGIN', 'AUTH LOGIN');
        [$code, $lines] = smtp_reply($fp);
        foreach ($lines as $line) {
            out("  < {$line}");
        }
        if ($code === 334) {
            smtp_send($fp, base64_encode($user), 'AUTH LOGIN (pengguna)');
            smtp_expect($fp, 'AUTH LOGIN pengguna', [334]);
            smtp_send($fp, base64_encode($pass), 'AUTH LOGIN (kata laluan)');
            smtp_expect($fp, 'AUTH LOGIN kata laluan', [235]);
            $authed = true;
        } else {
            out('AUTH LOGIN tidak diterima; mencuba AUTH PLAIN.');
        }
    }
    if (!$authed) {
        smtp_send($fp, 'AUTH PLAIN ' . base64_encode("\0{$user}\0{$pass}"), 'AUTH PLAIN');
        smtp_expect($fp, 'AUTH PLAIN', [235]);
        $authed = true;
    }
    out('Pengesahan SMTP berjaya.');

    smtp_send($fp, "MAIL FROM:<{$user}>", "MAIL FROM:<{$user}>");
    smtp_expect($fp, 'MAIL FROM', [250]);

    smtp_send($fp, "RCPT TO:<{$to}>", "RCPT TO:<{$to}>");
    smtp_expect($fp, 'RCPT TO', [250, 251]);

    smtp_send($fp, 'DATA', 'DATA');
    smtp_expect($fp, 'DATA', [354]);

    $domain = str_contains($user, '@') ? substr($user, strpos($user, '@') + 1) : 'myamanah.local';
    $headers = implode("\r\n", [
        'Date: ' . date('r'),
        'From: MYAMANAH <' . $user . '>',
        'To: ' . $to,
        'Subject: ' . $subject,
        'Message-ID: <' . bin2hex(random_bytes(8)) . '@' . $domain . '>',
        'MIME-Version: 1.0',
        'Content-Type: text/plain; charset=UTF-8',
        'Content-Transfer-Encoding: 8bit',
    ]);
    $data = $headers . "\r\n\r\n" . str_replace("\n", "\r\n", str_replace("\r\n", "\n", $body));
    $data = preg_replace('/^\./m', '..', $data);
    fwrite($fp, $data . "\r\n.\r\n");
    smtp_expect($fp, 'Penghantaran mesej', [250]);

    smtp_send($fp, 'QUIT', 'QUIT');
    @smtp_expect($fp, 'QUIT', [221]);
    fclose($fp);
    out('E-mel ujian berjaya dihantar.');
} catch (Throwable $e) {
    fwrite(STDERR, 'RALAT: ' . $e->getMessage() . "\n");
    exit(1);
}