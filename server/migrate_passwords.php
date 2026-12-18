<?php
require __DIR__ . '/db.php';

$rows = db()->query('SELECT id, passw FROM user')->fetchAll();
$update = db()->prepare('UPDATE user SET passw = ? WHERE id = ?');
$migrated = 0;
foreach ($rows as $row) {
    $stored = (string) $row['passw'];
    if (password_get_info($stored)['algoName'] !== 'unknown') {
        continue;
    }
    $update->execute([password_hash($stored, PASSWORD_DEFAULT), (int) $row['id']]);
    $migrated++;
}
printf("%d kata laluan dikemas kini kepada hash.\n", $migrated);