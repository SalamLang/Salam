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
    $m = [];
    for ($i = 0; $i < $n; $i++) $m["key_" . $i] = $i;
    echo "put: ", count($m), "\n";

    $sum = 0;
    for ($i = 0; $i < $n; $i++) $sum += $m["key_" . $i] ?? 0;
    echo "get: ", wrap32($sum), "\n";

    $mc = 0;
    for ($i = 0; $i < $n; $i++) $mc += $m["miss_" . $i] ?? 0;
    echo "miss: ", wrap32($mc), "\n";

    $hc = 0;
    for ($i = 0; $i < $n; $i++)
        if (isset($m["key_" . $i])) $hc++;
    echo "has: ", $hc, "\n";
}

main();
