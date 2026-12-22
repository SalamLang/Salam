<?php
ini_set('memory_limit', '-1');

function main(): void
{
    $n = 1000000;
    $keys = [];
    $miss = [];
    for ($i = 0; $i < $n; $i++) {
        $x = (($i + 1) * 48271) % 2147483647;
        $keys[] = "key_" . $x;
        $miss[] = "miss_" . $x;
    }
    $m = [];
    for ($i = 0; $i < $n; $i++) $m[$keys[$i]] = $i;
    $sum = 0;
    $hits = 0;
    for ($r = 0; $r < 2; $r++) {
        foreach ($keys as $k) {
            $v = $m[$k] ?? null;
            if ($v !== null) $sum += $v;
        }
        foreach ($miss as $k)
            if (isset($m[$k])) $hits++;
    }
    echo count($m), "\n", $sum, "\n", $hits, "\n";
}

main();
