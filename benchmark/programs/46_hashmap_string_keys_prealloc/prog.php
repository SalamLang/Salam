<?php
ini_set('memory_limit', '-1');

function wrap32(int $x): int
{
    $x &= 0xFFFFFFFF;
    return $x >= 0x80000000 ? $x - 0x100000000 : $x;
}

function main(): void
{
    $n = 300000;
    $keys = [];
    $miss = [];
    for ($i = 0; $i < $n; $i++) {
        $keys[] = "key_" . $i;
        $miss[] = "miss_" . $i;
    }

    $m = [];
    for ($i = 0; $i < $n; $i++) $m[$keys[$i]] = $i;
    echo "put: ", count($m), "\n";

    $sum = 0;
    foreach ($keys as $k) $sum += $m[$k] ?? 0;
    echo "get: ", wrap32($sum), "\n";

    $mc = 0;
    foreach ($miss as $k) $mc += $m[$k] ?? 0;
    echo "miss: ", wrap32($mc), "\n";

    $hc = 0;
    foreach ($keys as $k)
        if (isset($m[$k])) $hc++;
    echo "has: ", $hc, "\n";
}

main();
