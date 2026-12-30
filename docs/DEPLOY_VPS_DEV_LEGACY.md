# Deploy VPS dev legacy

Objetivo: servir la web PHP legacy en `https://dev.masqueclima.es` sin tocar Nicalia.

## Estructura

```text
$HOME/repos/masqueclima-legacy-dev
/srv/apps/masqueclima-legacy-dev
  current -> releases/<timestamp>
  releases/
  shared/
    .env
    logs/
```

## Preparacion del VPS

```bash
sudo mkdir -p /srv/apps/masqueclima-legacy-dev/{releases,shared/logs}
sudo chown -R debian:www-data /srv/apps/masqueclima-legacy-dev
cd $HOME/repos/masqueclima-legacy-dev
git fetch origin
git checkout production
```

Crear o revisar `/srv/apps/masqueclima-legacy-dev/shared/.env`:

```env
APP_ENV=staging
CONTACT_LOG_DIR=/srv/apps/masqueclima-legacy-dev/shared/logs
SMTP_HOST=masqueclima.es
```

Si se configuran credenciales SMTP, usar `SMTP_HOST=masqueclima.es`; no usar `mail.masqueclima.es`.

Instalar la conf Nginx:

```bash
sudo cp nginx/dev.masqueclima.es.legacy.conf /etc/nginx/sites-available/dev.masqueclima.es.legacy.conf
sudo ln -sfn /etc/nginx/sites-available/dev.masqueclima.es.legacy.conf /etc/nginx/sites-enabled/dev.masqueclima.es.legacy.conf
sudo nginx -t
sudo systemctl reload nginx
```

Si el socket PHP-FPM no es `/run/php/php8.4-fpm.sock`, ajustar `fastcgi_pass` antes de recargar.

## Deploy

```bash
BRANCH=production bash ops/deploy-masqueclima-legacy-dev-release.sh
```

Si la rama aun no esta publicada y el repo del VPS ya contiene el working tree copiado manualmente:

```bash
REPO_DIR=$HOME/repos/masqueclima-legacy-dev SKIP_GIT=1 bash ops/deploy-masqueclima-legacy-dev-release.sh
```

Nota del primer despliegue: como `$HOME/repos/masqueclima` tenia WIP Next remoto, se uso una copia limpia legacy en `$HOME/repos/masqueclima-legacy-dev` para no mezclar ramas.

## Validación de la web privada

La web de pruebas se mantiene restringida al PC autorizado por Tailscale. El acceso directo de Internet debe rechazar las páginas y los recursos. Se conservan la redirección de la raíz, el fichero de exclusión de buscadores y la validación del certificado. No hay contraseña pública del entorno.

1. Antes de cambiar la versión, comprobar que el PC tiene acceso privado y que la configuración HTTP de protección del VPS está instalada, también al recuperar una máquina nueva. El archivo del dominio por sí solo no contiene la regla. No continuar si la página de pruebas responde públicamente.
2. En el VPS, ejecutar `bash ops/verify-dev-boundary.sh`. El origen debe obtener 301 en la raíz y 401 en las páginas y recursos. Las operaciones de despliegue y retorno de esta revisión comprueban ese límite.
3. En el PC autorizado con Tailscale, indicar la IPv4 privada del servidor con el parámetro `-PrivateIp` de `./ops/verify-dev-private.ps1` o la variable local `MASQUECLIMA_DEV_IP`. Mantener esa información fuera del repositorio. Comprueba en HTTPS los seis idiomas, la presencia de los formularios, la exclusión de buscadores y los recursos. No guarda datos ni envía formularios.
4. Si falla el control privado, mantener cerrado el acceso externo. Revisar la dirección del equipo autorizado, la del servidor y el despliegue. Si procede volver a la versión anterior y repetir ambas comprobaciones.

Solo dar el cambio por completo después de las dos pruebas. No modificar el DNS público ni el archivo hosts. La web que atiende a los clientes y el acuse de correo se gestionan por separado.
