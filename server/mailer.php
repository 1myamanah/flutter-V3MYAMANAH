<?php

function smtp_open_socket(string $host, int $port)
{
    $errno = 0;
    $errstr = '';
    if ($port === 465) {
        $remote = 'ssl://' . $host . ':' . $port;
        $ctx = stream_context_create(['ssl' => [
            'verify_peer' => true,
            'verify_peer_name' => true,
            'SNI_enabled' => true,
        ]]);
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

function smtp_read_reply($fp): array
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

function smtp_require_code($fp, string $step, array $ok): array
{
    [$code, $lines] = smtp_read_reply($fp);
    if (!in_array($code, $ok, true)) {
        throw new RuntimeException("{$step} gagal (kod {$code}).");
    }
    return [$code, $lines];
}

function smtp_write($fp, string $cmd): void
{
    fwrite($fp, $cmd . "\r\n");
}

function smtp_send_mail(array $cfg, string $to, string $subject, string $body, string $replyTo = '', string $html = '', array $attachments = []): void
{
    $host = trim((string) ($cfg['host'] ?? ''));
    $port = (int) ($cfg['port'] ?? 0);
    $user = trim((string) ($cfg['user'] ?? ''));
    $pass = (string) ($cfg['pass'] ?? '');
    if ($host === '' || $port <= 0 || $user === '' || $pass === '') {
        throw new RuntimeException('Konfigurasi SMTP tidak lengkap.');
    }

    $fp = smtp_open_socket($host, $port);
    try {
        smtp_require_code($fp, 'Salam pembuka', [220]);

        smtp_write($fp, 'EHLO myamanah.local');
        [, $lines] = smtp_require_code($fp, 'EHLO', [250]);
        $caps = strtoupper(implode("\n", $lines));

        if ($port !== 465 && str_contains($caps, 'STARTTLS')) {
            smtp_write($fp, 'STARTTLS');
            smtp_require_code($fp, 'STARTTLS', [220]);
            if (!stream_socket_enable_crypto($fp, true, STREAM_CRYPTO_METHOD_TLS_CLIENT)) {
                throw new RuntimeException('Pertukaran TLS (STARTTLS) gagal.');
            }
            smtp_write($fp, 'EHLO myamanah.local');
            smtp_require_code($fp, 'EHLO selepas STARTTLS', [250]);
        }

        $authed = false;
        if (str_contains($caps, 'AUTH')) {
            smtp_write($fp, 'AUTH LOGIN');
            [$code] = smtp_read_reply($fp);
            if ($code === 334) {
                smtp_write($fp, base64_encode($user));
                smtp_require_code($fp, 'AUTH LOGIN pengguna', [334]);
                smtp_write($fp, base64_encode($pass));
                smtp_require_code($fp, 'AUTH LOGIN kata laluan', [235]);
                $authed = true;
            }
        }
        if (!$authed) {
            smtp_write($fp, 'AUTH PLAIN ' . base64_encode("\0{$user}\0{$pass}"));
            smtp_require_code($fp, 'AUTH PLAIN', [235]);
        }

        smtp_write($fp, "MAIL FROM:<{$user}>");
        smtp_require_code($fp, 'MAIL FROM', [250]);

        smtp_write($fp, "RCPT TO:<{$to}>");
        smtp_require_code($fp, 'RCPT TO', [250, 251]);

        smtp_write($fp, 'DATA');
        smtp_require_code($fp, 'DATA', [354]);

        $domain = str_contains($user, '@') ? substr($user, strpos($user, '@') + 1) : 'myamanah.local';
        $headers = [
            'Date: ' . date('r'),
            'From: MYAMANAH <' . $user . '>',
            'To: ' . $to,
            'Subject: =?UTF-8?B?' . base64_encode($subject) . '?=',
            'Message-ID: <' . bin2hex(random_bytes(8)) . '@' . $domain . '>',
            'MIME-Version: 1.0',
        ];
        if ($replyTo !== '' && filter_var($replyTo, FILTER_VALIDATE_EMAIL)) {
            $headers[] = 'Reply-To: ' . $replyTo;
        }
        $normalize = static fn(string $text): string => str_replace("\n", "\r\n", str_replace("\r\n", "\n", $text));
        $contentPart = $html !== ''
            ? (static function () use ($html, $body, $normalize): string {
                $boundary = 'myamanah-' . bin2hex(random_bytes(8));
                return 'Content-Type: multipart/alternative; boundary="' . $boundary . "\"\r\n\r\n"
                    . '--' . $boundary . "\r\n"
                    . "Content-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: 8bit\r\n\r\n"
                    . $normalize($body) . "\r\n"
                    . '--' . $boundary . "\r\n"
                    . "Content-Type: text/html; charset=UTF-8\r\nContent-Transfer-Encoding: 8bit\r\n\r\n"
                    . $normalize($html) . "\r\n"
                    . '--' . $boundary . '--';
            })()
            : "Content-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: 8bit\r\n\r\n"
                . $normalize($body);
        if ($attachments !== []) {
            $mixed = 'myamanah-mixed-' . bin2hex(random_bytes(8));
            $headers[] = 'Content-Type: multipart/mixed; boundary="' . $mixed . '"';
            $data = implode("\r\n", $headers) . "\r\n\r\n"
                . '--' . $mixed . "\r\n"
                . $contentPart . "\r\n";
            foreach ($attachments as $item) {
                $name = str_replace(['"', "\r", "\n"], '', (string) ($item['name'] ?? 'lampiran'));
                $mime = preg_match('#^[a-z0-9.+-]+/[a-z0-9.+-]+$#i', (string) ($item['mime'] ?? ''))
                    ? (string) $item['mime']
                    : 'application/octet-stream';
                $data .= '--' . $mixed . "\r\n"
                    . 'Content-Type: ' . $mime . '; name="' . $name . "\"\r\n"
                    . "Content-Transfer-Encoding: base64\r\n"
                    . 'Content-Disposition: attachment; filename="' . $name . "\"\r\n\r\n"
                    . chunk_split(base64_encode((string) ($item['data'] ?? '')), 76, "\r\n")
                    . "\r\n";
            }
            $data .= '--' . $mixed . '--';
        } else {
            $split = strpos($contentPart, "\r\n\r\n");
            foreach (explode("\r\n", substr($contentPart, 0, $split)) as $line) {
                if ($line !== '') {
                    $headers[] = $line;
                }
            }
            $data = implode("\r\n", $headers) . "\r\n\r\n" . substr($contentPart, $split + 4);
        }
        $data = preg_replace('/^\./m', '..', $data);
        fwrite($fp, $data . "\r\n.\r\n");
        smtp_require_code($fp, 'Penghantaran mesej', [250]);

        smtp_write($fp, 'QUIT');
        @smtp_read_reply($fp);
    } finally {
        fclose($fp);
    }
}