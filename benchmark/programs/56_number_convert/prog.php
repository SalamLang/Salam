<?php

ini_set('serialize_precision', '-1');
$isum = 0;
$fsum = 0.0;
for ($i = 0; $i < 1000000; $i++) {
    $isum += (int) (string) ($i * 7919 - 500000);
    $fsum += (float) var_export($i / 64.0, true);
}
printf("%d\n%.2f\n", $isum, $fsum);
