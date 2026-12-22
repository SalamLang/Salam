<?php
ini_set('memory_limit', '-1');

function main(): void
{
    $n = 5000000;
    $pushed = 0;
    $popped = 0;
    $final = 0;
    for ($r = 0; $r < 4; $r++) {
        $v = [];
        for ($i = 0; $i < $n; $i++) $v[] = (($i + $r) * 48271) % 1000003;
        foreach ($v as $x) $pushed += $x;
        $len = count($v);
        for ($i = 0; $i < $len; $i++) $v[$i] = ($v[$i] * 3 + 1) % 1000003;
        for ($i = 0; $i < intdiv($n, 2); $i++) $popped += array_pop($v);
        for ($i = 0; $i < intdiv($n, 2); $i++) $v[] = $i % 1000;
        foreach ($v as $x) $final += $x;
    }
    echo $pushed, "\n", $popped, "\n", $final, "\n";
}

main();
