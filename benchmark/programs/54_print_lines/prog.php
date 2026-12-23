<?php

ob_start(null, 65536);
for ($i = 0; $i < 250000; $i++) {
    echo "salam benchmark line\n";
    echo $i, "\n";
    echo $i + 0.25, "\n";
    echo "item ", $i, " of ", "many", "\n";
}
