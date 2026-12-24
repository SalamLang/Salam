<?php

const S = 64;
const P = S * S;

function conv(array $in, int $ic, array $w, int $oc, int $k, int $group): array
{
    $out = array_fill(0, $oc * P, 0);
    $cg = intdiv($ic, $group);
    $og = intdiv($oc, $group);
    $pad = intdiv($k, 2);
    for ($o = 0; $o < $oc; $o++) {
        for ($i = 0; $i < $cg; $i++) {
            $src = (intdiv($o, $og) * $cg + $i) * P;
            for ($r = 0; $r < $k; $r++) {
                for ($q = 0; $q < $k; $q++) {
                    $v = $w[(($o * $cg + $i) * $k + $r) * $k + $q];
                    $lo = max($pad - $q, 0);
                    $hi = S - max($q - $pad, 0);
                    $end = S - max($r - $pad, 0);
                    for ($y = max($pad - $r, 0); $y < $end; $y++) {
                        $s = $src + ($y + $r - $pad) * S + $q - $pad;
                        $d = ($o * S + $y) * S;
                        for ($z = $lo; $z < $hi; $z++) {
                            $out[$d + $z] += $v * $in[$s + $z];
                        }
                    }
                }
            }
        }
    }
    foreach ($out as $i => $v) {
        if ($v < 0) {
            $out[$i] = 0;
        }
    }
    return $out;
}

$w1 = [];
$w2 = [];
$w3 = [];
for ($i = 0; $i < 16 * 3 * 9; $i++) {
    $w1[] = ($i * 5 + 2) % 7 - 3;
}
for ($i = 0; $i < 16 * 9; $i++) {
    $w2[] = ($i * 3 + 1) % 5 - 2;
}
for ($i = 0; $i < 32 * 16; $i++) {
    $w3[] = ($i * 11 + 4) % 7 - 3;
}
$checksum = 0;
for ($round = 0; $round < 20; $round++) {
    $x = [];
    for ($i = 0; $i < 3 * P; $i++) {
        $x[] = ($i * 7 + 3 + $round) % 5;
    }
    $a = conv($x, 3, $w1, 16, 3, 1);
    $b = conv($a, 16, $w2, 16, 3, 16);
    $c = conv($b, 16, $w3, 32, 1, 1);
    for ($o = 0; $o < 32; $o++) {
        for ($y = 0; $y < S; $y += 2) {
            for ($z = 0; $z < S; $z += 2) {
                $p = ($o * S + $y) * S + $z;
                $m = max($c[$p], $c[$p + 1], $c[$p + S], $c[$p + S + 1]);
                $checksum = ($checksum + $m) % 1000000007;
            }
        }
    }
}
echo $checksum, "\n";
