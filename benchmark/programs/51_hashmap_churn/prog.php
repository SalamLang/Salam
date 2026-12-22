<?php
ini_set('memory_limit', '-1');

function key_at(int $i): int
{
    return ($i * 48271) % 2147483647;
}

function main(): void
{
    $n = 1000000;
    $m = [];
    for ($i = 1; $i <= $n; $i++) $m[key_at($i)] = $i % 1000;
    $sum = 0;
    $next = $n + 1;
    for ($r = 0; $r < 3; $r++) {
        for ($i = 1; $i <= $n; $i++) {
            $k = key_at($i);
            if (isset($m[$k])) $m[$k] += 1;
        }
        for ($i = 2; $i <= $n; $i += 2) unset($m[key_at($i)]);
        for ($i = 2; $i <= $n; $i += 2) $m[key_at($i)] = $i % 1000;
        for ($i = 0; $i < intdiv($n, 4); $i++) {
            $m[key_at($next)] = 1;
            unset($m[key_at($next - intdiv($n, 4))]);
            $next++;
        }
        foreach ($m as $v) $sum += $v;
    }
    echo count($m), "\n", $sum, "\n";
}

main();
