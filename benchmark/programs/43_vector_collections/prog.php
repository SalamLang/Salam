<?php
ini_set('memory_limit', '-1');

function wrap32(int $x): int
{
    $x &= 0xFFFFFFFF;
    return $x >= 0x80000000 ? $x - 0x100000000 : $x;
}

function main(): void
{
    $n = 5000000;
    $v = [];
    for ($i = 0; $i < $n; $i++) $v[] = $i;
    echo "push: ", count($v), "\n";

    $sum = 0;
    for ($i = 0; $i < $n; $i++) $sum += $v[$i];
    echo "get: ", wrap32($sum), "\n";

    $s2 = 0;
    foreach ($v as $x) $s2 += $x;
    echo "iter: ", wrap32($s2), "\n";

    $w = $v;
    $w[0] = 0;
    echo "clone: ", count($w), "\n";

    $e = [];
    foreach ($v as $x) $e[] = $x;
    echo "extend: ", count($e), "\n";

    $sl = array_slice($v, 1000, 100000);
    echo "slice: ", count($sl), "\n";

    $m = [];
    for ($i = 0; $i < 200000; $i++) $m[] = $i;
    echo "insert_end: ", count($m), "\n";

    $r = [];
    for ($i = 0; $i < 20000; $i++) $r[] = $i;
    for ($i = 0; $i < 5000; $i++) array_shift($r);
    echo "remove_front: ", count($r), "\n";
}

main();
