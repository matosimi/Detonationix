$hash = (git rev-parse --short HEAD).ToUpper()
$date = git log -1 --date=format:"%Y-%m-%d %H:%M:%S" --format="%cd"

$output = "`tdta d'  GIT: $hash  $date     '"

Set-Content -Encoding ASCII -NoNewline -Path "version.asm" -Value $output
echo $output
