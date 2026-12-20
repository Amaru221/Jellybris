# Arranque online/offline (E10-T10)

Jellybris decide entre la pantalla de login y el lector offline en
`_StartupGate` (`lib/main.dart`):

1. Consulta `Connectivity().checkConnectivity()`.
2. Si hay conexión (`wifi`, `mobile`, `ethernet`, `other`), muestra el login
   (con las credenciales guardadas si existen).
3. Si el plugin de conectividad informa `none`, **no se bloquea el acceso al
   servidor local**: se prueba la alcanzabilidad TCP del servidor Jellyfin
   configurado (`ServerReachability.isReachable`, timeout de 2 s). Si el
   servidor responde, se muestra igualmente el login; es el caso típico de
   una LAN sin salida a Internet, VPN o escritorio con detección de red
   limitada.
4. Si el servidor no es alcanzable, se muestra el lector offline con las
   descargas locales. Desde su barra superior se puede pulsar el botón de
   **Conectar** (`offlineOpenLoginButton`) para ir al login igualmente, por
   ejemplo para cambiar de servidor o volver a intentarlo.
5. Al recuperar la conectividad o pulsar refrescar, el lector offline recarga
   el contenido sin recrear la aplicación y vuelve al login si procede.

Los fallos de conectividad se registran con `logger` en lugar de silenciarse.
