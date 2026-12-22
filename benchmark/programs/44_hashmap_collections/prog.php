<?php
ini_set('memory_limit', '-1');

function wrap32(int $x): int
{
    $x &= 0xFFFFFFFF;
    return $x >= 0x80000000 ? $x - 0x100000000 : $x;
}

function main(): void
{
    $n = 2000000;
    $m = [];
    for ($i = 0; $i < $n; $i++) $m[$i] = $i * 3;
    echo "put: ", count($m), "\n";

    $sum = 0;
    for ($i = 0; $i < $n; $i++) $sum += $m[$i] ?? 0;
    echo "get_hit: ", wrap32($sum), "\n";

    $miss = 0;
    for ($i = 0; $i < $n; $i++) $miss += $m[$i + $n] ?? 0;
    echo "get_miss: ", wrap32($miss), "\n";

    $hc = 0;
    for ($i = 0; $i < $n; $i++)
        if (isset($m[$i])) $hc++;
    echo "has: ", $hc, "\n";

    $upd = [];
    for ($i = 0; $i < $n; $i++) $upd[$i] = $i;
    for ($i = 0; $i < $n; $i++) $upd[$i] = $i + 1;
    echo "update: ", count($upd), " ", $upd[10], "\n";

    $rm = [];
    for ($i = 0; $i < $n; $i++) $rm[$i] = $i;
    for ($i = 0; $i < $n; $i++)
        if ($i % 2 == 0) unset($rm[$i]);
    echo "remove: ", count($rm), "\n";

    $itc = 0;
    foreach ($m as $v) $itc += $v;
    echo "iter: ", wrap32($itc), "\n";
}

main();
