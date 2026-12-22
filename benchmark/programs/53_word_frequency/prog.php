<?php
ini_set('memory_limit', '-1');

function main(): void
{
    $words = 200000;
    $draws = 3000000;
    $vocab = [];
    for ($i = 0; $i < $words; $i++) $vocab[] = "word" . $i;
    $m = [];
    $x = 1;
    for ($i = 0; $i < $draws; $i++) {
        $x = ($x * 48271) % 2147483647;
        $a = $x % $words;
        $x = ($x * 48271) % 2147483647;
        $b = $x % $words;
        $w = $vocab[$a < $b ? $a : $b];
        $m[$w] = ($m[$w] ?? 0) + 1;
    }
    $best = 0;
    $squares = 0;
    foreach ($m as $c) {
        if ($c > $best) $best = $c;
        $squares += $c * $c;
    }
    echo count($m), "\n", $best, "\n", $squares, "\n";
}

main();
