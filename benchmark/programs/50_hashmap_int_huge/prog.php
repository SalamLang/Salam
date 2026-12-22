<?php
ini_set('memory_limit', '-1');

function key_at(int $i): int
{
    return ($i * 48271) % 2147483647;
}

function main(): void
{
    $n = 2000000;
    $m = [];
    for ($i = 1; $i <= $n; $i++) $m[key_at($i)] = $i;
    $sum = 0;
    $hits = 0;
    for ($r = 0; $r < 2; $r++) {
        for ($i = 1; $i <= $n; $i++) {
            $v = $m[key_at($i)] ?? null;
            if ($v !== null) $sum += $v;
        }
        for ($i = 1; $i <= 2 * $n; $i++)
            if (isset($m[key_at($i)])) $hits++;
    }
    echo count($m), "\n", $sum, "\n", $hits, "\n";
}

main();
