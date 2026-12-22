<?php
ini_set('memory_limit', '-1');

function main(): void
{
    $n = 5000000;
    $a = [];
    for ($i = 0; $i < $n; $i++) $a[] = ($i * 48271) % 1000003;
    $seq = 0;
    $strided = 0;
    $scattered = 0;
    for ($p = 0; $p < 4; $p++) {
        foreach ($a as $x) $seq += $x;
        for ($s = 0; $s < 16; $s++)
            for ($i = $s; $i < $n; $i += 16) $strided += $a[$i];
        for ($i = 0; $i < $n; $i++) $scattered += $a[(($i + 1) * 48271) % $n];
        for ($i = 0; $i < intdiv($n, 2); $i++) $a[$i] = ($a[$i] + $a[$n - 1 - $i]) % 1000003;
    }
    echo $seq, "\n", $strided, "\n", $scattered, "\n";
}

main();
