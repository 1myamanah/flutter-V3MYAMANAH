<?php
$uri = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
if (preg_match('#^/api(/|$)#', $uri)) {
    require __DIR__ . '/api.php';
    return true;
}

$https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
    || (($_SERVER['SERVER_PORT'] ?? '') == 443);
header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: SAMEORIGIN');
header('Referrer-Policy: strict-origin-when-cross-origin');
header('Permissions-Policy: camera=(self), microphone=(), geolocation=()');
if ($https) {
    header('Strict-Transport-Security: max-age=31536000; includeSubDomains');
}

$blocked = $uri !== '/' && (str_contains($uri, '..') || preg_match('#/\.#', $uri));
if ($blocked) {
    http_response_code(404);
    return true;
}

$docRoot = rtrim($_SERVER['DOCUMENT_ROOT'] ?? (__DIR__ . '/../build/web'), '/');
if ($uri !== '/' && is_file($docRoot . $uri)) {
    $path = $docRoot . $uri;
    $ext = strtolower(pathinfo($uri, PATHINFO_EXTENSION));
    $types = [
        'js' => 'text/javascript',
        'mjs' => 'text/javascript',
        'css' => 'text/css',
        'html' => 'text/html; charset=utf-8',
        'json' => 'application/json',
        'wasm' => 'application/wasm',
        'png' => 'image/png',
        'jpg' => 'image/jpeg',
        'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        'svg' => 'image/svg+xml',
        'ico' => 'image/x-icon',
        'ttf' => 'font/ttf',
        'woff' => 'font/woff',
        'woff2' => 'font/woff2',
        'otf' => 'font/otf',
    ];
    if (isset($types[$ext])) {
        header('Content-Type: ' . $types[$ext]);
    }
    $mtime = (int) @filemtime($path);
    $size = (int) @filesize($path);
    $etag = '"' . dechex($mtime) . '-' . dechex($size) . '"';
    $basename = basename($uri);
    $noCache = $ext === 'html' || $ext === 'json'
        || in_array($basename, ['main.dart.js', 'flutter_bootstrap.js', 'flutter_service_worker.js', 'version.json'], true);
    header('Cache-Control: ' . ($noCache ? 'no-cache, must-revalidate' : 'public, max-age=86400'));
    header('ETag: ' . $etag);
    header('Last-Modified: ' . gmdate('D, d M Y H:i:s', $mtime) . ' GMT');
    header('Vary: Accept-Encoding');
    $ifNoneMatch = trim((string) ($_SERVER['HTTP_IF_NONE_MATCH'] ?? ''));
    $ifModifiedSince = strtotime((string) ($_SERVER['HTTP_IF_MODIFIED_SINCE'] ?? '')) ?: 0;
    if (($ifNoneMatch !== '' && $ifNoneMatch === $etag)
        || ($ifNoneMatch === '' && $ifModifiedSince > 0 && $ifModifiedSince >= $mtime)) {
        http_response_code(304);
        return true;
    }
    $accept = strtolower((string) ($_SERVER['HTTP_ACCEPT_ENCODING'] ?? ''));
    $compressible = in_array($ext, ['js', 'mjs', 'css', 'html', 'json', 'svg'], true);
    if ($compressible && $size > 1024 && str_contains($accept, 'gzip')
        && !preg_match('/gzip\s*;\s*q=0(?:\.0*)?(?:\s*,|$)/', $accept)
        && !isset($_SERVER['HTTP_RANGE']) && function_exists('gzencode')) {
        $gz = gzencode((string) file_get_contents($path), 6);
        if ($gz !== false) {
            header('Content-Encoding: gzip');
            header('Content-Length: ' . strlen($gz));
            echo $gz;
            return true;
        }
    }
    return false;
}

header('Content-Type: text/html; charset=utf-8');
header('Cache-Control: no-cache, must-revalidate');
$indexPath = $docRoot . '/index.html';
if (is_file($indexPath)) {
    $mtime = (int) @filemtime($indexPath);
    $etag = '"' . dechex($mtime) . '-' . dechex((int) @filesize($indexPath)) . '"';
    header('ETag: ' . $etag);
    $ifNoneMatch = trim((string) ($_SERVER['HTTP_IF_NONE_MATCH'] ?? ''));
    if ($ifNoneMatch !== '' && $ifNoneMatch === $etag) {
        http_response_code(304);
        return true;
    }
    $accept = strtolower((string) ($_SERVER['HTTP_ACCEPT_ENCODING'] ?? ''));
    if (str_contains($accept, 'gzip') && function_exists('gzencode')) {
        $gz = gzencode((string) file_get_contents($indexPath), 6);
        if ($gz !== false) {
            header('Content-Encoding: gzip');
            header('Content-Length: ' . strlen($gz));
            echo $gz;
            return true;
        }
    }
}
readfile($indexPath);
return true;
