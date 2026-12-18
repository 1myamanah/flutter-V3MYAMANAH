<?php
$env = getenv('MYAMANAH_ENV');
if ($env !== 'local' && $env !== 'live') {
    $host = strtolower(explode(':', (string) ($_SERVER['HTTP_HOST'] ?? ''))[0]);
    $local = $host === '' || $host === 'localhost' || $host === '::1'
        || str_starts_with($host, '127.')
        || str_starts_with($host, '192.168.')
        || str_starts_with($host, '10.');
    $env = $local ? 'local' : 'live';
}
if (!defined('MYAMANAH_APP_ENV')) {
    define('MYAMANAH_APP_ENV', $env);
}
return require __DIR__ . ($env === 'live' ? '/config.live.php' : '/config.local.php');