<?php

ob_start(null, 65536);
for ($i = 0; $i < 1000000; $i++) {
    echo "x=";
    echo $i;
    echo "; ";
}
echo "\n";
