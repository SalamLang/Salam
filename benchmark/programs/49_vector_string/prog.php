<?php
ini_set('memory_limit', '-1');

function main(): void
{
    $n = 1000000;
    $v = [];
    for ($i = 0; $i < $n; $i++) $v[] = "item_" . ((($i + 1) * 48271) % 2147483647);
    $total = 0;
    $ends = 0;
    $has = 0;
    $rising = 0;
    for ($p = 0; $p < 5; $p++) {
        for ($i = 0; $i < $n; $i++) {
            $s = $v[$i];
            $total += strlen($s);
            if ($s[strlen($s) - 1] === "7") $ends++;
            if (str_contains($s, "99")) $has++;
            if ($i > 0 && strcmp($v[$i - 1], $s) < 0) $rising++;
        }
    }
    echo $total, "\n", $ends, "\n", $has, "\n", $rising, "\n";
}

main();
