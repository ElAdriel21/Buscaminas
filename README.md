# Buscaminas 1v1

Juego multijugador hecho en Godot 4.6. Dos jugadores se conectan al mismo servidor. Uno crea la partida, el otro se une y el servidor sortea quién empieza. Cada turno permite colocar o retirar una bandera y termina al revelar una casilla. Si pisás una mina, gana tu rival. Si revelás la última casilla segura, ganás.

La versión de escritorio y la versión web usan WebSockets y pueden jugar entre sí si usan la misma versión del proyecto y se conectan al mismo servidor.

## 1. Probá la versión web en tu computadora

1. Abrí `project.godot` con Godot 4.6. En **Editor → Administrar plantillas de exportación**, descargá e instalá las plantillas de tu versión exacta de Godot.
2. Abrí PowerShell en la carpeta del proyecto y arrancá el servidor. Si Windows no encuentra el comando `godot`, usá `& "C:\ruta\a\Godot.exe"` en su lugar. Dejá esa terminal abierta.

   ```powershell
   godot --headless --path . -- --server
   ```

3. En Godot, abrí **Proyecto → Exportar**, elegí el perfil **Web** y exportá a `docs/index.html`. El perfil ya está configurado con **Thread Support** desactivado.
4. En el editor, usá el botón **Ejecutar en el navegador**. Godot abre el juego a través de un servidor HTTP local. Duplicá la pestaña y conectá ambas a `ws://127.0.0.1:8910`. En una elegí **Crear partida** y en la otra **Unirse a una partida**.
5. Revelá una casilla y verificá que el turno pase a la otra pestaña. Para marcar, usá clic derecho o el botón **Modo bandera**.

[Documentación de exportación web de Godot](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_web.html)

## 2. Subí el proyecto a GitHub

Creá un repositorio público vacío en GitHub. Si esta carpeta todavía no tiene un repositorio Git, ejecutá estos comandos en PowerShell. Reemplazá `TU_USUARIO` y `TU_REPO` por los nombres reales. Si ya tenés un repositorio configurado, confirmá los cambios y subilos a su rama principal.

```powershell
git init -b main
git add .
git commit -m "Preparar Buscaminas para web"
git remote add origin https://github.com/TU_USUARIO/TU_REPO.git
git push -u origin main
```

## 3. Dejá el servidor de partidas disponible por Internet

Para este ejemplo necesitás un VPS Linux x86-64 con IP pública, acceso SSH y un dominio o subdominio. Usá un registro DNS de tipo **A** que apunte a la IP del VPS. En el ejemplo, la dirección del servidor es `juego.tudominio.com`.

1. En el VPS, instalá Git, Caddy y Godot 4.6 para Linux. Para Godot, descargá y descomprimí el ejecutable estándar de Linux y copialo a `/usr/local/bin/godot`. Cloná el repo en `/opt/buscaminas`.

   ```bash
   sudo git clone https://github.com/TU_USUARIO/TU_REPO.git /opt/buscaminas
   /usr/local/bin/godot --version
   ```

2. Para que el juego siga funcionando cuando cierres SSH y vuelva a arrancar al reiniciar el VPS, creá un usuario de servicio y guardá el siguiente contenido en `/etc/systemd/system/buscaminas.service`.

   ```bash
   sudo useradd --system --no-create-home --shell /usr/sbin/nologin buscaminas
   sudoedit /etc/systemd/system/buscaminas.service
   ```

   ```ini
   [Unit]
   Description=Buscaminas 1v1
   After=network.target

   [Service]
   User=buscaminas
   WorkingDirectory=/opt/buscaminas
   StateDirectory=buscaminas
   Environment=XDG_DATA_HOME=/var/lib/buscaminas
   ExecStart=/usr/local/bin/godot --headless --path /opt/buscaminas -- --server
   Restart=on-failure

   [Install]
   WantedBy=multi-user.target
   ```

   ```bash
   sudo systemctl daemon-reload
   sudo systemctl enable --now buscaminas
   sudo journalctl -u buscaminas -n 20 --no-pager
   ```

3. En `/etc/caddy/Caddyfile`, agregá este bloque con tu dominio real. Caddy recibe las conexiones seguras y las reenvía al servidor Godot en la misma máquina.

   ```caddyfile
   juego.tudominio.com {
       reverse_proxy 127.0.0.1:8910
   }
   ```

4. Permití **80 y 443 TCP** en el firewall del VPS y del proveedor. Godot escucha en `127.0.0.1:8910`, así que ese puerto queda interno. Una vez que el DNS apunte al VPS, validá y recargá Caddy.

   ```bash
   sudo caddy validate --config /etc/caddy/Caddyfile
   sudo systemctl reload caddy
   ```

[Descarga de Godot](https://godotengine.org/download/archive/) · [Instalación de Caddy](https://caddyserver.com/docs/install) · [HTTPS automático en Caddy](https://caddyserver.com/docs/automatic-https)

## 4. Publicá el juego en GitHub Pages

1. En tu PC, cerrá el editor y abrí `project.godot` con un editor de texto. Al final, en `[buscaminas]`, cambiá el valor de `connection/server_url` por tu dirección pública. Este valor se carga como dirección predeterminada en la pantalla de conexión.

   ```ini
   [buscaminas]

   connection/server_url="wss://juego.tudominio.com"
   ```

2. Volvé a abrir Godot y exportá el perfil **Web** a `docs/index.html`. Mantené juntos todos los archivos generados y conservá `docs/.nojekyll`.
3. Subí la exportación al repositorio.

   ```powershell
   git add project.godot export_presets.cfg docs
   git commit -m "Publicar cliente web"
   git push
   ```

4. En GitHub, abrí **Settings → Pages**. En **Source** elegí **Deploy from a branch**. Seleccioná **main**, **/docs** y **Save**. Cuando termine el despliegue, GitHub te mostrará la URL pública.
5. Abrí esa URL en dos pestañas o compartila con alguien. Ambos pueden pulsar **Conectar** con la dirección ya cargada y después crear o unirse a una partida.

[Configurar la publicación en GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site)

## Si algo falla

- **El exportador pide una plantilla.** Instalá las plantillas de la misma versión exacta del editor, por ejemplo 4.6.3 si esa es la versión instalada.
- **Pages muestra un 404.** Revisá que exista `docs/index.html` en GitHub y que Pages publique la rama y carpeta correctas.
- **El juego abre pero no conecta.** Revisá que la dirección publicada empiece con `wss://`, que el dominio apunte al VPS y que Godot y Caddy estén activos. En el VPS, consultá `sudo journalctl -u buscaminas -u caddy -n 50 --no-pager`.
- **Querés volver a probar en tu PC.** Iniciá el servidor local y escribí `ws://127.0.0.1:8910` en el cliente local. Para la prueba usá el botón de Godot que abre el navegador en localhost.

Al actualizar las reglas o la red, desplegá la misma revisión en ambos lados. En el VPS usá `sudo git -C /opt/buscaminas pull --ff-only` y `sudo systemctl restart buscaminas`. Después volvé a exportar el cliente web y subí `docs/`. Reiniciar el servidor termina las partidas que estaban en curso.
