# Comprobación local de solo lectura. Usa HTTPS por Tailscale, sin cambiar DNS ni hosts.
[CmdletBinding()]
param([string]$PrivateIp = $env:MASQUECLIMA_DEV_IP)
$ErrorActionPreference = 'Stop'
$hostnameDev = 'dev.masqueclima.es'
$ip = $null
if (-not [ipaddress]::TryParse($PrivateIp, [ref]$ip) -or $ip.ToString() -cne $PrivateIp -or
    $ip.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork -or
    $ip.GetAddressBytes()[0] -ne 100 -or $ip.GetAddressBytes()[1] -lt 64 -or $ip.GetAddressBytes()[1] -gt 127) {
    throw 'Indica la dirección IPv4 de la red privada mediante -PrivateIp o MASQUECLIMA_DEV_IP.'
}
$base = "https://$hostnameDev"
$opts = @('-q', '--noproxy', '*', '--max-time', '12', '--connect-timeout', '5', '-sS')
$private = $opts + @('--resolve', "${hostnameDev}:443:$privateIp")
$public = & curl.exe @opts -o NUL -w '%{http_code}' "$base/es/"
if ($LASTEXITCODE -ne 0 -or $public -ne '401') { throw 'Fallo en el control de acceso público.' }
$redirect = & curl.exe @private -o NUL -w '%{http_code} %{redirect_url}' "$base/"
if ($LASTEXITCODE -ne 0 -or $redirect -ne "301 $base/es/") { throw 'Redirección inesperada.' }
foreach ($path in @('/es/','/en/','/de/','/nl/','/ru/','/no/','/robots.txt','/sitemap.xml','/assets/css/styles.css','/assets/js/main.js','/assets/img/hero.mp4')) {
    $headers = & curl.exe @private --head "$base$path"
    if ($LASTEXITCODE -ne 0 -or $headers[0] -notmatch '^HTTP/\S+ 200\b') { throw "Respuesta incorrecta de $path" }
    if ($path -match '^/[a-z]{2}/$') {
        if (-not ($headers -match '^X-Robots-Tag: noindex, nofollow, noarchive')) { throw "Revisar indexación de $path" }
        $html = & curl.exe @private --fail "$base$path"
        if ($LASTEXITCODE -ne 0 -or -not ($html -match 'contact-submit\.php')) { throw "Revisar formulario de $path" }
    }
}
$robots = & curl.exe @private --fail "$base/robots.txt"
if ($LASTEXITCODE -ne 0 -or -not ($robots -match 'Disallow: /')) { throw 'Revisar robots.txt.' }
Write-Output 'OK. Acceso privado, redirección, idiomas, formularios, indexación y recursos comprobados.'
