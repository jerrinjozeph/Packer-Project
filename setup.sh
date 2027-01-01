#!/bin/bash
yum update -y
yum install httpd php-fpm -y
echo "testing" > /var/www/html/health.html
cat <<EOF  > /var/www/html/index.php
<?php
\$output = shell_exec( 'echo $HOSTNAME' );
echo "<h1><center><pre>\$output</pre></center></h1>";
echo "<h1><center>Packer version 1 </center></h1>"
?>
EOF
